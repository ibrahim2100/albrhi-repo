#import "SCIBanner.h"
#import "../Localization/SCILocalize.h"

static const CGFloat kSCIBannerHeight = 60.0;

/// The capsule. A touch passes through it everywhere but on the ✕.
@interface SCIBannerView : UIView
@property (nonatomic, strong) UIVisualEffectView *material;
@property (nonatomic, strong) UIView *tile;
@property (nonatomic, strong) UIImageView *icon;
@property (nonatomic, strong) UIActivityIndicatorView *spinner;
@property (nonatomic, strong) UILabel *title;
@property (nonatomic, strong) UILabel *subtitle;
@property (nonatomic, strong) UIProgressView *bar;
@property (nonatomic, strong) UIButton *cancel;
@property (nonatomic, copy) void (^onCancel)(void);
@end

static SCIBannerView *sciBanner = nil;
static NSUInteger sciBannerToken = 0;

@implementation SCIBannerView

- (instancetype)init {
    if (!(self = [super initWithFrame:CGRectZero])) return nil;

    BOOL rtl = [SCILocalize isRTL];
    UISemanticContentAttribute direction = rtl ? UISemanticContentAttributeForceRightToLeft
                                               : UISemanticContentAttributeForceLeftToRight;

    self.translatesAutoresizingMaskIntoConstraints = NO;
    self.layer.shadowColor = [UIColor blackColor].CGColor;
    self.layer.shadowOpacity = 0.35;
    self.layer.shadowRadius = 14.0;
    self.layer.shadowOffset = CGSizeMake(0, 6);

    _material = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemChromeMaterialDark]];
    _material.translatesAutoresizingMaskIntoConstraints = NO;
    _material.layer.cornerRadius = kSCIBannerHeight / 2.0;
    _material.layer.cornerCurve = kCACornerCurveContinuous;
    _material.layer.borderWidth = 0.5;
    _material.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.16].CGColor;
    _material.clipsToBounds = YES;
    [self addSubview:_material];

    _tile = [[UIView alloc] init];
    _tile.layer.cornerRadius = 18.0;
    _icon = [[UIImageView alloc] init];
    _icon.contentMode = UIViewContentModeCenter;
    _icon.translatesAutoresizingMaskIntoConstraints = NO;
    _spinner = [[UIActivityIndicatorView alloc] initWithActivityIndicatorStyle:UIActivityIndicatorViewStyleMedium];
    _spinner.translatesAutoresizingMaskIntoConstraints = NO;
    _spinner.color = [UIColor whiteColor];
    [_tile addSubview:_icon];
    [_tile addSubview:_spinner];

    _title = [[UILabel alloc] init];
    _title.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];
    _title.textColor = [UIColor whiteColor];
    _subtitle = [[UILabel alloc] init];
    _subtitle.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightRegular];
    _subtitle.textColor = [UIColor colorWithWhite:1 alpha:0.65];
    for (UILabel *label in @[_title, _subtitle]) {
        label.textAlignment = rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
    }
    _bar = [[UIProgressView alloc] initWithProgressViewStyle:UIProgressViewStyleDefault];
    _bar.trackTintColor = [UIColor colorWithWhite:1 alpha:0.18];
    // Fills from the left in both languages (the owner's choice).
    _bar.semanticContentAttribute = UISemanticContentAttributeForceLeftToRight;

    UIStackView *text = [[UIStackView alloc] initWithArrangedSubviews:@[_title, _bar, _subtitle]];
    text.axis = UILayoutConstraintAxisVertical;
    text.spacing = 3.0;

    _cancel = [UIButton buttonWithType:UIButtonTypeSystem];
    [_cancel setImage:[UIImage systemImageNamed:@"xmark"
                              withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightHeavy]]
             forState:UIControlStateNormal];
    _cancel.tintColor = [UIColor whiteColor];
    _cancel.backgroundColor = [UIColor colorWithWhite:1 alpha:0.18];
    _cancel.layer.cornerRadius = 15.0;
    [_cancel addTarget:self action:@selector(cancelTapped) forControlEvents:UIControlEventTouchUpInside];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[_tile, text, _cancel]];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 11.0;
    row.semanticContentAttribute = direction;
    [_material.contentView addSubview:row];

    [NSLayoutConstraint activateConstraints:@[
        [_material.topAnchor constraintEqualToAnchor:self.topAnchor],
        [_material.bottomAnchor constraintEqualToAnchor:self.bottomAnchor],
        [_material.leftAnchor constraintEqualToAnchor:self.leftAnchor],
        [_material.rightAnchor constraintEqualToAnchor:self.rightAnchor],
        [row.leftAnchor constraintEqualToAnchor:_material.contentView.leftAnchor constant:10],
        [row.rightAnchor constraintEqualToAnchor:_material.contentView.rightAnchor constant:-14],
        [row.centerYAnchor constraintEqualToAnchor:_material.contentView.centerYAnchor],
        [_tile.widthAnchor constraintEqualToConstant:36], [_tile.heightAnchor constraintEqualToConstant:36],
        [_cancel.widthAnchor constraintEqualToConstant:30], [_cancel.heightAnchor constraintEqualToConstant:30],
        [_icon.centerXAnchor constraintEqualToAnchor:_tile.centerXAnchor],
        [_icon.centerYAnchor constraintEqualToAnchor:_tile.centerYAnchor],
        [_spinner.centerXAnchor constraintEqualToAnchor:_tile.centerXAnchor],
        [_spinner.centerYAnchor constraintEqualToAnchor:_tile.centerYAnchor],
        [self.heightAnchor constraintEqualToConstant:kSCIBannerHeight],
        [self.widthAnchor constraintGreaterThanOrEqualToConstant:230],
    ]];
    return self;
}

- (void)cancelTapped {
    void (^handler)(void) = self.onCancel;
    SCIBannerHide();
    if (handler) handler();
}

- (UIView *)hitTest:(CGPoint)point withEvent:(UIEvent *)event {
    if (self.cancel.hidden || self.alpha < 0.5) return nil;
    CGPoint inside = [self.cancel convertPoint:point fromView:self];
    return CGRectContainsPoint(CGRectInset(self.cancel.bounds, -8, -8), inside) ? self.cancel : nil;
}

- (void)tintWith:(UIColor *)color symbol:(NSString *)symbol {
    self.tile.backgroundColor = [color colorWithAlphaComponent:0.24];
    self.icon.tintColor = color;
    self.bar.progressTintColor = color;
    self.icon.image = symbol ? [UIImage systemImageNamed:symbol
                                       withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:17 weight:UIImageSymbolWeightSemibold]] : nil;
}

@end

static UIWindow *SCIBannerWindow(void) {
    for (UIScene *scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) return window;
        }
        return ((UIWindowScene *)scene).windows.firstObject;
    }
    return nil;
}

/// The banner on screen, made and slid in when there is none.
static SCIBannerView *SCIBannerPresent(void) {
    UIWindow *window = SCIBannerWindow();
    if (!window) return nil;

    if (sciBanner && sciBanner.superview == window) {
        [window bringSubviewToFront:sciBanner];
        return sciBanner;
    }

    [sciBanner removeFromSuperview];
    sciBanner = [[SCIBannerView alloc] init];
    [window addSubview:sciBanner];
    [NSLayoutConstraint activateConstraints:@[
        [sciBanner.topAnchor constraintEqualToAnchor:window.safeAreaLayoutGuide.topAnchor constant:8],
        [sciBanner.centerXAnchor constraintEqualToAnchor:window.centerXAnchor],
        [sciBanner.widthAnchor constraintLessThanOrEqualToAnchor:window.widthAnchor constant:-32],
    ]];
    [window layoutIfNeeded];

    sciBanner.alpha = 0;
    sciBanner.transform = CGAffineTransformConcat(CGAffineTransformMakeScale(0.9, 0.9), CGAffineTransformMakeTranslation(0, -24));
    [UIView animateWithDuration:0.45 delay:0 usingSpringWithDamping:0.75 initialSpringVelocity:0.6
                        options:UIViewAnimationOptionAllowUserInteraction animations:^{
        sciBanner.alpha = 1;
        sciBanner.transform = CGAffineTransformIdentity;
    } completion:nil];
    return sciBanner;
}

static void SCIOnMain(void (^block)(void)) {
    if ([NSThread isMainThread]) block();
    else dispatch_async(dispatch_get_main_queue(), block);
}

void SCIBannerHide(void) {
    SCIOnMain(^{
        sciBannerToken++;
        SCIBannerView *leaving = sciBanner;
        sciBanner = nil;
        if (!leaving) return;
        [UIView animateWithDuration:0.22 animations:^{
            leaving.alpha = 0;
            leaving.transform = CGAffineTransformMakeTranslation(0, -18);
        } completion:^(BOOL finished) {
            [leaving removeFromSuperview];
        }];
    });
}

void SCIBannerShow(NSString *title, NSString *subtitle, NSString *symbol, UIColor *color, NSTimeInterval duration) {
    SCIOnMain(^{
        SCIBannerView *banner = SCIBannerPresent();
        if (!banner) return;

        [banner tintWith:color symbol:symbol];
        [banner.spinner stopAnimating];
        banner.title.text = title;
        banner.subtitle.text = subtitle;
        banner.subtitle.hidden = subtitle.length == 0;
        banner.bar.hidden = YES;
        banner.cancel.hidden = YES;
        banner.onCancel = nil;

        NSUInteger token = ++sciBannerToken;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(duration * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (token == sciBannerToken) SCIBannerHide();
        });
    });
}

void SCIBannerProgress(NSString *title, float fraction, void (^cancel)(void)) {
    SCIOnMain(^{
        SCIBannerView *banner = SCIBannerPresent();
        if (!banner) return;

        sciBannerToken++;   // a pending auto-dismiss belongs to an earlier notice
        BOOL known = fraction >= 0;
        [banner tintWith:[UIColor colorWithRed:0.35 green:0.65 blue:1.0 alpha:1.0] symbol:known ? @"arrow.down" : nil];
        if (known) [banner.spinner stopAnimating];
        else [banner.spinner startAnimating];

        banner.title.text = title;
        banner.bar.hidden = !known;
        banner.subtitle.hidden = !known;
        if (known) {
            [banner.bar setProgress:fraction animated:YES];
            banner.subtitle.text = [NSString stringWithFormat:@"%d%%", (int)(fraction * 100)];
        }
        banner.onCancel = cancel;
        banner.cancel.hidden = cancel == nil;
    });
}
