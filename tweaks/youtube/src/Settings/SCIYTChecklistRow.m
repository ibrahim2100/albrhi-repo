#import "SCIYTChecklistRow.h"
#import "../Prefs.h"
#import "../Localization/SCILocalize.h"
#import "../UI/SCIYTSubpageController.h"

/// Pushes a screen holding the sections a block makes, in the colour of the page it came from.
///
/// A block and not an array, because a list of choices has to redraw its own mark.
static void SCIPushList(SCIYTSettingsHostController *host, NSString *title, SCIYTSectionsBuilder builder) {
    if (!host.navigationController) return;

    SCIYTPage *page = [[SCIYTPage alloc] init];
    page.title = title;
    page.builder = builder;
    if ([host isKindOfClass:[SCIYTSubpageController class]]) page.color = ((SCIYTSubpageController *)host).pageColor;

    [host.navigationController pushViewController:[[SCIYTSubpageController alloc] initWithPage:page]
                                         animated:YES];
}

@implementation SCIRow (Checklist)

+ (instancetype)checklistRow:(NSString *)title
                      symbol:(NSString *)symbol
                       items:(NSArray<SCIRow *> *)items
                      footer:(NSString *)footer
                        host:(SCIYTSettingsHostController *)host {
    NSUInteger on = 0;
    for (SCIRow *item in items) {
        if (item.prefKey && SCIPrefEnabled(item.prefKey)) on++;
    }

    // Weak: the row is held by the host's sections and its block would otherwise hold the
    // host back, the same loop SCIYTSettingsController's page rows already avoid.
    __weak SCIYTSettingsHostController *weakHost = host;

    SCIRow *row = [SCIRow disclosureRow:title
                                 detail:nil
                                 symbol:symbol
                                 action:^{
        SCISection *section = [[SCISection alloc] init];
        section.rows = items;
        section.footer = footer;
        SCIPushList(weakHost, title, ^NSArray<SCISection *> *(__unused SCIYTSettingsHostController *h) {
            return @[section];
        });
    }];
    row.value = [NSString stringWithFormat:SCILocalized(@"checklist_count"),
                 (unsigned long)on, (unsigned long)items.count];
    return row;
}

+ (instancetype)choiceRow:(NSString *)title
                   symbol:(NSString *)symbol
                  options:(NSArray<NSString *> *)options
                 selected:(NSUInteger)selected
                   footer:(NSString *)footer
                     host:(SCIYTSettingsHostController *)host
                   choose:(void (^)(NSUInteger))choose {
    __weak SCIYTSettingsHostController *weakHost = host;

    SCIRow *row = [SCIRow disclosureRow:title
                                 detail:nil
                                 symbol:symbol
                                 action:^{
        SCIPushList(weakHost, title, ^NSArray<SCISection *> *(SCIYTSettingsHostController *list) {
            __weak SCIYTSettingsHostController *weakList = list;
            NSMutableArray<SCIRow *> *rows = [NSMutableArray array];
            for (NSUInteger i = 0; i < options.count; i++) {
                [rows addObject:[SCIRow checkRow:options[i] checked:(i == selected) action:^{
                    choose(i);
                    [weakList.navigationController popViewControllerAnimated:YES];
                }]];
            }
            SCISection *section = [[SCISection alloc] init];
            section.rows = rows;
            section.footer = footer;
            return @[section];
        });
    }];
    if (selected < options.count) row.value = options[selected];
    return row;
}

@end
