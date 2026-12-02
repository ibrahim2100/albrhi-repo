//
//  SCITTToast.m
//  Albrhi for TikTok
//
//  The banner shown while a download runs.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTToast.h"
#import "../Localization/SCILocalize.h"
#import "../Tweak.h"

static UIVisualEffectView *sciBanner = nil;
static UIView *sciTile = nil;
static UIImageView *sciIcon = nil;
static UILabel *sciLabel = nil;
static UIView *sciTrack = nil;
static UIView *sciFill = nil;
static UIButton *sciCancel = nil;
static void (^sciCancelHandler)(void) = nil;
static BOOL sciCancellable = NO;   // whether the banner on screen is showing its cancel button

/// The size of the cancel button's circle, and how much further out than the circle a finger may land and still count.
static const CGFloat kSCITTBannerHeight = 52;
static const CGFloat kSCITTTileDiameter = 32;
static const CGFloat kSCITTCancelDiameter = 30;
static const CGFloat kSCITTCancelSlop = 8;

/// The banner takes a touch in one place only.
@interface SCITTBannerView : UIVisualEffectView
@end

@implementation SCITTBannerView
- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (!sciCancellable || sciCancel.hidden || self.alpha < 0.5) return nil;
    CGRect target = CGRectInset(sciCancel.frame, -kSCITTCancelSlop, -kSCITTCancelSlop);
    return CGRectContainsPoint(target, point) ? sciCancel : nil;
}
@end

@implementation SCITTToast

/// The window to hang it on.
+ (UIWindow *)window {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (scene.activationState != UISceneActivationStateForegroundActive) continue;
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;

        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) return window;
        }
        return ((UIWindowScene *)scene).windows.firstObject;
    }
    return nil;
}

+ (void)build:(UIWindow *)window {
    UIBlurEffect *effect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDark];
    sciBanner = [[SCITTBannerView alloc] initWithEffect:effect];

    sciBanner.layer.cornerRadius = kSCITTBannerHeight / 2;
    sciBanner.layer.cornerCurve = kCACornerCurveContinuous;
    sciBanner.clipsToBounds = YES;
    sciBanner.layer.borderWidth = 0.5;
    sciBanner.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.14].CGColor;
    sciBanner.alpha = 0;

    sciBanner.userInteractionEnabled = YES;

    UIView *content = sciBanner.contentView;

    sciTile = [[UIView alloc] init];
    sciTile.layer.cornerRadius = kSCITTTileDiameter / 2;
    sciTile.userInteractionEnabled = NO;
    [content addSubview:sciTile];

    sciIcon = [[UIImageView alloc] init];
    sciIcon.tintColor = [UIColor whiteColor];
    sciIcon.contentMode = UIViewContentModeScaleAspectFit;
    sciIcon.userInteractionEnabled = NO;
    [content addSubview:sciIcon];

    sciLabel = [[UILabel alloc] init];
    sciLabel.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    sciLabel.textColor = [UIColor whiteColor];
    sciLabel.userInteractionEnabled = NO;
    sciLabel.adjustsFontSizeToFitWidth = YES;
    sciLabel.minimumScaleFactor = 0.8;

    sciLabel.textAlignment = NSTextAlignmentNatural;
    [content addSubview:sciLabel];

    sciTrack = [[UIView alloc] init];
    sciTrack.backgroundColor = [UIColor colorWithWhite:1 alpha:0.16];
    sciTrack.layer.cornerRadius = 2;
    sciTrack.clipsToBounds = YES;
    sciTrack.userInteractionEnabled = NO;
    [content addSubview:sciTrack];

    sciFill = [[UIView alloc] init];
    sciFill.backgroundColor = [UIColor whiteColor];
    sciFill.userInteractionEnabled = NO;
    [sciTrack addSubview:sciFill];

    sciCancel = [UIButton buttonWithType:UIButtonTypeCustom];
    sciCancel.frame = CGRectMake(0, 0, kSCITTCancelDiameter, kSCITTCancelDiameter);
    sciCancel.backgroundColor = [UIColor colorWithWhite:1 alpha:0.18];
    sciCancel.layer.cornerRadius = kSCITTCancelDiameter / 2;
    sciCancel.layer.cornerCurve = kCACornerCurveContinuous;
    UIImageSymbolConfiguration *xConfig = [UIImageSymbolConfiguration configurationWithPointSize:12 weight:UIImageSymbolWeightHeavy];
    [sciCancel setImage:[UIImage systemImageNamed:@"xmark" withConfiguration:xConfig] forState:UIControlStateNormal];
    sciCancel.tintColor = [UIColor whiteColor];
    sciCancel.accessibilityLabel = SCILocalized(@"save_cancel");
    [sciCancel addTarget:(id)self action:@selector(cancelPressedDown:) forControlEvents:UIControlEventTouchDown];
    [sciCancel addTarget:(id)self action:@selector(cancelReleased:)
        forControlEvents:UIControlEventTouchUpOutside | UIControlEventTouchCancel | UIControlEventTouchDragExit];
    [sciCancel addTarget:(id)self action:@selector(cancelTapped:) forControlEvents:UIControlEventTouchUpInside];
    sciCancel.hidden = YES;
    [content addSubview:sciCancel];

    [window addSubview:sciBanner];
}

+ (void)layout:(UIWindow *)window {
    CGFloat width = MIN(320, window.bounds.size.width - 32);
    CGFloat height = kSCITTBannerHeight;

    CGFloat top = window.safeAreaInsets.top + 8;

    sciBanner.frame = CGRectMake((window.bounds.size.width - width) / 2, top, width, height);

    // The text and the bar stop short of the cancel button when it is there, and run to the edge when it is not.
    CGFloat right = sciCancellable ? 12 + kSCITTCancelDiameter + 10 : 18;

    CGFloat text = 12 + kSCITTTileDiameter + 10;
    sciTile.frame = CGRectMake(12, (height - kSCITTTileDiameter) / 2, kSCITTTileDiameter, kSCITTTileDiameter);
    sciIcon.frame = CGRectInset(sciTile.frame, 7, 7);
    sciLabel.frame = CGRectMake(text, 10, width - text - right, 18);
    sciTrack.frame = CGRectMake(text, height - 17, width - text - right, 4);
    sciCancel.frame = CGRectMake(width - 12 - kSCITTCancelDiameter, (height - kSCITTCancelDiameter) / 2,
                                 kSCITTCancelDiameter, kSCITTCancelDiameter);
}

/// The accent of the banner's current state: the icon, its tile and the bar.
+ (void)tint:(UIColor *)color {
    sciIcon.tintColor = color;
    sciTile.backgroundColor = [color colorWithAlphaComponent:0.22];
    sciFill.backgroundColor = color;
}

+ (void)setCancelHandler:(void (^)(void))handler {
    sciCancelHandler = [handler copy];
}

+ (void)showText:(NSString *)text symbol:(NSString *)symbol progress:(CGFloat)progress {
    [self present:text symbol:symbol progress:progress cancellable:YES];
}

+ (void)present:(NSString *)text symbol:(NSString *)symbol progress:(CGFloat)progress cancellable:(BOOL)cancellable {
    dispatch_async(dispatch_get_main_queue(), ^{
        UIWindow *window = [self window];
        if (!window) return;

        if (!sciBanner || sciBanner.window != window) {
            [sciBanner removeFromSuperview];
            [self build:window];
        }

        // The button belongs to a banner that is working and that has something to cancel.
        sciCancellable = cancellable && sciCancelHandler != nil;
        sciCancel.hidden = !sciCancellable;
        sciCancel.alpha = 1;
        sciCancel.enabled = YES;
        sciCancel.transform = CGAffineTransformIdentity;

        [self layout:window];

        // A banner that was last a notice had its bar hidden; every other state shows it.
        sciTrack.hidden = NO;
        [self tint:SCIAccent()];

        sciLabel.text = text;
        sciIcon.image = [UIImage systemImageNamed:symbol];

        CGFloat clamped = MAX(0, MIN(1, progress));
        CGFloat full = sciTrack.bounds.size.width;

        if (progress < 0) {
            sciFill.frame = CGRectMake(0, 0, full * 0.25, 4);

            [UIView animateWithDuration:0.9
                                  delay:0
                                options:UIViewAnimationOptionRepeat |
                                        UIViewAnimationOptionAutoreverse |
                                        UIViewAnimationOptionCurveEaseInOut
                             animations:^{
                sciFill.frame = CGRectMake(full * 0.75, 0, full * 0.25, 4);
            } completion:nil];
        } else {
            [sciFill.layer removeAllAnimations];
            [UIView animateWithDuration:0.2 animations:^{
                sciFill.frame = CGRectMake(0, 0, full * clamped, 4);
            }];
        }

        if (sciBanner.alpha < 1) {
            sciBanner.transform = CGAffineTransformMakeTranslation(0, -12);
            [UIView animateWithDuration:0.28
                                  delay:0
                 usingSpringWithDamping:0.85
                  initialSpringVelocity:0
                                options:UIViewAnimationOptionCurveEaseOut
                             animations:^{
                sciBanner.alpha = 1;
                sciBanner.transform = CGAffineTransformIdentity;
            } completion:nil];
        }
    });
}

+ (void)finishWithText:(NSString *)text ok:(BOOL)ok {
    [self present:text
           symbol:ok ? @"checkmark.circle.fill" : @"exclamationmark.triangle.fill"
         progress:1
      cancellable:NO];

    dispatch_async(dispatch_get_main_queue(), ^{
        [self tint:ok ? [UIColor systemGreenColor] : [UIColor systemOrangeColor]];
        if (ok) [[[UINotificationFeedbackGenerator alloc] init] notificationOccurred:UINotificationFeedbackTypeSuccess];
    });

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [self dismiss];
    });
}

+ (void)noticeWithText:(NSString *)text symbol:(NSString *)symbol {
    [self present:text symbol:symbol progress:0 cancellable:NO];

    // Queued after the update above, on the same queue, so it applies to the banner that update built.
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!sciBanner) return;
        sciTrack.hidden = YES;
        sciLabel.frame = CGRectMake(sciLabel.frame.origin.x, (sciBanner.bounds.size.height - 18) / 2, sciLabel.frame.size.width, 18);
    });

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.2 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [self dismiss];
    });
}

+ (void)finishCancelledWithText:(NSString *)text {
    [self present:text symbol:@"xmark.circle.fill" progress:0 cancellable:NO];

    dispatch_async(dispatch_get_main_queue(), ^{
        [self tint:[UIColor colorWithWhite:1 alpha:0.7]];
        sciTrack.hidden = YES;
        if (sciBanner) {
            sciLabel.frame = CGRectMake(sciLabel.frame.origin.x, (sciBanner.bounds.size.height - 18) / 2, sciLabel.frame.size.width, 18);
        }
    });

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(1.8 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [self dismiss];
    });
}

+ (void)cancelPressedDown:(UIButton *)button {
    [UIView animateWithDuration:0.12 animations:^{
        button.transform = CGAffineTransformMakeScale(0.86, 0.86);
        button.backgroundColor = [UIColor colorWithWhite:1 alpha:0.32];
    }];
}

+ (void)cancelReleased:(UIButton *)button {
    [UIView animateWithDuration:0.18 animations:^{
        button.transform = CGAffineTransformIdentity;
        button.backgroundColor = [UIColor colorWithWhite:1 alpha:0.18];
    }];
}

+ (void)cancelTapped:(UIButton *)button {
    button.enabled = NO;   // one cancel per banner: a second tap on a half-faded button must not cancel the next download too
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium] impactOccurred];
    void (^handler)(void) = sciCancelHandler;
    if (handler) handler();
}

+ (void)dismiss {
    dispatch_async(dispatch_get_main_queue(), ^{
        if (!sciBanner) return;

        UIVisualEffectView *going = sciBanner;
        sciBanner = nil;

        [UIView animateWithDuration:0.22 animations:^{
            going.alpha = 0;
            going.transform = CGAffineTransformMakeTranslation(0, -12);
        } completion:^(BOOL finished) {
            [going removeFromSuperview];
        }];

        [self tint:SCIAccent()];
    });
}

@end
