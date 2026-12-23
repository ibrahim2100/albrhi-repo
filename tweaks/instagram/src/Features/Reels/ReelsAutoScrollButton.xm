#import <substrate.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "../../Utils.h"
#import "../../Compat/SCIResolve.h"
#import "../../Localization/SCILocalize.h"
#import "ReelsAutoScrollButton.h"
#import "../../UI/SCIBanner.h"
#import "../../UI/SCIShield.h"

///
/// A one-tap switch for Instagram's **own** reels auto-scroll, beside the reel's actions.
///
/// Nothing here scrolls anything: the newer app carries a complete engine
/// (`IGSundialAutoScroll`), reached in its menu by several taps, and this calls the same
/// switch (`-setUserEnabled:`, which saves the choice and tells the player). A build with
/// no such engine gets no button.
///

/// The engine of the reels screen this bar belongs to, or nil.
static id SCIAutoScrollEngine(UIView *bar) {
    Class feedClass = objc_getClass("IGSundialFeedViewController");
    if (!feedClass) return nil;

    UIResponder *responder = bar;
    while (responder && ![responder isKindOfClass:feedClass]) responder = responder.nextResponder;
    if (!responder) return nil;

    Ivar ivar = class_getInstanceVariable([responder class], "autoScrollController");
    if (!ivar) return nil;
    id engine = object_getIvar(responder, ivar);

    if (![engine respondsToSelector:NSSelectorFromString(@"setUserEnabled:")]
        || ![engine respondsToSelector:NSSelectorFromString(@"isEnabled")]) return nil;
    return engine;
}

static BOOL SCIEngineIsOn(id engine) {
    return ((BOOL (*)(id, SEL))objc_msgSend)(engine, NSSelectorFromString(@"isEnabled"));
}

/// Redraws only when the state differs: this runs on every layout pass of the bar.
static void SCIShowAutoScrollState(UIButton *button, BOOL on) {
    if (button.currentImage && button.selected == on) return;
    button.selected = on;

    UIImageSymbolConfiguration *config =
        [UIImageSymbolConfiguration configurationWithPointSize:20.0 weight:UIImageSymbolWeightRegular];
    UIImage *image = [UIImage systemImageNamed:(on ? @"infinity.circle.fill" : @"infinity.circle")
                             withConfiguration:config];
    UIColor *tint = on ? [SCIUtils SCIColor_Primary] : [UIColor whiteColor];
    image = [image imageWithTintColor:tint renderingMode:UIImageRenderingModeAlwaysOriginal];

    [button setImage:image forState:UIControlStateNormal];
    [button setImage:image forState:UIControlStateSelected];
}

@interface SCIAutoScrollTap : NSObject
+ (void)pressed:(UIButton *)button;
@end

@implementation SCIAutoScrollTap

+ (void)pressed:(UIButton *)button {
    id engine = SCIAutoScrollEngine(button.superview);
    if (!engine) return;

    BOOL wanted = !SCIEngineIsOn(engine);
    ((void (*)(id, SEL, BOOL))objc_msgSend)(engine, NSSelectorFromString(@"setUserEnabled:"), wanted);

    BOOL now = SCIEngineIsOn(engine);
    SCIShowAutoScrollState(button, now);
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];

    // Said from what Instagram answers, not from what was asked.
    NSString *key = (now != wanted) ? @"reels_native_autoscroll_refused"
                    : (now ? @"reels_native_autoscroll_on" : @"reels_native_autoscroll_off");
    SCIBannerShow(SCILocalized(key), nil, @"infinity",
                  now ? [SCIUtils SCIColor_Primary] : [UIColor colorWithWhite:0.75 alpha:1.0], 1.6);
}

@end

void SCIRefreshAutoScrollButton(UIView *bar) {
    // The reels column only: a feed post's action row is not a place to scroll reels from.
    Class column = SCIResolveClassWithHint(@"IGSundialViewerVerticalUFI",
        @"_TtC26IGSundialViewerVerticalUFI26IGSundialViewerVerticalUFI");
    if (!column || ![bar isKindOfClass:column]) return;

    UIButton *button = (UIButton *)[bar viewWithTag:SCIAutoScrollButtonTag];
    id engine = [SCIUtils getBoolPref:@"reels_native_autoscroll_button"] ? SCIAutoScrollEngine(bar) : nil;
    if (!engine) {
        [button removeFromSuperview];
        return;
    }

    // Above whatever is highest in the column, the download button included.
    UIView *top = nil;
    for (UIView *subview in bar.subviews) {
        if (subview == button || subview.hidden || subview.alpha < 0.01 || CGRectIsEmpty(subview.frame)) continue;
        if ([subview isKindOfClass:[UILabel class]]) continue;
        if (!top || CGRectGetMinY(subview.frame) < CGRectGetMinY(top.frame)) top = subview;
    }
    if (!top) {
        button.hidden = YES;
        return;
    }

    if (!button) {
        button = [UIButton buttonWithType:UIButtonTypeCustom];
        button.tag = SCIAutoScrollButtonTag;
        SCIShieldFromCapture(button);
        button.accessibilityIdentifier = @"albrhi-autoscroll-button";
        button.accessibilityLabel = SCILocalized(@"p_reels_native_autoscroll_t");
        [button addTarget:[SCIAutoScrollTap class] action:@selector(pressed:) forControlEvents:UIControlEventTouchUpInside];
        bar.clipsToBounds = NO;
        [bar addSubview:button];
    }

    CGFloat side = MAX(MIN(CGRectGetWidth(top.frame), CGRectGetHeight(top.frame)), 28.0);
    CGRect frame = CGRectMake(CGRectGetMidX(top.frame) - side / 2.0, CGRectGetMinY(top.frame) - side - 14.0, side, side);
    if (!CGRectEqualToRect(button.frame, frame)) button.frame = frame;
    button.hidden = NO;
    SCIShowAutoScrollState(button, SCIEngineIsOn(engine));
}

// The button sits above the column's own bounds, where a touch would not otherwise reach it.
static BOOL (*orig_columnPointInside)(id, SEL, CGPoint, UIEvent *);

static BOOL sci_columnPointInside(id self, SEL _cmd, CGPoint point, UIEvent *event) {
    UIView *button = [(UIView *)self viewWithTag:SCIAutoScrollButtonTag];
    if (button && !button.hidden && CGRectContainsPoint(button.frame, point)) return YES;
    return orig_columnPointInside ? orig_columnPointInside(self, _cmd, point, event) : NO;
}

%ctor {
    @autoreleasepool {
        Class column = SCIResolveClassWithHint(@"IGSundialViewerVerticalUFI",
            @"_TtC26IGSundialViewerVerticalUFI26IGSundialViewerVerticalUFI");
        if (column) {
            MSHookMessageEx(column, @selector(pointInside:withEvent:), (IMP)sci_columnPointInside,
                            (IMP *)&orig_columnPointInside);
        }
    }
}
