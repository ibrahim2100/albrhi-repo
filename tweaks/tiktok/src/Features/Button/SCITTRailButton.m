//
//  SCITTRailButton.m
//  Albrhi for TikTok
//
//  The download button: what it looks like, what a tap does, what a hold does.
//
//  It is shaped like one of TikTok's own rail items (80 x 66 with a 32-point glyph at the top and a short caption under it, white, no disc),
//  because a button that reads as an addition looked like one. The glyph and caption are subviews pinned by constraints of our own, not the
//  button's image or title: `UIButton` reinterprets image placement through its configuration and the glyph read tilted every time.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "SCITTButtonInternal.h"
#import "SCITTButton.h"
#import "SCITTButtonStyle.h"
#import "../Download/SCITTDownload.h"
#import "../Copy/SCITTCopyMenu.h"
#import "../../Prefs.h"
#import "../../Localization/SCILocalize.h"
#import "../../SCILog.h"

const NSInteger kSCIRailButtonTag = 0x5C17;
const NSInteger kSCIRailGlyphTag = 0x5C1A;
const NSInteger kSCIRailCaptionTag = 0x5C1B;
const void *kSCIItemKey = &kSCIItemKey;
const void *kSCIDatedItemKey = &kSCIDatedItemKey;
const CGFloat kSCIRailIconCenterX = 49.67;

static const void *kStyleAppliedKey = &kStyleAppliedKey;
static const void *kCopyMarkKey = &kCopyMarkKey;   // this button answers a hold
static const void *kHeldKey = &kHeldKey;           // the finger is still down from a hold: its lift is not a tap

// MARK: - Look

static NSUInteger sciStyleApplied;
static NSString *sciStyleLast;

static NSString *SCITTCaptionForMode(SCITTButtonLabelMode mode) {
    switch (mode) {
        case SCITTButtonLabelWord: return SCILocalized(@"rail_download_word");
        case SCITTButtonLabelNone: return nil;
        default:                   return SCILocalized(@"rail_download");
    }
}

void SCITTApplyButtonStyle(UIButton *button) {
    UIImageView *glyph = (UIImageView *)[button viewWithTag:kSCIRailGlyphTag];
    UILabel *caption = (UILabel *)[button viewWithTag:kSCIRailCaptionTag];
    if (![glyph isKindOfClass:UIImageView.class] || ![caption isKindOfClass:UILabel.class]) return;

    NSUInteger style = SCITTButtonStyleCurrent();
    SCITTButtonLabelMode mode = SCITTButtonLabelCurrent();
    NSString *key = [NSString stringWithFormat:@"%lu|%lu", (unsigned long)style, (unsigned long)mode];
    if ([objc_getAssociatedObject(button, kStyleAppliedKey) isEqual:key]) return;
    objc_setAssociatedObject(button, kStyleAppliedKey, key, OBJC_ASSOCIATION_COPY_NONATOMIC);

    glyph.image = SCITTButtonStyleImage(style, 32, [UIColor whiteColor]);
    NSString *text = SCITTCaptionForMode(mode);
    caption.text = text;
    caption.hidden = text.length == 0;
    // With no text under it the glyph would sit high in its slot, which is as tall as TikTok's own items (they carry a count).
    glyph.transform = caption.hidden ? CGAffineTransformMakeTranslation(0, 7) : CGAffineTransformIdentity;

    sciStyleApplied++;
    sciStyleLast = [NSString stringWithFormat:@"%@ · %@", SCITTButtonStyleID(style),
                    mode == SCITTButtonLabelNone ? @"no text" : (mode == SCITTButtonLabelWord ? @"Download" : @"name")];
}

NSString *SCITTButtonDesignReport(void) {
    return [NSString stringWithFormat:@"design: %@ (dressed %lu times)",
            sciStyleLast ?: [NSString stringWithFormat:@"%@ · not dressed yet", SCITTButtonStyleID(SCITTButtonStyleCurrent())],
            (unsigned long)sciStyleApplied];
}

// MARK: - Tap

@interface SCITTButtonTarget : NSObject
+ (instancetype)shared;
@end

@implementation SCITTButtonTarget

+ (instancetype)shared {
    static SCITTButtonTarget *shared = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [[SCITTButtonTarget alloc] init]; });
    return shared;
}

- (void)tapped:(UIButton *)button {
    // A hold that opened the copy menu ends in a lift on the button; that lift is not a tap.
    if (objc_getAssociatedObject(button, kHeldKey)) {
        objc_setAssociatedObject(button, kHeldKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        return;
    }
    // Resolved again here rather than trusting the item stored when the button was bound: a cell is recycled and a photo album is swiped after
    // placement, so the stored item can be a video ago. The stored one is only the fallback for a button whose chain no longer reaches a controller.
    SCITTMediaItem *item = SCITTItemForRail(button) ?: objc_getAssociatedObject(button, kSCIItemKey);
    if (!item) {
        SCILogV(@"in-feed download button: nothing captured yet");
        return;
    }
    [SCITTDownload save:item];
}

@end

// MARK: - Making the button

UIButton *SCITTMakeRailButton(SCITTMediaItem *item) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.tag = kSCIRailButtonTag;
    button.contentHorizontalAlignment = UIControlContentHorizontalAlignmentCenter;
    button.contentVerticalAlignment = UIControlContentVerticalAlignmentCenter;

    UIImageView *glyph = [[UIImageView alloc] initWithImage:SCITTButtonStyleImage(SCITTButtonStyleCurrent(), 32, [UIColor whiteColor])];
    glyph.tag = kSCIRailGlyphTag;
    glyph.contentMode = UIViewContentModeCenter;
    glyph.translatesAutoresizingMaskIntoConstraints = NO;
    glyph.userInteractionEnabled = NO;   // never takes the tap meant for the button
    [button addSubview:glyph];

    UILabel *caption = [[UILabel alloc] init];
    caption.tag = kSCIRailCaptionTag;
    caption.text = SCITTCaptionForMode(SCITTButtonLabelCurrent());
    caption.hidden = caption.text.length == 0;
    caption.font = [UIFont systemFontOfSize:10.5 weight:UIFontWeightSemibold];   // 'Download' at 13 ran to the screen edge; TikTok's counts are 3-5 characters
    caption.textColor = [UIColor whiteColor];
    caption.textAlignment = NSTextAlignmentCenter;
    caption.adjustsFontSizeToFitWidth = YES;
    caption.minimumScaleFactor = 0.75;
    caption.translatesAutoresizingMaskIntoConstraints = NO;
    caption.userInteractionEnabled = NO;
    [button addSubview:caption];

    // `left`, not `leading`: TikTok keeps this column on the right of the screen in Arabic as well, and a leading anchor would mirror.
    [NSLayoutConstraint activateConstraints:@[
        [glyph.centerXAnchor constraintEqualToAnchor:button.leftAnchor constant:kSCIRailIconCenterX],
        [glyph.topAnchor constraintEqualToAnchor:button.topAnchor constant:9],
        [glyph.widthAnchor constraintEqualToConstant:32],
        [glyph.heightAnchor constraintEqualToConstant:32],
        [caption.centerXAnchor constraintEqualToAnchor:button.leftAnchor constant:kSCIRailIconCenterX],
        [caption.topAnchor constraintEqualToAnchor:button.topAnchor constant:41],
        [caption.widthAnchor constraintEqualToConstant:60],
        [caption.heightAnchor constraintEqualToConstant:16],
    ]];

    // The soft shadow TikTok's own white glyphs and counts carry over a bright frame.
    for (UIView *piece in @[glyph, caption]) {
        piece.layer.shadowColor = [UIColor blackColor].CGColor;
        piece.layer.shadowOpacity = 0.3;
        piece.layer.shadowRadius = 2;
        piece.layer.shadowOffset = CGSizeMake(0, 1);
    }

    SCITTApplyButtonStyle(button);
    [button addTarget:[SCITTButtonTarget shared] action:@selector(tapped:) forControlEvents:UIControlEventTouchUpInside];
    objc_setAssociatedObject(button, kCopyMarkKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    objc_setAssociatedObject(button, kSCIItemKey, item, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return button;
}

// MARK: - Hold

// The hold is not followed by a recogniser on the button (it loses to TikTok's own feed long-press, which recognises at the same half second):
// the window follows the touch itself (`SCITTHold.x`) and asks these two.

BOOL SCITTTouchIsOnCopyButton(UIView *hit) {
    if (!SCITTHoldMenuWanted()) return NO;
    UIView *view = hit;
    for (NSInteger step = 0; view && step < 6; step++, view = view.superview) {
        if (objc_getAssociatedObject(view, kCopyMarkKey)) return YES;
    }
    return NO;
}

BOOL SCITTCopyHoldOnDownloadButton(UIView *hit) {
    UIView *view = hit;
    for (NSInteger step = 0; view && step < 6; step++, view = view.superview) {
        if (!objc_getAssociatedObject(view, kCopyMarkKey)) continue;
        if (!SCITTHoldMenuWanted()) return NO;

        // The finger is still down: the lift that follows ends a hold, and must not start a download.
        objc_setAssociatedObject(view, kHeldKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

        UIViewController *owner = SCITTOwningController(view);
        id model = owner ? ((id (*)(id, SEL))objc_msgSend)(owner, NSSelectorFromString(@"model")) : nil;
        SCITTShowCopyMenu(model, view);
        return YES;
    }
    return NO;
}
