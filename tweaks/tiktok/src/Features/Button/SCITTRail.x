//
//  SCITTRail.x
//  Albrhi for TikTok
//
//  The download button's place in TikTok's interaction rail (the column of avatar, like, comment, bookmark, share, music disc).
//
//  The button is an arranged subview of the rail, in front of the share item, so the stack lays it out and it rides with the column like one of
//  TikTok's own. Which video a rail shows is asked of the rail (its responder chain reaches the controller that holds the model), never guessed
//  from "the newest capture".
//
//  Two facts about TikTok shape everything below:
//    * the rail is reused for the next video without being laid out again, so `-layoutSubviews` alone never hears about a swipe; the page that
//      comes on screen (`AWEFeedCellViewController -viewDidAppear:`) does, and asks the rail to place itself again;
//    * the column is filled after its first layout, so a button placed on a half-built rail lands in the wrong slot: it waits for the music disc.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "SCITTButtonInternal.h"
#import "SCITTButton.h"
#import "../../Prefs.h"
#import "../../SCILog.h"

@interface TTKFeedInteractionStackView : UIStackView
@end

@interface TTKFeedRightInteractionStackView : UIStackView
@end

// A hooked class needs a real @interface for anything beyond %orig (check.py rule 3).
@interface AWEAwemeBaseViewController : UIViewController
@end

/// The one rail class allowed to place a button. A build can carry both rail classes and one cell then carries both: only this one places.
static Class sciRailOwnerClass;
static NSString *sciRailName;
static NSUInteger sciRailButtonsPlaced;
static NSUInteger sciRailWaiting;         // layouts that found the column still being built and placed nothing
static NSString *sciRailPlacement;
static NSString *sciRailContents;         // what the rail held when the button was placed, for the report

// MARK: - Which video

UIViewController *SCITTOwningController(UIView *view) {
    SEL modelSel = NSSelectorFromString(@"model");
    Class awemeClass = NSClassFromString(@"AWEAwemeModel");

    UIResponder *responder = view;
    for (NSInteger step = 0; step < 12 && responder; step++) {
        responder = responder.nextResponder;
        if (![responder isKindOfClass:[UIViewController class]]) continue;
        if (![responder respondsToSelector:modelSel]) continue;

        // `model` is declared AWEAwemeModel on a base class and a subclass may return something else (the direct-message screen does).
        id model = ((id (*)(id, SEL))objc_msgSend)(responder, modelSel);
        if (!model || (awemeClass && ![model isKindOfClass:awemeClass])) continue;
        return (UIViewController *)responder;
    }
    return nil;
}

SCITTMediaItem *SCITTItemForRail(UIView *rail) {
    UIViewController *owner = SCITTOwningController(rail);
    if (!owner) return nil;   // no video above this rail: no item, and so no button (never "the newest capture")

    id model = ((id (*)(id, SEL))objc_msgSend)(owner, NSSelectorFromString(@"model"));
    SCITTMediaItem *item = [SCITTMedia settledItemForModel:model];
    [SCITTMedia refreshPhotoIndexFromController:owner item:item];
    return item;
}

// MARK: - Following TikTok's own icons

/// Our button sits above the avatar in z-order: the avatar's follow badge and live ring draw outside its box and would paint over it. Done only
/// when needed; reordering subviews is not free even when nothing moves.
static void SCITTRaiseRailButton(UIStackView *stack, UIView *button) {
    if (!button || button.superview != stack) return;
    if (stack.subviews.lastObject != button) [stack bringSubviewToFront:button];
    if (button.layer.zPosition < 100) button.layer.zPosition = 100;
}

/// Ours shows when TikTok's icons show. TikTok hides its rail items one by one (`hidden = YES` on each, in the zoomed state and in "Clear display"),
/// not the rail, so an item that only followed the rail stayed on screen and sank as the stack collapsed. The truth is read from the neighbours:
/// visible when at least one other arranged item is, at the opacity it has.
void SCITTApplyRailVisibility(UIStackView *stack) {
    UIButton *button = (UIButton *)[stack viewWithTag:kSCIRailButtonTag];
    SCITTDateLabel *flag = (SCITTDateLabel *)[stack viewWithTag:kSCIFlagTag];
    if (!button && !flag) return;

    BOOL any = NO;
    CGFloat alpha = 0;
    for (UIView *item in stack.arrangedSubviews) {
        if (item.tag == kSCIRailButtonTag) continue;
        if (item.hidden || item.alpha < 0.01) continue;
        any = YES;
        alpha = MAX(alpha, item.alpha);
    }
    CGFloat shown = stack.alpha * alpha;

    if (button) {
        BOOL wantHidden = stack.isHidden || !any || objc_getAssociatedObject(button, kSCIItemKey) == nil;
        if (button.hidden != wantHidden) button.hidden = wantHidden;
        if (button.alpha != shown && !wantHidden) button.alpha = shown;
    }
    if (flag && [flag isKindOfClass:[SCITTDateLabel class]]) {
        BOOL wantHidden = stack.isHidden || !any || !flag.sciWanted;
        if (flag.hidden != wantHidden) flag.hidden = wantHidden;
        if (flag.alpha != shown && !wantHidden) flag.alpha = shown;
    }
}

// MARK: - Where the button goes

static BOOL SCITTHoldsClass(UIView *view, Class wanted) {
    if (!view || !wanted) return NO;
    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:view];
    for (NSUInteger i = 0; i < queue.count && i < 40; i++) {
        if ([queue[i] isKindOfClass:wanted]) return YES;
        [queue addObjectsFromArray:queue[i].subviews];
    }
    return NO;
}

/// A rail holds its music disc's item weakly so the search for it is not repeated.
@interface SCITTWeakView : NSObject
@property (nonatomic, weak) UIView *view;
@end
@implementation SCITTWeakView
@end

static const void *kDiscKey = &kDiscKey;
static const void *kRetryKey = &kRetryKey;

/// The slot for the button: in front of the item before the music disc (the share item), or NSNotFound while the disc is not in the rail yet.
/// The item holding the disc is remembered per rail and confirmed by identity, so the breadth-first search through it runs only when the rail was
/// rebuilt, not twice at every layout pass.
static NSUInteger SCITTDesiredRailIndex(UIStackView *stack, UIView *button) {
    Class musicClass = NSClassFromString(@"AWEPlayInteractionMusicView");
    if (!musicClass) return NSNotFound;

    SCITTWeakView *box = objc_getAssociatedObject(stack, kDiscKey);
    UIView *cached = box.view;

    NSUInteger found = NSNotFound, index = 0;
    UIView *holder = nil;
    if (cached) {
        for (UIView *item in stack.arrangedSubviews) {
            if (item == button) continue;
            if (item == cached) { found = index; holder = item; break; }
            index++;
        }
    }
    if (found == NSNotFound) {
        index = 0;
        for (UIView *item in stack.arrangedSubviews) {
            if (item == button) continue;
            if (SCITTHoldsClass(item, musicClass)) { found = index; holder = item; break; }
            index++;
        }
    }

    if (!box && holder) { box = [[SCITTWeakView alloc] init]; objc_setAssociatedObject(stack, kDiscKey, box, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    box.view = holder;
    if (found == NSNotFound) return NSNotFound;
    return found >= 1 ? found - 1 : 0;
}

/// A rail whose video has no item yet is laid out again in half a second, six times at most: TikTok fills a model in after handing it over.
static void SCITTAskRailAgain(UIStackView *stack) {
    NSInteger n = [objc_getAssociatedObject(stack, kRetryKey) integerValue];
    if (n >= 6) return;
    objc_setAssociatedObject(stack, kRetryKey, @(n + 1), OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIStackView *weak = stack;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{ [weak setNeedsLayout]; });
}

static void SCITTPlaceRailButton(UIStackView *stack) {
    if (!SCIPrefEnabled(SCIPrefDownloadButton)) return;
    if (sciRailOwnerClass && ![stack isKindOfClass:sciRailOwnerClass]) return;

    UIButton *existing = (UIButton *)[stack viewWithTag:kSCIRailButtonTag];

    SCITTMediaItem *item = SCITTItemForRail(stack);
    if (item) { if (objc_getAssociatedObject(stack, kRetryKey)) objc_setAssociatedObject(stack, kRetryKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC); }
    else SCITTAskRailAgain(stack);

    if (existing) {
        // Follow the video: the rail is reused without a layout, so the item, and the date drawn for it, are rebound when the video changed.
        // A nil item hides the button (nothing to save).
        objc_setAssociatedObject(existing, kSCIItemKey, item, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        NSString *datedFor = objc_getAssociatedObject(existing, kSCIDatedItemKey);
        NSString *itemIdentifier = item.itemID ?: @"";
        if (![datedFor isEqualToString:itemIdentifier]) {
            objc_setAssociatedObject(existing, kSCIDatedItemKey, itemIdentifier, OBJC_ASSOCIATION_COPY_NONATOMIC);
            SCITTPlaceDateLabel(existing.superview, existing, item);
        }

        // The column fills after its first layout: move the button when its slot moved.
        NSUInteger wanted = SCITTDesiredRailIndex(stack, existing);
        NSUInteger now = [stack.arrangedSubviews indexOfObject:existing];
        if (wanted != NSNotFound && now != NSNotFound && now != wanted) {
            [stack removeArrangedSubview:existing];
            [stack insertArrangedSubview:existing atIndex:MIN(wanted, stack.arrangedSubviews.count)];
            sciRailPlacement = [NSString stringWithFormat:@"moved to index %lu (the rail had filled in)", (unsigned long)wanted];
        }
        SCITTApplyButtonStyle(existing);
        SCITTApplyRailVisibility(stack);
        SCITTRaiseRailButton(stack, existing);
        return;
    }

    if (!item) return;

    // Not until the column is complete: placed on a half-built rail the button dropped and came back on every swipe. It is complete when the music
    // disc is in it; a rail with six or more items and no disc is a build that draws none, and is let through.
    if (SCITTDesiredRailIndex(stack, nil) == NSNotFound && stack.arrangedSubviews.count < 6) {
        sciRailWaiting++;
        return;
    }

    UIButton *button = SCITTMakeRailButton(item);

    NSArray<UIView *> *siblings = stack.arrangedSubviews;
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (UIView *sibling in siblings) [names addObject:NSStringFromClass([sibling class])];
    sciRailContents = [NSString stringWithFormat:@"%@ [%@]", [names componentsJoinedByString:@" | "], NSStringFromClass([stack class])];

    // Placed in front of the item before the disc (the share item); without a disc, one before the end. Sized from the item it goes in front of.
    NSUInteger insertAt = SCITTDesiredRailIndex(stack, nil);
    if (insertAt == NSNotFound) insertAt = siblings.count >= 2 ? siblings.count - 2 : siblings.count;
    UIView *reference = insertAt < siblings.count ? siblings[insertAt] : siblings.lastObject;

    [stack insertArrangedSubview:button atIndex:insertAt];
    sciRailPlacement = [NSString stringWithFormat:@"arranged at index %lu of %lu (before the share item)", (unsigned long)insertAt, (unsigned long)siblings.count];

    // The constraints are activated after insertion: a constraint between two views is only legal once they share an ancestor.
    button.translatesAutoresizingMaskIntoConstraints = NO;
    if (reference && reference.superview == button.superview) {
        [button.widthAnchor constraintEqualToAnchor:reference.widthAnchor].active = YES;
        [button.heightAnchor constraintEqualToAnchor:reference.heightAnchor].active = YES;
    } else {
        [button.widthAnchor constraintEqualToConstant:44].active = YES;
        [button.heightAnchor constraintEqualToConstant:44].active = YES;
    }

    sciRailButtonsPlaced++;
    SCITTRaiseRailButton(stack, button);
    SCITTApplyRailVisibility(stack);

    // The date goes here, not at the bind: now the button is in the hierarchy and has a superview to measure against.
    objc_setAssociatedObject(button, kSCIDatedItemKey, item.itemID ?: @"", OBJC_ASSOCIATION_COPY_NONATOMIC);
    SCITTPlaceDateLabel(button.superview, button, item);
}

// MARK: - Hooks

// TikTok hides and fades this rail constantly (a comment sheet, a long press, a live cell): the button follows through the same two setters.
%group RailA
%hook TTKFeedInteractionStackView
- (void)layoutSubviews {
    %orig;
    SCITTPlaceRailButton(self);
}
- (void)didMoveToWindow {
    %orig;
    SCITTPlaceRailButton(self);
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    SCITTApplyRailVisibility(self);
}
- (void)setAlpha:(CGFloat)alpha {
    %orig;
    SCITTApplyRailVisibility(self);
}
%end
%end

%group RailB
%hook TTKFeedRightInteractionStackView
- (void)layoutSubviews {
    %orig;
    SCITTPlaceRailButton(self);
}
- (void)didMoveToWindow {
    %orig;
    SCITTPlaceRailButton(self);
}
- (void)setHidden:(BOOL)hidden {
    %orig;
    SCITTApplyRailVisibility(self);
}
- (void)setAlpha:(CGFloat)alpha {
    %orig;
    SCITTApplyRailVisibility(self);
}
%end
%end

/// Asks the rail inside a page to place itself again. The page's controller is the one that hears a swipe (`-viewDidAppear:` fires once per video
/// shown); the rail, being reused, does not.
static void SCITTRefreshRailsIn(UIViewController *controller, BOOL again) {
    UIView *root = controller.viewIfLoaded;
    if (!root || !sciRailOwnerClass) return;

    NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:root];
    for (NSUInteger i = 0; i < queue.count && i < 400; i++) {
        UIView *view = queue[i];
        if ([view isKindOfClass:sciRailOwnerClass]) {
            // The second visit draws the date again even if the first believed it had: the account row may not have existed yet.
            if (again) objc_setAssociatedObject([view viewWithTag:kSCIRailButtonTag], kSCIDatedItemKey, nil, OBJC_ASSOCIATION_COPY_NONATOMIC);
            SCITTPlaceRailButton((UIStackView *)view);
            return;
        }
        [queue addObjectsFromArray:view.subviews];
    }
}

%group Rebind
%hook AWEAwemeBaseViewController
- (void)setModel:(id)model {
    %orig;

    // Every page rebinds to a new video when its cell is reused, visible or not, and each page has its own rail and author row: so each updates its
    // own. Three visits (at once, and after TikTok has written the account name and caption), the later ones redrawing the date even if the first
    // believed it had.
    __weak UIViewController *controller = (UIViewController *)self;
    int visit = 0;
    for (NSNumber *delay in @[@0, @0.35, @1.0]) {
        BOOL again = visit++ > 0;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(delay.doubleValue * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            @try {
                if (controller) SCITTRefreshRailsIn(controller, again);
            } @catch (NSException *exception) {
                SCILogV(@"rail refresh: %@", exception.reason);
            }
        });
    }
}
%end
%end

// MARK: - Install and report

BOOL SCITTRailInstall(void) {
    BOOL present = NO;
    if (NSClassFromString(@"TTKFeedInteractionStackView")) {
        %init(RailA);
        present = YES;
        sciRailName = @"TTKFeedInteractionStackView";
    }
    if (NSClassFromString(@"TTKFeedRightInteractionStackView")) {
        %init(RailB);
        present = YES;
        sciRailName = sciRailName ? [sciRailName stringByAppendingString:@" + TTKFeedRightInteractionStackView"] : @"TTKFeedRightInteractionStackView";
    }
    if (!present) {
        SCILogV(@"neither interaction rail is in this build — no in-feed button");
        return NO;
    }

    // The right-hand rail is preferred where both exist: it is the column TikTok draws beside the video.
    sciRailOwnerClass = NSClassFromString(@"TTKFeedRightInteractionStackView") ?: NSClassFromString(@"TTKFeedInteractionStackView");

    Class base = NSClassFromString(@"AWEAwemeBaseViewController");
    Method rebind = base ? class_getInstanceMethod(base, @selector(setModel:)) : NULL;
    const char *types = rebind ? method_getTypeEncoding(rebind) : NULL;
    if (types && strcmp(types, "v24@0:8@16") == 0) {
        %init(Rebind);
    }

    SCILogV(@"in-feed button: attached to %@", sciRailName);
    return YES;
}

NSString *SCITTRailReport(void) {
    NSMutableString *out = [NSMutableString stringWithFormat:@"rail %@ — %lu placed; %@; layouts that waited for the column to fill: %lu",
                            sciRailName ?: @"(absent)", (unsigned long)sciRailButtonsPlaced, sciRailPlacement ?: @"not placed yet",
                            (unsigned long)sciRailWaiting];
    if (sciRailContents) [out appendFormat:@"; rail: %@", sciRailContents];
    return out;
}
