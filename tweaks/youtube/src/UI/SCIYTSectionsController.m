#import "SCIYTSectionsController.h"
#import "../Tweak.h"
#import "../SCILog.h"
#import "../Prefs.h"
#import "../Localization/SCILocalize.h"
#import <objc/runtime.h>

/// A white symbol on a rounded square of its colour, as the system's own Settings draws one.
static UIImage *SCITile(NSString *symbolName, UIColor *color) {
    UIImage *found = [UIImage systemImageNamed:symbolName
                             withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:15
                                                                                               weight:UIImageSymbolWeightSemibold]];
    if (!found) return nil;

    UIImage *symbol = [found imageWithTintColor:UIColor.whiteColor renderingMode:UIImageRenderingModeAlwaysOriginal];
    CGSize size = CGSizeMake(30, 30);

    return [[[UIGraphicsImageRenderer alloc] initWithSize:size] imageWithActions:^(__unused UIGraphicsImageRendererContext *context) {
        [color setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, size.width, size.height) cornerRadius:7.5] fill];

        CGSize glyph = symbol.size;
        CGFloat scale = MIN(1.0, 21.0 / MAX(glyph.width, glyph.height));
        glyph = CGSizeMake(glyph.width * scale, glyph.height * scale);
        [symbol drawInRect:CGRectMake((size.width - glyph.width) / 2, (size.height - glyph.height) / 2,
                                      glyph.width, glyph.height)];
    }];
}

/// The same words, aligned for the language chosen here. "Natural" alignment follows the app's
/// direction, so English on an Arabic phone wrapped against the right edge.
static NSAttributedString *SCIAligned(NSString *text, UIFont *font, UIColor *color) {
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

@implementation SCIYTSectionsController

- (instancetype)init {
    // Inset-grouped: the same shape as the settings panel on this repository's Instagram
    // side, so the two tweaks read as one project.
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];

    // The system's own grouped colours, so light and dark are both readable. A fixed dark
    // background with the header and footer text left to the system was unreadable under a
    // light appearance.
    self.tableView.backgroundColor = UIColor.systemGroupedBackgroundColor;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    [self buildSections];
}

/// Rebuilt on every appearance, not only on first load.
///
/// A sub-screen that opened a picker and came back showed the value it had when it was
/// pushed. Its rows are made when the sections are made, so returning to a screen has to
/// remake them -- and the same is true of the first screen after a page changed something.
- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reloadSettings];
}

- (void)buildSections {
    self.sections = @[];
}

- (void)reloadSettings {
    [self buildSections];
    [self.tableView reloadData];
}

- (UIColor *)pageColor {
    return nil;
}

// MARK: - Table

- (NSInteger)numberOfSectionsInTableView:(__unused UITableView *)tableView {
    return self.sections.count;
}

- (NSInteger)tableView:(__unused UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return self.sections[section].rows.count;
}

- (NSString *)tableView:(__unused UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    return self.sections[section].title;
}

/// Carried on the section rather than worked out here. Matching on a row count was the first
/// version of this and it is the kind of thing that breaks the day another category is added
/// -- silently, by attaching the licence notice to the wrong list.
- (NSString *)tableView:(__unused UITableView *)tableView titleForFooterInSection:(NSInteger)section {
    return self.sections[section].footer;
}

- (void)tableView:(__unused UITableView *)tableView willDisplayHeaderView:(UIView *)view forSection:(__unused NSInteger)section {
    [self alignHeaderFooter:view];
}

- (void)tableView:(__unused UITableView *)tableView willDisplayFooterView:(UIView *)view forSection:(__unused NSInteger)section {
    [self alignHeaderFooter:view];
}

/// The system's headers follow the app's direction too.
- (void)alignHeaderFooter:(UIView *)view {
    if (!SCILanguageOverride() || ![view isKindOfClass:[UITableViewHeaderFooterView class]]) return;

    UITableViewHeaderFooterView *header = (UITableViewHeaderFooterView *)view;
    if (![header.contentConfiguration isKindOfClass:[UIListContentConfiguration class]]) {
        header.textLabel.textAlignment = SCIInterfaceIsArabic() ? NSTextAlignmentRight : NSTextAlignmentLeft;
        return;
    }

    UIListContentConfiguration *content = [(UIListContentConfiguration *)header.contentConfiguration copy];
    if (!content.text.length) return;
    content.attributedText = SCIAligned(content.text, content.textProperties.font, content.textProperties.color);
    header.contentConfiguration = content;
}

- (UITableViewCell *)tableView:(__unused UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    SCIRow *row = self.sections[indexPath.section].rows[indexPath.row];

    // Built fresh rather than dequeued. These are a handful of rows on a screen opened
    // occasionally, and reuse is where a switch ends up wired to the wrong preference.
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleDefault
                                                   reuseIdentifier:nil];

    UIListContentConfiguration *content = [UIListContentConfiguration subtitleCellConfiguration];
    content.text = row.title;
    content.textProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleBody];
    content.textProperties.numberOfLines = 0;
    content.textToSecondaryTextVerticalPadding = 3;
    content.directionalLayoutMargins = NSDirectionalEdgeInsetsMake(11, 16, 11, 8);

    if (row.value.length) {
        content.secondaryText = row.value;
        content.secondaryTextProperties.color = SCIAccent();
        content.secondaryTextProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleSubheadline];
    } else {
        content.secondaryText = row.detail;
        content.secondaryTextProperties.color = UIColor.secondaryLabelColor;
        content.secondaryTextProperties.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    }
    content.secondaryTextProperties.numberOfLines = 0;

    if (SCILanguageOverride()) {
        content.attributedText = SCIAligned(row.title, content.textProperties.font, UIColor.labelColor);
        if (content.secondaryText.length) {
            content.secondaryAttributedText = SCIAligned(content.secondaryText,
                                                         content.secondaryTextProperties.font,
                                                         content.secondaryTextProperties.color);
        }
    }

    if (row.symbol) {
        content.image = SCITile(row.symbol, row.color ?: self.pageColor ?: SCIAccent());
        content.imageToTextPadding = 13;
    }
    cell.contentConfiguration = content;

    switch (row.kind) {
        case SCIRowKindSwitch: {
            UISwitch *toggle = [[UISwitch alloc] init];
            toggle.onTintColor = SCIAccent();
            toggle.on = SCIPrefEnabled(row.prefKey);

            // The key travels with the control, so the handler cannot read one preference and
            // write another.
            objc_setAssociatedObject(toggle, @selector(prefKey), row.prefKey,
                                     OBJC_ASSOCIATION_RETAIN);
            [toggle addTarget:self
                       action:@selector(toggled:)
             forControlEvents:UIControlEventValueChanged];

            cell.accessoryView = toggle;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
        }
        case SCIRowKindDisclosure:
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        case SCIRowKindCheck:
            cell.accessoryType = row.checked ? UITableViewCellAccessoryCheckmark : UITableViewCellAccessoryNone;
            cell.tintColor = SCIAccent();
            break;
        case SCIRowKindInfo:
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            break;
    }

    return cell;
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];

    SCIRow *row = self.sections[indexPath.section].rows[indexPath.row];
    if (row.action) row.action();
}

// MARK: - Actions

- (void)toggled:(UISwitch *)toggle {
    NSString *key = objc_getAssociatedObject(toggle, @selector(prefKey));
    if (!key.length) return;

    [[NSUserDefaults standardUserDefaults] setBool:toggle.isOn forKey:key];
    SCILogV(@"settings: %@ = %@", key, toggle.isOn ? @"on" : @"off");
}

@end
