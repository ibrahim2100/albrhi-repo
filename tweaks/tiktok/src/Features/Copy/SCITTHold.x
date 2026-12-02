//
//  SCITTHold.x
//  Albrhi for TikTok
//
//  Follows a hold from the window, so it works where TikTok's own long-press wins.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "SCITTHold.h"
#import "../Button/SCITTButton.h"
#import "../../UI/SCITTToast.h"
#import "../../Localization/SCILocalize.h"
#import "../../Prefs.h"
#import "../../SCILog.h"

static NSUInteger sciHoldToken = 0;
static CGPoint sciHoldStart;
static __weak UIView *sciHoldView = nil;
static __weak UIWindow *sciHoldWindow = nil;

static NSUInteger sciHoldBegan = 0, sciHoldFired = 0, sciHoldOnButton = 0, sciHoldTextCopied = 0, sciHoldMissed = 0, sciHoldNotProfile = 0;
static NSString *sciHoldLastChain = nil;
static NSString *sciHoldState = nil;

/// Why a hold did not reach half a second (0.29.2).
static BOOL sciHoldPending = NO;
static NSTimeInterval sciHoldBeganAt = 0, sciHoldLongestDown = 0;
static CGFloat sciHoldFarthest = 0;
static NSUInteger sciHoldByMove = 0, sciHoldByLift = 0, sciHoldByFingers = 0, sciHoldBySystem = 0, sciHoldNoView = 0, sciHoldNotWanted = 0;

/// Long-press recognisers switched off for the length of one touch that began on a download button, and how many touches that was.
static NSHashTable<UIGestureRecognizer *> *sciSilenced = nil;
static NSUInteger sciHoldSilenced = 0;
static NSString *sciHoldRecognisers = nil;   // the gesture recognisers found on the chain at the last touch that began on our button

static void SCITTRestoreRecognisers(void) {
    for (UIGestureRecognizer *recogniser in sciSilenced.allObjects) recogniser.enabled = YES;
    [sciSilenced removeAllObjects];
}

/// A recogniser that means "hold": a long-press, or any class (TikTok has its own) whose name says press, hold or long.
static BOOL SCITTIsHoldRecogniser(UIGestureRecognizer *recogniser) {
    if ([recogniser isKindOfClass:[UILongPressGestureRecognizer class]]) {
        return ((UILongPressGestureRecognizer *)recogniser).numberOfTouchesRequired == 1;   // the two-finger settings hold is ours
    }
    NSString *name = NSStringFromClass([recogniser class]);
    return [name rangeOfString:@"Press" options:NSCaseInsensitiveSearch].location != NSNotFound
        || [name rangeOfString:@"Hold" options:NSCaseInsensitiveSearch].location != NSNotFound
        || [name rangeOfString:@"LongTap" options:NSCaseInsensitiveSearch].location != NSNotFound;
}

static void SCITTSilenceForeignHolds(UIView *hit) {
    if (!sciSilenced) sciSilenced = [NSHashTable weakObjectsHashTable];
    NSMutableArray<NSString *> *seen = [NSMutableArray array];
    for (UIView *view = hit; view; view = view.superview) {
        for (UIGestureRecognizer *recogniser in view.gestureRecognizers) {
            BOOL hold = SCITTIsHoldRecogniser(recogniser);
            if (seen.count < 24) [seen addObject:[NSString stringWithFormat:@"%@%@@%@", NSStringFromClass([recogniser class]), hold ? @"*" : @"", NSStringFromClass([view class])]];
            if (!hold || !recogniser.enabled) continue;
            recogniser.enabled = NO;
            [sciSilenced addObject:recogniser];
        }
    }
    sciHoldRecognisers = [seen componentsJoinedByString:@", "];
    if (sciSilenced.count) {
        sciHoldSilenced++;
        // A lift that never arrives (the app is backgrounded mid-touch) must not leave TikTok's own gesture off for good.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            SCITTRestoreRecognisers();
        });
    }
}

static NSString *SCITTChainOf(UIView *view) {
    NSMutableArray<NSString *> *names = [NSMutableArray array];
    for (NSInteger i = 0; view && i < 7; i++, view = view.superview) [names addObject:NSStringFromClass([view class])];
    return [names componentsJoinedByString:@" < "];
}

static BOOL SCITTInProfile(UIView *view) {
    UIResponder *responder = view;
    for (NSInteger i = 0; responder && i < 40; i++, responder = responder.nextResponder) {
        if ([responder isKindOfClass:[UIViewController class]] &&
            [NSStringFromClass([responder class]) rangeOfString:@"Profile"].location != NSNotFound) return YES;
    }
    return NO;
}

/// The text a view shows, or nil. Only objects that answer with an object are asked.
static NSString *SCITTTextOfView(UIView *view) {
    NSString *text = nil;
    if ([view isKindOfClass:[UILabel class]]) text = ((UILabel *)view).text ?: ((UILabel *)view).attributedText.string;
    else if ([view isKindOfClass:[UITextView class]]) text = ((UITextView *)view).text;
    else {
        for (NSString *name in @[@"text", @"attributedText"]) {
            SEL selector = NSSelectorFromString(name);
            Method method = class_getInstanceMethod(object_getClass(view), selector);
            const char *types = method ? method_getTypeEncoding(method) : NULL;
            if (!types || types[0] != '@') continue;
            id value = ((id (*)(id, SEL))objc_msgSend)(view, selector);
            if ([value isKindOfClass:[NSString class]]) text = value;
            else if ([value isKindOfClass:[NSAttributedString class]]) text = [(NSAttributedString *)value string];
            if (text.length) break;
        }
    }
    text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return text.length ? text : nil;
}

static NSString *SCITTProfileTextAt(UIView *hit) {
    UIView *view = hit;
    for (NSInteger i = 0; view && i < 5; i++, view = view.superview) {
        if ([view isKindOfClass:[UIControl class]]) return nil;
        NSString *text = SCITTTextOfView(view);
        if (text) return text;
    }
    return nil;
}

static void SCITTHoldFire(NSUInteger token) {
    if (token != sciHoldToken) return;
    sciHoldPending = NO;
    UIView *hit = sciHoldView;
    if (!hit) { sciHoldNoView++; return; }
    if (!SCITTHoldMenuWanted()) { sciHoldNotWanted++; return; }
    sciHoldFired++;

    if (SCITTCopyHoldOnDownloadButton(hit)) {
        sciHoldOnButton++;
        return;
    }

    if (!SCITTInProfile(hit)) {
        sciHoldNotProfile++;
        sciHoldLastChain = [@"not a profile: " stringByAppendingString:SCITTChainOf(hit)];
        return;
    }

    NSString *text = SCITTProfileTextAt(hit);
    if (!text) {
        sciHoldMissed++;
        sciHoldLastChain = [@"profile, no text: " stringByAppendingString:SCITTChainOf(hit)];
        return;
    }

    [UIPasteboard generalPasteboard].string = text;
    sciHoldTextCopied++;
    [SCITTToast noticeWithText:SCILocalized(@"copy_done") symbol:@"doc.on.doc.fill"];
}

static void SCITTHoldObserve(UIWindow *window, UIEvent *event) {
    if (event.type != UIEventTypeTouches) return;
    NSSet<UITouch *> *all = event.allTouches;
    if (all.count != 1) {
        if (sciHoldPending) { sciHoldPending = NO; sciHoldByFingers++; }
        sciHoldToken++;   // a second finger is a pinch or a swipe, never a hold
        SCITTRestoreRecognisers();
        return;
    }

    UITouch *touch = all.anyObject;
    switch (touch.phase) {
        case UITouchPhaseBegan: {
            if (!SCITTHoldMenuWanted()) return;
            CGPoint point = [touch locationInView:window];
            UIView *hit = touch.view;
            if (!hit) return;

            SCITTRestoreRecognisers();
            if (SCITTTouchIsOnCopyButton(hit)) SCITTSilenceForeignHolds(hit);

            sciHoldBegan++;
            sciHoldPending = YES;
            sciHoldBeganAt = touch.timestamp;
            sciHoldStart = point;
            sciHoldView = hit;
            sciHoldWindow = window;
            NSUInteger token = ++sciHoldToken;
            dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                SCITTHoldFire(token);
            });
            break;
        }
        case UITouchPhaseMoved: {
            if (window != sciHoldWindow) return;
            CGPoint point = [touch locationInView:window];
            CGFloat drift = hypot(point.x - sciHoldStart.x, point.y - sciHoldStart.y);
            if (sciHoldPending && drift > sciHoldFarthest) sciHoldFarthest = drift;
            if (drift > 12) {
                if (sciHoldPending) { sciHoldPending = NO; sciHoldByMove++; }
                sciHoldToken++;
            }
            break;
        }
        case UITouchPhaseEnded:
        case UITouchPhaseCancelled:
            if (sciHoldPending) {
                sciHoldPending = NO;
                if (touch.phase == UITouchPhaseCancelled) sciHoldBySystem++; else sciHoldByLift++;
                NSTimeInterval down = touch.timestamp - sciHoldBeganAt;
                if (down > sciHoldLongestDown) sciHoldLongestDown = down;
            }
            sciHoldToken++;
            SCITTRestoreRecognisers();
            break;
        default:
            break;
    }
}

%group SCITTHoldGroup
%hook UIWindow

- (void)sendEvent:(UIEvent *)event {
    SCITTHoldObserve(self, event);
    %orig;
}

%end
%end

NSString *SCITTHoldReport(void) {
    NSMutableString *out = [NSMutableString stringWithFormat:
        @"%@; holds begun %lu, reached half a second %lu: on a download button %lu, profile text copied %lu, "
        @"profile but no text %lu, not a profile %lu; TikTok's own long-press silenced for %lu touches on the button; "
        @"timers stopped by: a drift over 12 pt %lu, a lift %lu, a second finger %lu, a system cancel %lu; at half a second: no view %lu, switch off %lu; "
        @"longest finger-down before a lift %.2f s, farthest drift %.1f pt",
        sciHoldState ?: @"not installed",
        (unsigned long)sciHoldBegan, (unsigned long)sciHoldFired, (unsigned long)sciHoldOnButton, (unsigned long)sciHoldTextCopied,
        (unsigned long)sciHoldMissed, (unsigned long)sciHoldNotProfile, (unsigned long)sciHoldSilenced,
        (unsigned long)sciHoldByMove, (unsigned long)sciHoldByLift, (unsigned long)sciHoldByFingers, (unsigned long)sciHoldBySystem,
        (unsigned long)sciHoldNoView, (unsigned long)sciHoldNotWanted, sciHoldLongestDown, (double)sciHoldFarthest];
    if (sciHoldRecognisers.length) [out appendFormat:@"; recognisers under the last touch on the button (* = silenced): %@", sciHoldRecognisers];
    if (sciHoldLastChain.length) [out appendFormat:@"; last miss: %@", sciHoldLastChain];
    return out;
}

void SCITTInstallHold(void) {
    Method method = class_getInstanceMethod([UIWindow class], @selector(sendEvent:));
    if (!method) {
        sciHoldState = @"skipped: UIWindow -sendEvent: not found";
        return;
    }
    %init(SCITTHoldGroup);
    sciHoldState = @"installed: UIWindow -sendEvent:";
    SCILogV(@"[Hold] %@", sciHoldState);
}
