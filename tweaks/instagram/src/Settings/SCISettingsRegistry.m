#import "SCISettingsRegistry.h"
#import "SCISymbol.h"
#import "../Utils.h"

/// Where the feature list sits among the root sections.
static const NSInteger SCISettingsFeatureListOrder = 300;

@implementation SCISettingsRegistry

// Each entry: @{ @"order": NSNumber, @"builder": block, ... }
static NSMutableArray<NSDictionary *> *_rootSections = nil;
static NSMutableArray<NSDictionary *> *_featurePages = nil;

+ (void)initialize {
    if (self != [SCISettingsRegistry class]) return;

    _rootSections = [NSMutableArray array];
    _featurePages = [NSMutableArray array];
}

// MARK: - Registration

+ (void)registerFeaturePageWithTitle:(NSString *(^)(void))titleBuilder
                             summary:(NSString *(^)(void))summaryBuilder
                                icon:(NSString *)symbolName
                               color:(UIColor *)color
                               order:(NSInteger)order
                            sections:(SCISectionsBuilder)sectionsBuilder {
    if (!titleBuilder || !summaryBuilder || !sectionsBuilder) return;

    [_featurePages addObject:@{
        @"order": @(order),
        @"title": [titleBuilder copy],
        @"summary": [summaryBuilder copy],
        @"color": color ?: [UIColor systemGrayColor],
        @"icon": symbolName ?: @"square.grid.2x2",
        @"sections": [sectionsBuilder copy]
    }];
}

+ (void)registerRootSectionWithOrder:(NSInteger)order
                             builder:(NSArray *(^)(void))sectionBuilder {
    if (!sectionBuilder) return;

    [_rootSections addObject:@{
        @"order": @(order),
        @"builder": [sectionBuilder copy]
    }];
}

// MARK: - Composition

+ (NSArray<NSDictionary *> *)sortedByOrder:(NSArray<NSDictionary *> *)entries {
    return [entries sortedArrayUsingComparator:^NSComparisonResult(NSDictionary *a, NSDictionary *b) {
        return [a[@"order"] compare:b[@"order"]];
    }];
}

+ (NSArray<SCISetting *> *)featurePageRows {
    NSMutableArray<SCISetting *> *rows = [NSMutableArray array];

    for (NSDictionary *page in [self sortedByOrder:_featurePages]) {
        NSString *(^titleBuilder)(void) = page[@"title"];
        SCISectionsBuilder sectionsBuilder = page[@"sections"];

        NSArray *sections = sectionsBuilder();
        // A feature that resolves to nothing (unsupported IG build, disabled flag)
        // simply doesn't appear — no placeholder row, no crash.
        if (!sections.count) continue;

        NSString *(^summaryBuilder)(void) = page[@"summary"];
        SCISetting *row = [SCISetting navigationCellWithTitle:titleBuilder()
                                                     subtitle:summaryBuilder()
                                                         icon:[SCISymbol symbolWithName:page[@"icon"] color:page[@"color"]]
                                                  navSections:sections];
        // The line under the name: what is inside, and how much of it is switched on.
        NSString *summary = summaryBuilder();
        row.subtitleBlock = ^NSString *{
            NSInteger on = [SCISettingsRegistry switchesOnIn:sections];
            return on ? [NSString stringWithFormat:SCILocalized(@"page_on_count"), summary, (long)on] : summary;
        };
        [rows addObject:row];
    }

    return rows;
}

/// Switches that are on anywhere under these sections, sub-screens included.
+ (NSInteger)switchesOnIn:(NSArray *)sections {
    NSInteger on = 0;
    for (NSDictionary *section in sections) {
        for (SCISetting *row in section[@"rows"]) {
            if (row.type == SCITableCellSwitch && row.defaultsKey.length) {
                on += [[NSUserDefaults standardUserDefaults] boolForKey:row.defaultsKey] ? 1 : 0;
            } else if (row.navSections.count) {
                on += [self switchesOnIn:row.navSections];
            }
        }
    }
    return on;
}

+ (NSArray *)composedSections {
    NSMutableArray *out = [NSMutableArray array];

    BOOL featureListInserted = NO;

    for (NSDictionary *entry in [self sortedByOrder:_rootSections]) {
        // Splice the feature list in at its reserved position.
        if (!featureListInserted && [entry[@"order"] integerValue] > SCISettingsFeatureListOrder) {
            [out addObjectsFromArray:[self featureListSections]];
            featureListInserted = YES;
        }

        NSArray *(^builder)(void) = entry[@"builder"];
        NSArray *section = builder();
        if (section.count) [out addObjectsFromArray:section];
    }

    if (!featureListInserted) {
        [out addObjectsFromArray:[self featureListSections]];
    }

    return [out copy];
}

+ (NSArray *)featureListSections {
    NSArray<SCISetting *> *rows = [self featurePageRows];
    if (!rows.count) return @[];

    return @[@{
        @"header": SCILocalized(@"root_features"),
        @"rows": rows
    }];
}

@end
