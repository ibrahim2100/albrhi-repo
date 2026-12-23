#import "SCIYTSettingsController.h"
#import "SCIYTSubpageController.h"
#import "../Settings/SCIYTSettingsRegistry.h"
#import "../Tweak.h"
#import "../SCILog.h"
#import "../Localization/SCILocalize.h"
#import "../Diagnostics/SCIYTDiagnostics.h"
#import "SCIYTWindow.h"

/// A view whose own layer is the gradient, so it follows the view's size with no help.
@interface SCIYTGradientView : UIView
@end

@implementation SCIYTGradientView
+ (Class)layerClass { return [CAGradientLayer class]; }
@end

/// Makes a presented screen read in the direction of the language chosen in it, which may not
/// be the device's.
static void SCIApplyDirection(UIViewController *presented) {
    UITraitCollection *traits = nil;
    if (SCILanguageOverride()) {
        traits = [UITraitCollection traitCollectionWithLayoutDirection:
                  SCIInterfaceIsArabic() ? UITraitEnvironmentLayoutDirectionRightToLeft
                                         : UITraitEnvironmentLayoutDirectionLeftToRight];
    }
    presented.presentationController.overrideTraitCollection = traits;

    // The navigation bar takes its direction from the app, not from the traits, and would
    // otherwise draw a back arrow pointing the wrong way.
    if ([presented isKindOfClass:[UINavigationController class]]) {
        ((UINavigationController *)presented).navigationBar.semanticContentAttribute =
            !SCILanguageOverride() ? UISemanticContentAttributeUnspecified
                : (SCIInterfaceIsArabic() ? UISemanticContentAttributeForceRightToLeft
                                          : UISemanticContentAttributeForceLeftToRight);
    }
}

@implementation SCIYTSettingsController

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = SCILocalized(@"panel_title");
    self.tableView.tableHeaderView = [self identityHeader];

    self.navigationItem.leftBarButtonItem =
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                                                      target:self
                                                      action:@selector(close)];
}

///
/// One row per registered page, and no settings at all.
///
/// This screen held every section of every feature, which worked at four pages and stopped
/// working at nine: the answer to "where is that setting" became scrolling, and a setting
/// that has to be scrolled for is a setting nobody finds twice. Nothing here knows what any
/// page contains -- only what it is called.
///
- (void)buildSections {
    NSMutableArray<SCIRow *> *rows = [NSMutableArray array];

    // Weak, and this is not decoration. The rows are held by this controller, a row holds
    // its block, and a block capturing self strongly would close the loop -- the settings
    // screen would never be released, and neither would the pages it built.
    __weak __typeof(self) weakSelf = self;

    for (SCIYTPage *page in [SCIYTSettingsRegistry pages]) {
        // The page is captured, not its index: a block reading `pages[i]` at tap time would
        // read whatever the array holds then, which is a different page the moment anything
        // else registers one.
        SCIRow *row = [SCIRow disclosureRow:page.title
                                     detail:page.detail
                                     symbol:page.symbol
                                     action:^{ [weakSelf openPage:page]; }];
        row.color = page.color;
        [rows addObject:row];
    }

    SCISection *index = [[SCISection alloc] init];
    index.rows = rows;
    index.footer = SCILocalized(@"panel_subtitle");

    self.sections = @[index];
}

- (void)openPage:(SCIYTPage *)page {
    SCIYTSubpageController *screen = [[SCIYTSubpageController alloc] initWithPage:page];

    // Pushed rather than presented, so the way back is the one iOS already put there and
    // every screen after this inherits it for free.
    [self.navigationController pushViewController:screen animated:YES];
}

static UILabel *SCIHeaderLabel(NSString *text, CGFloat size, UIFontWeight weight, CGFloat alpha) {
    UILabel *label = [[UILabel alloc] init];
    label.text = text;
    label.font = [UIFont systemFontOfSize:size weight:weight];
    label.textColor = [UIColor colorWithWhite:1.0 alpha:alpha];
    // Explicit: "natural" follows the app's direction, not the language chosen here.
    label.textAlignment = SCIInterfaceIsArabic() ? NSTextAlignmentRight : NSTextAlignmentLeft;
    label.adjustsFontSizeToFitWidth = YES;
    label.minimumScaleFactor = 0.7;
    return label;
}

///
/// The identity card: who this is, what it is running on, whether it took, and the language.
///
/// The health line reads the runtime, not a constant: if the classes the features hook are not
/// there, it says so here, at the top, before anything else is read. Every earlier version
/// put that answer somewhere the user had to go looking for -- and in 0.1.0 it was behind
/// the very thing that had failed.
///
- (UIView *)identityHeader {
    UIView *host = [[UIView alloc] initWithFrame:CGRectMake(0, 0, CGRectGetWidth(self.view.bounds), 180)];
    host.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    SCIYTGradientView *card = [[SCIYTGradientView alloc] init];
    CAGradientLayer *gradient = (CAGradientLayer *)card.layer;
    gradient.colors = @[(id)SCIAccent().CGColor,
                        (id)[UIColor colorWithRed:0.40 green:0.05 blue:0.35 alpha:1.0].CGColor];
    gradient.startPoint = CGPointMake(0, 0);
    gradient.endPoint = CGPointMake(1, 1);
    card.layer.cornerRadius = 24;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [host addSubview:card];

    BOOL healthy = [SCIYTDiagnostics featuresAttached];

    UILabel *name = SCIHeaderLabel(SCILocalized(@"brand_name"), 28, UIFontWeightHeavy, 1.0);
    // Latin runs kept whole on an Arabic line.
    UILabel *version = SCIHeaderLabel([NSString stringWithFormat:@"\u2068%@\u2069  ·  \u2068YouTube %@\u2069",
                                       SCIVersionString, [SCIYTDiagnostics appVersion]],
                                      12, UIFontWeightMedium, 0.80);
    UILabel *status = SCIHeaderLabel([NSString stringWithFormat:@"%@ %@", healthy ? @"●" : @"▲",
                                      healthy ? SCILocalized(@"identity_attached") : SCILocalized(@"identity_partial")],
                                     12, UIFontWeightSemibold, 1.0);

    UIImageView *glyph = [[UIImageView alloc] initWithImage:
        [UIImage systemImageNamed:@"play.rectangle.fill"
                withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:30 weight:UIImageSymbolWeightBold]]];
    glyph.tintColor = [UIColor colorWithWhite:1.0 alpha:0.9];
    [glyph setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *names = [[UIStackView alloc] initWithArrangedSubviews:@[name, version, status]];
    names.axis = UILayoutConstraintAxisVertical;
    names.spacing = 2;
    UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[names, glyph]];
    top.alignment = UIStackViewAlignmentCenter;
    top.spacing = 12;

    UISegmentedControl *language = [[UISegmentedControl alloc]
        initWithItems:@[SCILocalized(@"lang_auto"), @"العربية", @"English"]];
    NSString *chosen = SCILanguageOverride();
    language.selectedSegmentIndex = [chosen isEqualToString:@"ar"] ? 1 : ([chosen isEqualToString:@"en"] ? 2 : 0);
    language.selectedSegmentTintColor = UIColor.whiteColor;
    language.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.22];
    [language setTitleTextAttributes:@{NSForegroundColorAttributeName: UIColor.whiteColor,
                                       NSFontAttributeName: [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold]}
                            forState:UIControlStateNormal];
    [language setTitleTextAttributes:@{NSForegroundColorAttributeName: UIColor.blackColor}
                            forState:UIControlStateSelected];
    [language addTarget:self action:@selector(languageChanged:) forControlEvents:UIControlEventValueChanged];
    language.accessibilityLabel = SCILocalized(@"language_title");

    UIStackView *column = [[UIStackView alloc] initWithArrangedSubviews:@[top, language]];
    column.axis = UILayoutConstraintAxisVertical;
    column.spacing = 14;
    column.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:column];

    [NSLayoutConstraint activateConstraints:@[
        [card.leadingAnchor constraintEqualToAnchor:host.layoutMarginsGuide.leadingAnchor],
        [card.trailingAnchor constraintEqualToAnchor:host.layoutMarginsGuide.trailingAnchor],
        [card.topAnchor constraintEqualToAnchor:host.topAnchor constant:8],
        [card.heightAnchor constraintEqualToConstant:164],
        [column.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18],
        [column.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18],
        [column.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [language.heightAnchor constraintEqualToConstant:32],
    ]];

    return host;
}

/// The whole screen is rebuilt in the new language at once: every title is asked for again.
- (void)languageChanged:(UISegmentedControl *)control {
    SCISetLanguageOverride(control.selectedSegmentIndex == 1 ? @"ar" : (control.selectedSegmentIndex == 2 ? @"en" : nil));
    [[[UISelectionFeedbackGenerator alloc] init] selectionChanged];

    UINavigationController *nav = self.navigationController;
    SCIApplyDirection(nav);
    [nav setViewControllers:@[[[SCIYTSettingsController alloc] init]] animated:NO];
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

// MARK: - Presentation

+ (UIViewController *)topMostController {
    return SCIYTTopViewController();
}

+ (void)present {
    UIViewController *host = [self topMostController];
    if (!host) {
        SCILogV(@"settings: nothing to present from");
        return;
    }

    if (host.isBeingPresented || host.isBeingDismissed) {
        SCILogV(@"settings: host is mid-transition, not presenting");
        return;
    }

    // The guard stays even though a table view is far less likely to throw than the
    // hand-built panel it replaces. It is not there because this code is expected to fail;
    // it is there because a tweak whose job is to report what is happening must never be the
    // reason the app stops.
    @try {
        SCIYTSettingsController *settings = [[SCIYTSettingsController alloc] init];
        UINavigationController *nav =
            [[UINavigationController alloc] initWithRootViewController:settings];

        nav.modalPresentationStyle = UIModalPresentationFullScreen;
        nav.navigationBar.tintColor = SCIAccent();
        SCIApplyDirection(nav);

        // Forced inside the guard, so a layout fault lands here rather than later inside
        // UIKit's transition where it would be out of reach.
        (void)settings.view;

        [host presentViewController:nav animated:YES completion:nil];
    } @catch (NSException *exception) {
        [SCIYTDiagnostics recordPanelFailure:
            [NSString stringWithFormat:@"%@: %@", exception.name, exception.reason]];

        NSLog(@"[AlbrhiYT] the settings screen could not be built: %@ — %@",
              exception.name, exception.reason);
    }
}

@end
