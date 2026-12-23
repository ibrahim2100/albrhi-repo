#import "SCIYTSettingsRegistry.h"
#import "../Localization/SCILocalize.h"

/// Registrations, kept in the order they must appear rather than the order they arrived.
static NSMutableArray<SCIYTPage *> *sciPages = nil;

@implementation SCIYTPage

- (NSString *)title {
    return self.titleKey ? SCILocalized(self.titleKey) : _title;
}

- (NSString *)detail {
    return self.detailKey ? SCILocalized(self.detailKey) : _detail;
}

- (NSArray<SCISection *> *)sectionsFor:(SCIYTSettingsHostController *)host {
    if (!self.builder) return @[];

    NSMutableArray<SCISection *> *sections = [NSMutableArray array];

    @try {
        for (SCISection *section in self.builder(host)) {
            // An empty section is a feature that decided it has nothing to offer on this
            // build. Dropped rather than drawn as a heading over nothing.
            if (section.rows.count) [sections addObject:section];
        }
    } @catch (__unused NSException *exception) { }

    return sections;
}

@end


@implementation SCIYTSettingsRegistry

+ (void)registerPageWithOrder:(NSInteger)order
                     titleKey:(NSString *)titleKey
                    detailKey:(NSString *)detailKey
                       symbol:(NSString *)symbol
                        color:(UIColor *)color
                      builder:(SCIYTSectionsBuilder)builder {
    if (!builder || !titleKey.length) return;

    // +load ordering is undefined, so this can run before any +initialize would have. Built
    // here rather than relying on one.
    if (!sciPages) sciPages = [NSMutableArray array];

    SCIYTPage *page = [[SCIYTPage alloc] init];
    page.order = order;
    page.titleKey = titleKey;
    page.detailKey = detailKey;
    page.symbol = symbol;
    page.color = color;
    page.builder = builder;

    [sciPages addObject:page];
}

+ (NSArray<SCIYTPage *> *)pages {
    if (!sciPages) return @[];

    return [sciPages sortedArrayUsingComparator:^NSComparisonResult(SCIYTPage *a, SCIYTPage *b) {
        if (a.order == b.order) return NSOrderedSame;
        return (a.order < b.order) ? NSOrderedAscending : NSOrderedDescending;
    }];
}

@end
