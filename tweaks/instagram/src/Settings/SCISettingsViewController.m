#import "SCISettingsViewController.h"
#import "../Compat/SCIAvailability.h"
#import "../SCILog.h"
#import "../Tweak.h"   // SCIVersionString
#import "SCIQuickPresets.h"

static char rowStaticRef[] = "row";

@interface SCISettingsViewController () <UITableViewDataSource, UITableViewDelegate, UISearchResultsUpdating>

@property (nonatomic, strong) UITableView *tableView;
@property (nonatomic, copy) NSArray *sections;
@property (nonatomic) BOOL reduceMargin;

// Search: a flat index of every leaf setting across the whole tree, and the
// filtered sections shown while a query is active.
@property (nonatomic, strong) UISearchController *searchController;
@property (nonatomic, copy) NSArray<SCISetting *> *searchIndex;
@property (nonatomic, copy) NSArray *filteredSections;

@end

/// A view whose backing layer is the gradient, so it follows the view's size.
@interface SCIGradientView : UIView
@end

@implementation SCIGradientView
+ (Class)layerClass { return [CAGradientLayer class]; }
@end

///

@implementation SCISettingsViewController

- (instancetype)initWithTitle:(NSString *)title sections:(NSArray *)sections reduceMargin:(BOOL)reduceMargin {
    self = [super init];
    
    if (self) {
        self.title = title;
        self.reduceMargin = reduceMargin;
        
        // Exclude development cells from release builds
        NSMutableArray *mutableSections = [sections mutableCopy];
        
        [mutableSections enumerateObjectsWithOptions:NSEnumerationReverse usingBlock:^(NSDictionary *section, NSUInteger index, BOOL *stop) {
        
            if ([section[@"header"] hasPrefix:@"_"] && [section[@"footer"] hasPrefix:@"_"]) {
                if (![[SCIUtils IGVersionString] isEqualToString:@"0.0.0"]) {
                    [mutableSections removeObjectAtIndex:index];
                }
            }

            else if ([section[@"header"] isEqualToString:@"Experimental"]) {
                if (![[SCIUtils IGVersionString] hasSuffix:@"-dev"]) {
                    [mutableSections removeObjectAtIndex:index];
                }
            }
            
        }];
        
        self.sections = [mutableSections copy];
    }
    
    
    return self;
}

- (instancetype)init {
    return [self initWithTitle:[SCITweakSettings title] sections:[SCITweakSettings sections] reduceMargin:YES];
}

/// Redrawn on every appearance, so a checklist row counts what is on *now*: its screen opens above
/// this one, a switch is changed there, and coming back has to show it.
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self.tableView reloadData];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;

    // Albrhi accent — tint interactive elements with the brand colour
    UIColor *accent = [SCIUtils SCIColor_Primary];
    self.view.tintColor = accent;
    self.navigationController.navigationBar.tintColor = accent;

    // Right-to-left layout when the active language is Arabic
    UISemanticContentAttribute semantic = [SCILocalize isRTL]
        ? UISemanticContentAttributeForceRightToLeft
        : UISemanticContentAttributeForceLeftToRight;
    self.view.semanticContentAttribute = semantic;
    self.navigationController.view.semanticContentAttribute = semantic;
    self.navigationController.navigationBar.semanticContentAttribute = semantic;

    self.tableView = [[UITableView alloc] initWithFrame:self.view.bounds style:UITableViewStyleInsetGrouped];
    self.tableView.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.tableView.dataSource = self;
    // The root page opens on its card; only sub-pages pull the first section up.
    self.tableView.contentInset = UIEdgeInsetsMake(self.reduceMargin ? 0 : -10, 0, 0, 0);
    self.tableView.delegate = self;
    self.tableView.semanticContentAttribute = semantic;
    self.tableView.tintColor = accent;

    [self.view addSubview:self.tableView];

    // Brand header on the root page — a small identity card above the list.
    if (self.reduceMargin) {
        self.tableView.tableHeaderView = [self brandHeaderView];
    }

    // Search only on the root page — sub-pages are already short lists.
    if (self.reduceMargin) {
        self.searchController = [[UISearchController alloc] initWithSearchResultsController:nil];
        self.searchController.searchResultsUpdater = self;
        self.searchController.obscuresBackgroundDuringPresentation = NO;
        self.searchController.searchBar.placeholder = SCILocalized(@"p_search_placeholder");
        self.searchController.searchBar.tintColor = accent;
        self.searchController.searchBar.semanticContentAttribute = semantic;
        self.navigationItem.searchController = self.searchController;
        self.navigationItem.hidesSearchBarWhenScrolling = NO;
        self.definesPresentationContext = YES;
    }
}

// MARK: - Brand header

/// The card at the top of the root page: who this is, which versions are running, and the
/// language, which used to be a "•••" row near the bottom that nobody found.
- (UIView *)brandHeaderView {
    UIColor *accent = [SCIUtils SCIColor_Primary];
    CGFloat width = CGRectGetWidth(self.view.bounds);
    CGFloat topInset = 14.0;
    CGFloat cardHeight = 142.0;
    CGFloat height = topInset + 8.0 + cardHeight + [SCIQuickPresets shortcutsHeight];

    UIView *header = [[UIView alloc] initWithFrame:CGRectMake(0, 0, width, height)];
    header.autoresizingMask = UIViewAutoresizingFlexibleWidth;

    SCIGradientView *card = [[SCIGradientView alloc] init];
    card.translatesAutoresizingMaskIntoConstraints = NO;
    CAGradientLayer *gradient = (CAGradientLayer *)card.layer;
    gradient.colors = @[(id)accent.CGColor, (id)[UIColor colorWithRed:0.38 green:0.20 blue:0.72 alpha:1.0].CGColor];
    gradient.startPoint = CGPointMake(0, 0);
    gradient.endPoint = CGPointMake(1, 1);
    card.layer.cornerRadius = 24.0;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    [header addSubview:card];

    UILabel *name = [[UILabel alloc] init];
    name.text = SCILocalized(@"brand_name");
    name.font = [UIFont systemFontOfSize:28.0 weight:UIFontWeightHeavy];
    name.textColor = [UIColor whiteColor];

    UILabel *version = [[UILabel alloc] init];
    // Latin runs kept whole on an Arabic line.
    version.text = [NSString stringWithFormat:@"\u2068%@\u2069  ·  \u2068Instagram %@\u2069", SCIVersionString, [SCIUtils IGVersionString]];
    version.font = [UIFont systemFontOfSize:12.0 weight:UIFontWeightMedium];
    version.textColor = [UIColor colorWithWhite:1.0 alpha:0.78];

    UIImageView *glyph = [[UIImageView alloc] initWithImage:
        [UIImage systemImageNamed:@"sparkles"
                withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:30.0 weight:UIImageSymbolWeightBold]]];
    glyph.tintColor = [UIColor colorWithWhite:1.0 alpha:0.9];
    [glyph setContentHuggingPriority:UILayoutPriorityRequired forAxis:UILayoutConstraintAxisHorizontal];

    UIStackView *names = [[UIStackView alloc] initWithArrangedSubviews:@[name, version]];
    names.axis = UILayoutConstraintAxisVertical;
    names.spacing = 1.0;
    UIStackView *top = [[UIStackView alloc] initWithArrangedSubviews:@[names, glyph]];
    top.alignment = UIStackViewAlignmentCenter;

    UISegmentedControl *language = [[UISegmentedControl alloc] initWithItems:@[SCILocalized(@"lang_auto"), @"العربية", @"English"]];
    NSString *chosen = [SCILocalize languageOverride];
    language.selectedSegmentIndex = [chosen isEqualToString:@"ar"] ? 1 : ([chosen isEqualToString:@"en"] ? 2 : 0);
    language.selectedSegmentTintColor = [UIColor whiteColor];
    language.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.22];
    [language setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor whiteColor],
                                       NSFontAttributeName: [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold]}
                            forState:UIControlStateNormal];
    [language setTitleTextAttributes:@{NSForegroundColorAttributeName: [UIColor blackColor]} forState:UIControlStateSelected];
    [language addTarget:self action:@selector(languageChanged:) forControlEvents:UIControlEventValueChanged];
    language.accessibilityLabel = SCILocalized(@"language_title");

    UIStackView *column = [[UIStackView alloc] initWithArrangedSubviews:@[top, language]];
    column.axis = UILayoutConstraintAxisVertical;
    column.spacing = 16.0;
    column.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:column];

    UISemanticContentAttribute direction = [SCILocalize isRTL] ? UISemanticContentAttributeForceRightToLeft
                                                               : UISemanticContentAttributeForceLeftToRight;
    for (UIView *view in @[card, column, top, names, language]) view.semanticContentAttribute = direction;
    name.textAlignment = version.textAlignment = [SCILocalize isRTL] ? NSTextAlignmentRight : NSTextAlignmentLeft;

    UIView *shortcuts = [SCIQuickPresets shortcutsViewWithWidth:width];
    shortcuts.frame = CGRectMake(0, topInset + 8.0 + cardHeight, width, [SCIQuickPresets shortcutsHeight]);
    shortcuts.autoresizingMask = UIViewAutoresizingFlexibleWidth;
    [header addSubview:shortcuts];

    [NSLayoutConstraint activateConstraints:@[
        [card.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:16.0],
        [card.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-16.0],
        [card.topAnchor constraintEqualToAnchor:header.topAnchor constant:topInset + 8.0],
        [card.heightAnchor constraintEqualToConstant:cardHeight],
        [column.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:18.0],
        [column.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-18.0],
        [column.centerYAnchor constraintEqualToAnchor:card.centerYAnchor],
        [language.heightAnchor constraintEqualToConstant:34.0]
    ]];

    return header;
}

/// The whole screen is rebuilt in the new language at once: every title is asked for again.
- (void)languageChanged:(UISegmentedControl *)control {
    [SCILocalize setLanguageOverride:@[@"system", @"ar", @"en"][control.selectedSegmentIndex]];
    [[[UISelectionFeedbackGenerator alloc] init] selectionChanged];
    [self.navigationController setViewControllers:@[[SCISettingsViewController new]] animated:NO];
}

// MARK: - Icon tiles

/// A white symbol on a rounded square of its colour, as the system's own Settings draws one.
static UIImage *SCITile(NSString *symbolName, UIColor *color) {
    CGSize size = CGSizeMake(30, 30);
    UIImage *symbol = [[UIImage systemImageNamed:symbolName
                               withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold]]
                       imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];
    return [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [color setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height) cornerRadius:7.5] fill];
        CGSize glyph = symbol.size;
        CGFloat scale = MIN(1.0, 21.0 / MAX(glyph.width, glyph.height));
        glyph = CGSizeMake(glyph.width * scale, glyph.height * scale);
        [symbol drawInRect:CGRectMake((size.width - glyph.width) / 2, (size.height - glyph.height) / 2, glyph.width, glyph.height)];
    }];
}

// MARK: - Search

// Which sections the table shows right now: the filtered results while searching,
// otherwise the full tree.
- (NSArray *)activeSections {
    if (self.searchController.isActive && self.searchController.searchBar.text.length) {
        return self.filteredSections ?: @[];
    }
    return self.sections;
}

// Every searchable leaf across the whole tree, flattened once. Navigation rows are
// kept (so a page name is findable) and also recursed into.
- (NSArray<SCISetting *> *)flattenSections:(NSArray *)sections {
    NSMutableArray<SCISetting *> *out = [NSMutableArray array];
    for (NSDictionary *section in sections) {
        for (SCISetting *row in section[@"rows"]) {
            if (row.type == SCITableCellNavigation && row.navSections.count > 0) {
                [out addObject:row];
                [out addObjectsFromArray:[self flattenSections:row.navSections]];
            } else {
                [out addObject:row];
            }
        }
    }
    return out;
}

/// The words a setting is worth finding by, beyond the ones printed on it.
///
/// Searching only the visible text means the word you reach for has to be the word
/// the row happens to use. Someone typing "حفظ" wants the download rows; someone
/// typing "ads" in an Arabic interface finds nothing at all, and vice versa. Neither
/// is a spelling mistake — they are simply different names for the same thing.
///
/// Each entry is one idea: everything on the line finds everything else on it, in
/// both languages. Matching is on the row's own text, so nothing has to be tagged.
+ (NSArray<NSArray<NSString *> *> *)synonymGroups {
    static NSArray<NSArray<NSString *> *> *groups = nil;
    static dispatch_once_t onceToken;

    dispatch_once(&onceToken, ^{
        groups = @[
            @[@"download", @"save", @"تحميل", @"تنزيل", @"حفظ"],
            @[@"video", @"reel", @"reels", @"فيديو", @"ريل", @"ريلز", @"مقطع"],
            @[@"photo", @"image", @"picture", @"صورة", @"صور"],
            @[@"story", @"stories", @"قصة", @"قصص", @"ستوري"],
            @[@"message", @"messages", @"dm", @"direct", @"chat", @"رسالة", @"رسائل", @"خاص", @"محادثة"],
            @[@"seen", @"receipt", @"read", @"مشاهدة", @"قراءة", @"مقروء", @"إيصال"],
            @[@"hide", @"remove", @"block", @"إخفاء", @"اخفاء", @"حذف", @"منع"],
            @[@"ad", @"ads", @"sponsored", @"إعلان", @"إعلانات", @"اعلانات", @"ممول"],
            @[@"quality", @"resolution", @"1080", @"2k", @"جودة", @"دقة", @"وضوح"],
            @[@"date", @"time", @"clock", @"تاريخ", @"وقت", @"توقيت", @"ساعة"],
            @[@"theme", @"colour", @"color", @"dark", @"oled", @"سمة", @"لون", @"مظهر", @"داكن", @"أسود"],
            @[@"icon", @"أيقونة", @"ايقونة", @"شعار"],
            @[@"confirm", @"ask", @"alert", @"تأكيد", @"تاكيد", @"سؤال", @"تنبيه"],
            @[@"privacy", @"private", @"hidden", @"خصوصية", @"خفي", @"سري"],
            @[@"typing", @"كتابة", @"يكتب"],
            @[@"audio", @"sound", @"music", @"voice", @"صوت", @"صوتي", @"موسيقى", @"أغنية"],
            @[@"backup", @"restore", @"export", @"import", @"نسخة", @"نسخ", @"استعادة", @"تصدير", @"استيراد"],
            @[@"language", @"arabic", @"english", @"لغة", @"عربي", @"إنجليزي"],
            @[@"profile", @"account", @"user", @"حساب", @"ملف", @"بروفايل"],
            @[@"feed", @"home", @"timeline", @"صفحة", @"رئيسية", @"تغذية"],
            @[@"comment", @"comments", @"تعليق", @"تعليقات"],
            @[@"like", @"إعجاب", @"اعجاب", @"لايك"],
            @[@"follow", @"follower", @"following", @"متابعة", @"متابع", @"يتابع"]
        ];
    });

    return groups;
}

/// Every word worth trying for this query — the query itself, plus anything that
/// means the same. A query matching no group searches for exactly what was typed.
+ (NSArray<NSString *> *)termsForQuery:(NSString *)query {
    NSMutableArray<NSString *> *terms = [NSMutableArray arrayWithObject:query];

    for (NSArray<NSString *> *group in [self synonymGroups]) {
        BOOL inGroup = NO;
        for (NSString *word in group) {
            // Prefix rather than equality, so "تحمي" on the way to "تحميل" already
            // works and a search narrows as it is typed instead of only at the end.
            if ([word rangeOfString:query options:NSCaseInsensitiveSearch].location == 0
                || [query rangeOfString:word options:NSCaseInsensitiveSearch].location == 0) {
                inGroup = YES;
                break;
            }
        }

        if (inGroup) [terms addObjectsFromArray:group];
    }

    return terms;
}

- (void)updateSearchResultsForSearchController:(UISearchController *)searchController {
    NSString *query = [searchController.searchBar.text stringByTrimmingCharactersInSet:
                       [NSCharacterSet whitespaceCharacterSet]];

    if (!query.length) {
        self.filteredSections = nil;
        [self.tableView reloadData];
        return;
    }

    if (!self.searchIndex) self.searchIndex = [self flattenSections:self.sections];

    NSArray<NSString *> *terms = [SCISettingsViewController termsForQuery:query];

    NSMutableArray<SCISetting *> *matches = [NSMutableArray array];
    for (SCISetting *row in self.searchIndex) {
        BOOL hit = NO;

        for (NSString *term in terms) {
            if (row.title.length && [row.title rangeOfString:term options:NSCaseInsensitiveSearch].location != NSNotFound) {
                hit = YES;
                break;
            }
            if (row.subtitle.length && [row.subtitle rangeOfString:term options:NSCaseInsensitiveSearch].location != NSNotFound) {
                hit = YES;
                break;
            }
        }

        if (hit) [matches addObject:row];
    }

    self.filteredSections = matches.count ? @[@{@"header": @"", @"rows": matches}] : @[];
    [self.tableView reloadData];
}

// The "hold ☰ to reopen settings" alert that used to fire here is now a row on the
// welcome screen, which is a better place to say it and doesn't ambush the user on
// the way out.

// MARK: - UITableViewDataSource

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    SCISetting *row = [self activeSections][indexPath.section][@"rows"][indexPath.row];
    if (!row) return nil;
    
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault reuseIdentifier:nil];
    UIListContentConfiguration *cellContentConfig = cell.defaultContentConfiguration;
    
    cellContentConfig.text = row.title;
    
    // Subtitle -- from the block when the row has one (a checklist's count), otherwise the string.
    NSString *subtitle = row.subtitleBlock ? row.subtitleBlock() : row.subtitle;
    if (subtitle.length) {
        cellContentConfig.secondaryText = subtitle;
        cellContentConfig.textToSecondaryTextVerticalPadding = 4.5;
    }
    
    cellContentConfig.textProperties.font = [UIFont systemFontOfSize:16 weight:UIFontWeightMedium];
    cellContentConfig.secondaryTextProperties.color = [UIColor secondaryLabelColor];
    cellContentConfig.secondaryTextProperties.font = [UIFont systemFontOfSize:12.5];
    cellContentConfig.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(11, 16, 11, 16);

    // Icon: a coloured tile; a row given no colour of its own is grey.
    if (row.icon != nil) {
        UIColor *color = [row.icon.color isEqual:[UIColor labelColor]] ? [UIColor systemGrayColor] : row.icon.color;
        cellContentConfig.image = SCITile(row.icon.name, color);
        cellContentConfig.imageToTextPadding = 13;
    }
    
    // Image url
    if (row.imageUrl != nil) {
        [self loadImageFromURL:row.imageUrl atIndexPath:indexPath forTableView:tableView];
        
        cellContentConfig.imageToTextPadding = 14;
    }
    
    switch (row.type) {
        case SCITableCellStatic: {
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
        }
            
        case SCITableCellLink: {
            cell.selectionStyle = UITableViewCellSelectionStyleDefault;
            
            UIImageView *imageView = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.forward"]];
            imageView.tintColor = [UIColor systemGray3Color];
            cell.accessoryView = imageView;
            
            break;
        }
            
        case SCITableCellSwitch: {
            UISwitch *toggle = [UISwitch new];
            toggle.on = [[NSUserDefaults standardUserDefaults] boolForKey:row.defaultsKey];
            toggle.onTintColor = [SCIUtils SCIColor_Primary];
            
            objc_setAssociatedObject(toggle, rowStaticRef, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            
            [toggle addTarget:self action:@selector(switchChanged:) forControlEvents:UIControlEventValueChanged];

            // Nothing on this build of Instagram answers it: shown, so it is not looked for, and dimmed.
            if (SCIIsUnavailable(row.defaultsKey)) {
                toggle.on = NO;
                toggle.enabled = NO;
                cellContentConfig.secondaryText = SCILocalized(@"row_unavailable");
                cellContentConfig.secondaryTextProperties.color = [UIColor systemOrangeColor];
                cellContentConfig.textProperties.color = [UIColor secondaryLabelColor];
            }
            
            cell.accessoryView = toggle;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
        }
            
        case SCITableCellStepper: {
            UIStepper *stepper = [UIStepper new];
            stepper.minimumValue = row.min;
            stepper.maximumValue = row.max;
            stepper.stepValue = row.step;
            stepper.value = [[NSUserDefaults standardUserDefaults] doubleForKey:row.defaultsKey];
            
            objc_setAssociatedObject(stepper, rowStaticRef, row, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            
            [stepper addTarget:self
                        action:@selector(stepperChanged:)
              forControlEvents:UIControlEventValueChanged];
            
            // Template subtitle
            if (row.subtitle.length) {
                cellContentConfig.secondaryText = [self formatString:row.subtitle withValue:stepper.value label:row.label singularLabel:row.singularLabel];
            }
            
            cell.accessoryView = stepper;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
        }
            
        case SCITableCellButton: {
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
            
        case SCITableCellMenu: {
            // The chosen value on the button, not a "•••" that has to be opened to be read.
            UIButton *menuButton = [UIButton buttonWithType:UIButtonTypeSystem];
            UIButtonConfiguration *config = [UIButtonConfiguration plainButtonConfiguration];
            config.image = [UIImage systemImageNamed:@"chevron.up.chevron.down"
                                   withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:11 weight:UIImageSymbolWeightSemibold]];
            config.imagePlacement = NSDirectionalRectEdgeTrailing;
            config.imagePadding = 5;
            config.contentInsets = NSDirectionalEdgeInsetsMake(6, 6, 6, 0);
            menuButton.configuration = config;
            // Building the menu is what writes the ticked title onto the button.
            menuButton.menu = [row menuForButton:menuButton];
            menuButton.showsMenuAsPrimaryAction = YES;
            menuButton.semanticContentAttribute = tableView.semanticContentAttribute;
            [menuButton sizeToFit];

            cell.accessoryView = menuButton;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
        }
            
        case SCITableCellNavigation: {
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        }
    }
    
    cell.contentConfiguration = cellContentConfig;

    return cell;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return [[self activeSections][section][@"rows"] count];
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return [self activeSections][section][@"header"];
}

- (NSString *)tableView:(UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return [self activeSections][section][@"footer"];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return [self activeSections].count;
}

// MARK: - UITableViewDelegate

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    SCISetting *row = [self activeSections][indexPath.section][@"rows"][indexPath.row];
    if (!row) return;

    // Navigating away from a search result: dismiss the search so the pushed page
    // and the back stack behave normally.
    if (row.type == SCITableCellNavigation && self.searchController.isActive) {
        self.searchController.active = NO;
    }

    if (row.type == SCITableCellLink) {
        [[UIApplication sharedApplication] openURL:row.url options:@{} completionHandler:nil];
    }
    else if (row.type == SCITableCellButton) {
        if (row.action != nil) {
            row.action();
        }
    }
    else if (row.type == SCITableCellNavigation) {
        if (row.navSections.count > 0) {
            UIViewController *vc = [[SCISettingsViewController alloc] initWithTitle:row.title sections:row.navSections reduceMargin:NO];
            vc.title = row.title;
            [self.navigationController pushViewController:vc animated:YES];
        }
        else if (row.navViewController) {
            [self.navigationController pushViewController:row.navViewController animated:YES];
        }
    }

    [tableView deselectRowAtIndexPath:indexPath animated:YES];
}

// MARK: - Actions

- (void)switchChanged:(UISwitch *)sender {
    SCISetting *row = objc_getAssociatedObject(sender, rowStaticRef);
    [[NSUserDefaults standardUserDefaults] setBool:sender.isOn forKey:row.defaultsKey];
    
    SCILogV(@"Switch changed: %@", sender.isOn ? @"ON" : @"OFF");
    
    if (row.requiresRestart) {
        [SCIUtils showRestartConfirmation];
    }
}

- (void)stepperChanged:(UIStepper *)sender {
    SCISetting *row = objc_getAssociatedObject(sender, rowStaticRef);
    [[NSUserDefaults standardUserDefaults] setDouble:sender.value forKey:row.defaultsKey];
    
    SCILogV(@"Stepper changed: %f", sender.value);
    
    [self reloadCellForView:sender];
}

- (void)menuChanged:(UICommand *)command {
    NSDictionary *properties = command.propertyList;
    
    [[NSUserDefaults standardUserDefaults] setValue:properties[@"value"] forKey:properties[@"defaultsKey"]];
    
    SCILogV(@"Menu changed: %@", command.propertyList[@"value"]);
    
    [self reloadCellForView:command.sender animated:YES];
    
    if (properties[@"requiresRestart"]) {
        [SCIUtils showRestartConfirmation];
    }
}

// MARK: - Helper

- (NSString *)formatString:(NSString *)template withValue:(double)value label:(NSString *)label singularLabel:(NSString *)singularLabel {
    // Singular or plural labels
    NSString *applicableLabel = fabs(value - 1.0) < 0.00001 ? singularLabel : label;
    
    // Force value to 0 to prevent it being -0
    if (fabs(value) < 0.00001) {
        value = 0.0;
    }

    // Get correct decimal value based on step value
    NSNumberFormatter *formatter = [[NSNumberFormatter alloc] init];
    formatter.numberStyle = NSNumberFormatterDecimalStyle;
    formatter.minimumFractionDigits = 0;
    formatter.maximumFractionDigits = [SCIUtils decimalPlacesInDouble:value];

    NSString *stringValue = [formatter stringFromNumber:@(value)];

    return [NSString stringWithFormat:template, stringValue, applicableLabel];
}

- (void)reloadCellForView:(UIView *)view animated:(BOOL)animated {
    UITableViewCell *cell = (UITableViewCell *)view.superview;
    while (cell && ![cell isKindOfClass:[UITableViewCell class]]) {
        cell = (UITableViewCell *)cell.superview;
    }
    if (!cell) return;

    NSIndexPath *indexPath = [self.tableView indexPathForCell:cell];
    if (!indexPath) return;
    
    [self.tableView reloadRowsAtIndexPaths:@[indexPath]
                          withRowAnimation:animated ? UITableViewRowAnimationAutomatic : UITableViewRowAnimationNone];
}
- (void)reloadCellForView:(UIView *)view {
    [self reloadCellForView:view animated:NO];
}

- (void)loadImageFromURL:(NSURL *)url atIndexPath:(NSIndexPath *)indexPath forTableView:(UITableView *)tableView
{
    if (!url) return;

    NSURLSessionDataTask *task = [[NSURLSession sharedSession] dataTaskWithURL:url
                                                             completionHandler:^(NSData *data, NSURLResponse *response, NSError *error)
    {
        if (!data || error) return;

        UIImage *image = [UIImage imageWithData:data];
        if (!image) return;

        dispatch_async(dispatch_get_main_queue(), ^{
            UITableViewCell *cell = [tableView cellForRowAtIndexPath:indexPath];
            if (!cell) return;

            UIListContentConfiguration *config = (UIListContentConfiguration *)cell.contentConfiguration;
            config.image = image;
            config.imageProperties.maximumSize = CGSizeMake(45, 45);
            cell.contentConfiguration = config;
        });
    }];

    [task resume];
}

@end
