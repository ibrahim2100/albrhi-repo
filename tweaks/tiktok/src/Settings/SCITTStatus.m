//
//  SCITTStatus.m
//  Albrhi for TikTok
//
//  The Status screen.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "../UI/SCITTMark.h"
#import "SCITTStatus.h"
#import "SCITTSectionRegistry.h"
#import "SCITTChoiceList.h"
#import "SCITTRowIcon.h"
#import "SCITTReport.h"
#import "../UI/SCITTWelcome.h"
#import "../Tweak.h"
#import "../Prefs.h"
#import "../Localization/SCILocalize.h"
#import "../Features/Storage/SCITTCache.h"
#import "shared/src/SCIPanelGate.h"

// MARK: - The identity header

/// A view whose own layer is the gradient, so it follows the view's size with no help.
@interface SCITTGradientView : UIView
@end

@implementation SCITTGradientView
+ (Class)layerClass { return [CAGradientLayer class]; }
@end

/// Text aligned for the language chosen here. "Natural" alignment follows the app's direction,
/// so English on an Arabic account wrapped against the right edge.
static NSAttributedString *SCITTAligned(NSString *text, UIFont *font, UIColor *color) {
    NSMutableParagraphStyle *paragraph = [[NSMutableParagraphStyle alloc] init];
    BOOL arabic = SCIInterfaceIsArabic();
    paragraph.alignment = arabic ? NSTextAlignmentRight : NSTextAlignmentLeft;
    paragraph.baseWritingDirection = arabic ? NSWritingDirectionRightToLeft : NSWritingDirectionLeftToRight;
    return [[NSAttributedString alloc] initWithString:text attributes:@{
        NSParagraphStyleAttributeName: paragraph,
        NSFontAttributeName: font,
        NSForegroundColorAttributeName: color,
    }];
}

/// Makes the settings sheet read in the direction of the language chosen in it.
static void SCITTApplyDirection(UIViewController *presented) {
    UITraitCollection *traits = nil;
    if (SCILanguageOverride()) {
        traits = [UITraitCollection traitCollectionWithLayoutDirection:
                  SCIInterfaceIsArabic() ? UITraitEnvironmentLayoutDirectionRightToLeft
                                         : UITraitEnvironmentLayoutDirectionLeftToRight];
    }
    presented.presentationController.overrideTraitCollection = traits;
}

/// The card at the top: who this is, what it is running on, how much is on, and the language.
@interface SCITTHeader : UICollectionViewCell
@property (nonatomic, strong) SCITTGradientView *card;
@property (nonatomic, strong) UILabel *name;
@property (nonatomic, strong) UILabel *versions;
@property (nonatomic, strong) UILabel *state;
@property (nonatomic, strong) UISegmentedControl *language;
@property (nonatomic, copy) void (^languagePicked)(NSString *_Nullable code);
@end

@implementation SCITTHeader

- (instancetype)initWithFrame:(CGRect)frame {
    if (!(self = [super initWithFrame:frame])) return nil;

    self.card = [[SCITTGradientView alloc] init];
    CAGradientLayer *gradient = (CAGradientLayer *)self.card.layer;
    gradient.colors = @[(id)SCIAccent().CGColor,
                        (id)[UIColor colorWithRed:0.33 green:0.10 blue:0.45 alpha:1.0].CGColor];
    gradient.startPoint = CGPointMake(0, 0);
    gradient.endPoint = CGPointMake(1, 1);
    self.card.layer.cornerRadius = 24;
    self.card.layer.cornerCurve = kCACornerCurveContinuous;
    self.card.clipsToBounds = YES;

    UIImageView *mark = [[UIImageView alloc] initWithImage:SCITTMarkImage(40, UIColor.whiteColor)];
    mark.contentMode = UIViewContentModeScaleAspectFit;
    mark.isAccessibilityElement = NO;
    [mark setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    self.name = [[UILabel alloc] init];
    self.name.font = [UIFont systemFontOfSize:28 weight:UIFontWeightHeavy];
    self.name.textColor = UIColor.whiteColor;
    self.versions = [[UILabel alloc] init];
    self.versions.font = [UIFont monospacedDigitSystemFontOfSize:12 weight:UIFontWeightMedium];
    self.versions.textColor = [UIColor colorWithWhite:1.0 alpha:0.80];
    self.state = [[UILabel alloc] init];
    self.state.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    self.state.textColor = UIColor.whiteColor;
    self.state.numberOfLines = 0;

    self.language = [[UISegmentedControl alloc] initWithItems:@[SCILocalized(@"lang_auto"), @"العربية", @"English"]];
    self.language.selectedSegmentTintColor = UIColor.whiteColor;
    self.language.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.22];
    [self.language setTitleTextAttributes:@{NSForegroundColorAttributeName: UIColor.whiteColor,
                                            NSFontAttributeName: [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold]}
                                 forState:UIControlStateNormal];
    [self.language setTitleTextAttributes:@{NSForegroundColorAttributeName: UIColor.blackColor}
                                 forState:UIControlStateSelected];
    [self.language addTarget:self action:@selector(picked) forControlEvents:UIControlEventValueChanged];

    UIStackView *names = [[UIStackView alloc] initWithArrangedSubviews:@[self.name, self.versions, self.state]];
    names.axis = UILayoutConstraintAxisVertical;
    names.spacing = 2;
    UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[names, mark]];
    top.alignment = UIStackViewAlignmentCenter;
    top.spacing = 12;
    UIStackView *column = [[UIStackView alloc] initWithArrangedSubviews:@[top, self.language]];
    column.axis = UILayoutConstraintAxisVertical;
    column.spacing = 14;

    self.card.translatesAutoresizingMaskIntoConstraints = NO;
    column.translatesAutoresizingMaskIntoConstraints = NO;
    [self.contentView addSubview:self.card];
    [self.card addSubview:column];

    [NSLayoutConstraint activateConstraints:@[
        [self.card.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:4],
        [self.card.bottomAnchor constraintEqualToAnchor:self.contentView.bottomAnchor constant:-4],
        [self.card.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:16],
        [self.card.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-16],
        [column.topAnchor constraintEqualToAnchor:self.card.topAnchor constant:18],
        [column.bottomAnchor constraintEqualToAnchor:self.card.bottomAnchor constant:-16],
        [column.leadingAnchor constraintEqualToAnchor:self.card.leadingAnchor constant:18],
        [column.trailingAnchor constraintEqualToAnchor:self.card.trailingAnchor constant:-18],
    ]];
    return self;
}

- (void)picked {
    NSInteger index = self.language.selectedSegmentIndex;
    if (self.languagePicked) self.languagePicked(index == 1 ? @"ar" : (index == 2 ? @"en" : nil));
}

@end

// MARK: - The screen

@interface SCITTStatus () <UICollectionViewDataSource, UICollectionViewDelegate>
@property (nonatomic, strong) UICollectionView *collection;
@property (nonatomic, strong) NSArray<NSDictionary *> *sections;

/// The section this page is showing, or nil for the root.
@property (nonatomic, strong, nullable) NSDictionary *focus;

@property (nonatomic, strong) UICollectionViewCellRegistration *headerRegistration;
@property (nonatomic, strong) UICollectionViewCellRegistration *categoryRegistration;
@property (nonatomic, strong) UICollectionViewCellRegistration *optionRegistration;
@property (nonatomic, strong) UISelectionFeedbackGenerator *haptic;
/// The cache-size observer, removed with the page so pushed pages do not pile observers up.
@property (nonatomic, strong, nullable) id cacheObserver;
@end

@implementation SCITTStatus

+ (void)present {
    SCITTStatus *screen = [[SCITTStatus alloc] init];

    UINavigationController *host = [[UINavigationController alloc] initWithRootViewController:screen];
    host.modalPresentationStyle = UIModalPresentationPageSheet;
    host.view.tintColor = SCIAccent();
    host.navigationBar.tintColor = SCIAccent();
    SCITTApplyDirection(host);

    UIWindow *key = nil;
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]] || scene.activationState != UISceneActivationStateForegroundActive) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) { key = window; break; }
        }
        if (key) break;
    }
    if (!key) {
        for (UIWindow *window in [UIApplication sharedApplication].windows) {
            if (window.isKeyWindow) { key = window; break; }
        }
    }

    UIViewController *top = key.rootViewController;
    while (top.presentedViewController) top = top.presentedViewController;
    if (!top) return;

    if ([top isKindOfClass:[UINavigationController class]] &&
        [((UINavigationController *)top).viewControllers.firstObject isKindOfClass:[SCITTStatus class]]) return;

    [top presentViewController:host animated:YES completion:nil];
}

// MARK: Layout

/// A plain full-width item for the header, and the system's inset-grouped list for everything else.
- (UICollectionViewLayout *)buildLayout {
    __weak typeof(self) weakSelf = self;
    return [[UICollectionViewCompositionalLayout alloc] initWithSectionProvider:
        ^NSCollectionLayoutSection *(NSInteger index, id<NSCollectionLayoutEnvironment> environment) {
        typeof(self) self = weakSelf;

        if (self && !self.focus && index == 0) {
            NSCollectionLayoutSize *size = [NSCollectionLayoutSize
                sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1.0]
                       heightDimension:[NSCollectionLayoutDimension estimatedDimension:170]];
            NSCollectionLayoutItem *item = [NSCollectionLayoutItem itemWithLayoutSize:[NSCollectionLayoutSize
                sizeWithWidthDimension:[NSCollectionLayoutDimension fractionalWidthDimension:1.0]
                       heightDimension:[NSCollectionLayoutDimension estimatedDimension:170]]];
            NSCollectionLayoutGroup *group = [NSCollectionLayoutGroup verticalGroupWithLayoutSize:size subitems:@[item]];
            return [NSCollectionLayoutSection sectionWithGroup:group];
        }

        UICollectionLayoutListConfiguration *list =
            [[UICollectionLayoutListConfiguration alloc] initWithAppearance:UICollectionLayoutListAppearanceInsetGrouped];
        list.backgroundColor = [UIColor clearColor];
        return [NSCollectionLayoutSection sectionWithListConfiguration:list layoutEnvironment:environment];
    }];
}

- (void)registerHeaderCell {
    __weak typeof(self) weakSelf = self;

    self.headerRegistration = [UICollectionViewCellRegistration registrationWithCellClass:[SCITTHeader class]
        configurationHandler:^(SCITTHeader *cell, NSIndexPath *indexPath, id item) {
        typeof(self) self = weakSelf;
        if (!self) return;
        cell.name.text = SCILocalized(@"brand_name");
        NSTextAlignment side = SCIInterfaceIsArabic() ? NSTextAlignmentRight : NSTextAlignmentLeft;
        cell.name.textAlignment = cell.versions.textAlignment = cell.state.textAlignment = side;
        NSString *chosen = SCILanguageOverride();
        cell.language.selectedSegmentIndex = [chosen isEqualToString:@"ar"] ? 1 : ([chosen isEqualToString:@"en"] ? 2 : 0);
        cell.languagePicked = ^(NSString *code) { [weakSelf useLanguage:code]; };
        cell.versions.text = [NSString stringWithFormat:@"\u2068%@\u2069  ·  \u2068TikTok %@\u2069", SCIVersionString,
            [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?"];

        if (SCIPanelAllowsThisApp()) {
            NSInteger on = 0, total = 0;
            for (NSDictionary *section in self.sections) {
                NSInteger sectionOn = 0, sectionTotal = 0;
                [self countOn:&sectionOn of:&sectionTotal in:section[kSCISectionRows]];
                on += sectionOn; total += sectionTotal;
            }
            cell.state.text = [NSString stringWithFormat:SCILocalized(@"hero_tally"), (long)on, (long)total];
        } else {
            cell.state.text = [@"▲ " stringByAppendingString:SCILocalized(@"gate_off")];
        }
    }];
}

- (void)registerCategoryCells {
    __weak typeof(self) weakSelf = self;

    // One row per registered section: icon, name, "3/5", and the chevron.
    self.categoryRegistration = [UICollectionViewCellRegistration registrationWithCellClass:[UICollectionViewListCell class]
        configurationHandler:^(UICollectionViewListCell *cell, NSIndexPath *indexPath, NSDictionary *section) {
        typeof(self) self = weakSelf;
        if (!self) return;

        UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
        content.text = section[kSCISectionTitle];
        content.secondaryText = section[kSCISectionNote];
        content.secondaryTextProperties.color = [UIColor secondaryLabelColor];
        content.textToSecondaryTextVerticalPadding = 3;
        if (SCILanguageOverride()) {
            content.attributedText = SCITTAligned(content.text, content.textProperties.font, UIColor.labelColor);
            content.secondaryAttributedText = SCITTAligned(content.secondaryText, content.secondaryTextProperties.font,
                                                           UIColor.secondaryLabelColor);
        }
        content.image = SCITTTileIcon(section[kSCISectionIcon] ?: @"square.grid.2x2", section[kSCISectionColor]);
        content.imageProperties.reservedLayoutSize = CGSizeMake(30, 30);
        content.imageProperties.maximumSize = CGSizeMake(30, 30);
        content.imageToTextPadding = 12;
        cell.contentConfiguration = content;

        NSInteger on = 0, total = 0;
        [self countOn:&on of:&total in:section[kSCISectionRows]];
        NSMutableArray *accessories = [NSMutableArray array];
        if (total > 0) {
            UICellAccessoryLabel *count = [[UICellAccessoryLabel alloc] initWithText:
                [NSString stringWithFormat:@"%ld/%ld", (long)on, (long)total]];
            count.font = [UIFont monospacedDigitSystemFontOfSize:15 weight:UIFontWeightRegular];
            [accessories addObject:count];
        } else {
            // A section of choices and actions has no "3/5"; with exactly one choice, what is chosen is the useful thing to show.
            NSDictionary *only = nil;
            NSInteger choices = 0;
            for (NSDictionary *row in section[kSCISectionRows]) {
                if (![row[kSCIRowKind] isEqualToString:kSCIKindChoice]) continue;
                only = row; choices++;
            }
            NSString *current = choices == 1 ? SCITTChoiceCurrentTitle(only[kSCIRowOptions], only[kSCIRowPref]) : nil;
            if (current.length && current.length <= 16) {
                UICellAccessoryLabel *value = [[UICellAccessoryLabel alloc] initWithText:current];
                value.font = [UIFont systemFontOfSize:15 weight:UIFontWeightRegular];
                [accessories addObject:value];
            }
        }
        [accessories addObject:[[UICellAccessoryDisclosureIndicator alloc] init]];
        cell.accessories = accessories;
    }];
}

- (void)registerOptionCells {
    __weak typeof(self) weakSelf = self;

    // One option: icon, name, what it does underneath, and the switch / the current value / the chevron.
    self.optionRegistration = [UICollectionViewCellRegistration registrationWithCellClass:[UICollectionViewListCell class]
        configurationHandler:^(UICollectionViewListCell *cell, NSIndexPath *indexPath, NSDictionary *row) {
        typeof(self) self = weakSelf;
        if (!self) return;

        UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
        content.text = row[kSCIRowTitle];
        content.textProperties.numberOfLines = 0;
        content.secondaryText = row[kSCIRowNote];
        content.secondaryTextProperties.numberOfLines = 0;
        content.secondaryTextProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
        content.secondaryTextProperties.color = [row[kSCIRowWarns] boolValue] ? [UIColor systemOrangeColor]
                                                                                : [UIColor secondaryLabelColor];
        content.textToSecondaryTextVerticalPadding = 3;
        content.image = SCITTTileIcon(row[kSCIRowIcon], self.focus[kSCISectionColor] ?: row[kSCIRowColor]);   // one colour per section: the page reads as that section
        content.imageProperties.reservedLayoutSize = CGSizeMake(30, 30);
        content.imageProperties.maximumSize = CGSizeMake(30, 30);
        content.imageToTextPadding = 12;
        cell.contentConfiguration = content;

        if (SCILanguageOverride()) {
            content.attributedText = SCITTAligned(content.text, content.textProperties.font, UIColor.labelColor);
            if (content.secondaryText.length) {
                content.secondaryAttributedText = SCITTAligned(content.secondaryText, content.secondaryTextProperties.font,
                                                               content.secondaryTextProperties.color);
            }
            cell.contentConfiguration = content;
        }

        NSString *kind = row[kSCIRowKind];
        BOOL isChoice = [kind isEqualToString:kSCIKindChoice];
        BOOL isLink = [kind isEqualToString:kSCIKindLink];
        BOOL isAction = [kind isEqualToString:kSCIKindAction];

        if (isAction) {
            // Nothing at the end: a row that acts is told apart by its tint and its note, not by a control that would invite a second kind of tap.
            content.textProperties.color = SCIAccent();
            if (SCILanguageOverride()) content.attributedText = SCITTAligned(content.text, content.textProperties.font, SCIAccent());
            cell.contentConfiguration = content;
            cell.accessories = @[];
        } else if (isChoice) {
            NSString *current = SCITTChoiceCurrentTitle(row[kSCIRowOptions], row[kSCIRowPref]);
            if (current.length) {
                UIFont *noteFont = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
                NSMutableAttributedString *text = [[NSMutableAttributedString alloc] initWithString:current attributes:@{
                    NSFontAttributeName: [UIFont systemFontOfSize:noteFont.pointSize weight:UIFontWeightSemibold],
                    NSForegroundColorAttributeName: SCIAccent(),
                }];
                if ([row[kSCIRowNote] length]) {
                    [text appendAttributedString:[[NSAttributedString alloc] initWithString:[@"\n" stringByAppendingString:row[kSCIRowNote]] attributes:@{
                        NSFontAttributeName: noteFont,
                        NSForegroundColorAttributeName: [UIColor secondaryLabelColor],
                    }]];
                }
                if (SCILanguageOverride()) {
                    NSMutableParagraphStyle *paragraph = [[NSMutableParagraphStyle alloc] init];
                    paragraph.alignment = SCIInterfaceIsArabic() ? NSTextAlignmentRight : NSTextAlignmentLeft;
                    [text addAttribute:NSParagraphStyleAttributeName value:paragraph range:NSMakeRange(0, text.length)];
                }
                content.secondaryAttributedText = text;
                cell.contentConfiguration = content;
            }
            cell.accessories = @[[[UICellAccessoryDisclosureIndicator alloc] init]];
        } else if (isLink) {
            cell.accessories = @[[[UICellAccessoryDisclosureIndicator alloc] init]];
        } else {
            NSString *pref = row[kSCIRowPref];
            UISwitch *toggle = [[UISwitch alloc] init];
            toggle.onTintColor = SCIAccent();
            toggle.on = pref.length ? SCIPrefEnabled(pref) : NO;
            [toggle addAction:[UIAction actionWithHandler:^(UIAction *action) {
                if (!pref.length) return;
                [[NSUserDefaults standardUserDefaults] setBool:toggle.isOn forKey:pref];
                [weakSelf.haptic selectionChanged];
            }] forControlEvents:UIControlEventValueChanged];
            UICellAccessoryCustomView *accessory =
                [[UICellAccessoryCustomView alloc] initWithCustomView:toggle placement:UICellAccessoryPlacementTrailing];
            accessory.maintainsFixedSize = YES;
            cell.accessories = @[accessory];
        }
    }];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    // A live number in a row's note (the cache size) arrives after the page is drawn; the sections are rebuilt and the list redrawn when it does.
    __weak typeof(self) weakCache = self;
    self.cacheObserver = [[NSNotificationCenter defaultCenter] addObserverForName:SCITTCacheDidChange object:nil queue:[NSOperationQueue mainQueue]
                                                  usingBlock:^(NSNotification *note) {
        typeof(self) strong = weakCache;
        if (!strong || !strong.isViewLoaded) return;
        strong.sections = SCITTSections();
        [strong.collection reloadData];
    }];

    self.sections = SCITTSections();
    self.title = self.focus ? self.focus[kSCISectionTitle] : SCILocalized(@"title");
    self.view.backgroundColor = [UIColor systemGroupedBackgroundColor];
    self.haptic = [[UISelectionFeedbackGenerator alloc] init];

    // Inline on both: the large title repeated the name the header already shows, and TikTok's own pages are inline.
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationController.navigationBar.prefersLargeTitles = NO;

    // Only the root closes the sheet; a pushed page has a back chevron already.
    if (!self.focus) {
        self.navigationItem.rightBarButtonItem =
            [[UIBarButtonItem alloc] initWithTitle:SCILocalized(@"done")
                                             style:UIBarButtonItemStyleDone
                                            target:self
                                            action:@selector(dismissSelf)];
        self.navigationItem.rightBarButtonItem.tintColor = SCIAccent();
    }

    self.collection = [[UICollectionView alloc] initWithFrame:self.view.bounds collectionViewLayout:[self buildLayout]];
    self.collection.backgroundColor = [UIColor clearColor];
    self.collection.alwaysBounceVertical = YES;
    self.collection.dataSource = self;
    self.collection.delegate = self;
    self.collection.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.collection];
    [NSLayoutConstraint activateConstraints:@[
        [self.collection.topAnchor constraintEqualToAnchor:self.view.topAnchor],
        [self.collection.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [self.collection.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.collection.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
    ]];

    [self registerHeaderCell];
    [self registerCategoryCells];
    [self registerOptionCells];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];

    [self.navigationController setNavigationBarHidden:NO animated:NO];

    self.sections = SCITTSections();
    [self.collection reloadData];
    SCITTCacheRefreshSize();
}

- (void)dealloc {
    if (self.cacheObserver) [[NSNotificationCenter defaultCenter] removeObserver:self.cacheObserver];
}

/// The whole sheet is rebuilt in the new language: every title is asked for again.
- (void)useLanguage:(NSString *)code {
    SCISetLanguageOverride(code);
    [self.haptic selectionChanged];
    UINavigationController *host = self.navigationController;
    SCITTApplyDirection(host);
    [host setViewControllers:@[[[SCITTStatus alloc] init]] animated:NO];
}

- (void)dismissSelf {
    [self dismissViewControllerAnimated:YES completion:nil];
}

// MARK: Data

- (NSArray<NSDictionary *> *)rowsForSection {
    return self.focus ? self.focus[kSCISectionRows] : nil;
}

- (NSInteger)numberOfSectionsInCollectionView:(UICollectionView *)collectionView {
    return self.focus ? 1 : 2;   // the header, then the list of categories
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    if (self.focus) return (NSInteger)[self rowsForSection].count;
    return section == 0 ? 1 : (NSInteger)self.sections.count;
}

/// How many switches in a section are on, and how many there are.
- (void)countOn:(NSInteger *)on of:(NSInteger *)total in:(NSArray<NSDictionary *> *)rows {
    *on = 0; *total = 0;
    for (NSDictionary *row in rows) {
        NSString *pref = row[kSCIRowPref];
        if (!pref.length) continue;
        if ([row[kSCIRowKind] isEqualToString:kSCIKindChoice]) continue;   // a choice is a value, not an on/off
        (*total)++;
        if (SCIPrefEnabled(pref)) (*on)++;
    }
}

- (UICollectionViewCell *)collectionView:(UICollectionView *)collectionView
                  cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    if (!self.focus && indexPath.section == 0) {
        return [collectionView dequeueConfiguredReusableCellWithRegistration:self.headerRegistration
                                                                forIndexPath:indexPath item:@YES];
    }

    if (!self.focus) {
        NSDictionary *section = (NSUInteger)indexPath.item < self.sections.count ? self.sections[(NSUInteger)indexPath.item] : @{};
        return [collectionView dequeueConfiguredReusableCellWithRegistration:self.categoryRegistration
                                                                forIndexPath:indexPath item:section];
    }

    NSArray<NSDictionary *> *rows = [self rowsForSection];
    NSDictionary *row = (NSUInteger)indexPath.item < rows.count ? rows[(NSUInteger)indexPath.item] : @{};
    return [collectionView dequeueConfiguredReusableCellWithRegistration:self.optionRegistration
                                                            forIndexPath:indexPath item:row];
}

- (BOOL)collectionView:(UICollectionView *)collectionView shouldSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    return self.focus || indexPath.section != 0;   // the header is not a row
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    [collectionView deselectItemAtIndexPath:indexPath animated:YES];

    // At the root, a category opens its own page.
    if (!self.focus) {
        if (indexPath.section != 1) return;
        if (indexPath.item < 0 || indexPath.item >= (NSInteger)self.sections.count) return;

        SCITTStatus *page = [[SCITTStatus alloc] init];
        page.focus = self.sections[(NSUInteger)indexPath.item];
        [self.navigationController pushViewController:page animated:YES];
        return;
    }

    NSArray<NSDictionary *> *rows = [self rowsForSection];
    if (indexPath.item < 0 || indexPath.item >= (NSInteger)rows.count) return;

    NSDictionary *row = rows[(NSUInteger)indexPath.item];
    NSString *kind = row[kSCIRowKind];

    if ([kind isEqualToString:kSCIKindAction]) {
        void (^action)(void) = row[kSCIRowAction];
        if (action) action();
        return;
    }

    if ([kind isEqualToString:kSCIKindChoice]) {
        SCITTChoiceList *list = [[SCITTChoiceList alloc] initWithTitle:row[kSCIRowTitle] pref:row[kSCIRowPref]
                                                               options:row[kSCIRowOptions] footer:row[kSCIRowChoiceFooter]];
        [self.navigationController pushViewController:list animated:YES];
        return;
    }

    if ([kind isEqualToString:kSCIKindLink]) {
        if ([row[kSCIRowDestination] isEqualToString:kSCIDestinationWelcome]) {
            [self dismissViewControllerAnimated:YES completion:^{ [SCITTWelcome show]; }];
        } else if ([row[kSCIRowDestination] isEqualToString:kSCIDestinationReport]) {
            [self.navigationController pushViewController:[[SCITTReport alloc] init] animated:YES];
        }
        return;
    }

    // A switch row: the whole row is the control, as in every native list, not only the small switch at its end.
    UICollectionViewListCell *cell = (UICollectionViewListCell *)[collectionView cellForItemAtIndexPath:indexPath];
    for (UICellAccessory *accessory in cell.accessories) {
        if (![accessory isKindOfClass:[UICellAccessoryCustomView class]]) continue;
        UIView *view = ((UICellAccessoryCustomView *)accessory).customView;
        if ([view isKindOfClass:[UISwitch class]]) {
            UISwitch *toggle = (UISwitch *)view;
            [toggle setOn:!toggle.isOn animated:YES];
            [toggle sendActionsForControlEvents:UIControlEventValueChanged];
        }
    }
}

@end
