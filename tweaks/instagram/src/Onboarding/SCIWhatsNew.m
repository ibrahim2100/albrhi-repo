#import "SCIWhatsNew.h"
#import "../Utils.h"
#import "../Localization/SCILocalize.h"
#import "../Tweak.h"

/// Last version whose welcome screen the user actually saw.
static NSString *const SCILastSeenVersionKey = @"albrhi_last_seen_version";

/// Raised by hand when the rows below are rewritten: the screen appears for new content, not for
/// every version number (it used to show the same months-old list after each update).
static const NSInteger kSCIWhatsNewEdition = 2;
static NSString *const SCISeenEditionKey = @"albrhi_whatsnew_edition";

@implementation SCIWhatsNewItem

+ (instancetype)itemWithSymbol:(NSString *)symbolName
                         title:(NSString *)title
                        detail:(NSString *)detail
                          tint:(UIColor *)tint {
    SCIWhatsNewItem *item = [[SCIWhatsNewItem alloc] init];
    if (!item) return nil;

    item->_symbolName = [symbolName copy];
    item->_title = [title copy];
    item->_detail = [detail copy];
    item->_tint = tint;

    return item;
}

@end

@implementation SCIWhatsNew

// MARK: - Presentation decision

+ (NSString *)lastSeenVersion {
    return [[NSUserDefaults standardUserDefaults] stringForKey:SCILastSeenVersionKey];
}

+ (BOOL)isFirstInstall {
    // The legacy key means an older Albrhi ran here — an update, not a fresh install.
    BOOL ranBefore = [[NSUserDefaults standardUserDefaults] objectForKey:@"SCInstaFirstRun"] != nil;

    return ![self lastSeenVersion] && !ranBefore;
}

+ (BOOL)shouldPresent {
    return [self isFirstInstall] || [[NSUserDefaults standardUserDefaults] integerForKey:SCISeenEditionKey] < kSCIWhatsNewEdition;
}

+ (void)markCurrentVersionSeen {
    [[NSUserDefaults standardUserDefaults] setObject:SCIVersionString forKey:SCILastSeenVersionKey];
    [[NSUserDefaults standardUserDefaults] setInteger:kSCIWhatsNewEdition forKey:SCISeenEditionKey];
}

// MARK: - Copy

+ (NSString *)headlineForFirstInstall:(BOOL)firstInstall {
    if (firstInstall) return SCILocalized(@"wn_welcome_title");

    return [NSString stringWithFormat:SCILocalized(@"wn_update_title"), SCIVersionString];
}

+ (NSString *)subheadlineForFirstInstall:(BOOL)firstInstall {
    return firstInstall ? SCILocalized(@"wn_welcome_sub") : SCILocalized(@"wn_update_sub");
}

+ (NSString *)footnoteForFirstInstall:(BOOL)firstInstall {
    return firstInstall ? SCILocalized(@"wn_footnote_welcome") : SCILocalized(@"wn_footnote_update");
}

// MARK: - Intro (first launch, before what's-new)

+ (NSString *)introHeadline {
    return SCILocalized(@"wn_intro_title");
}

+ (NSString *)introSubheadline {
    return SCILocalized(@"wn_intro_sub");
}

+ (NSArray<SCIWhatsNewItem *> *)introItems {
    UIColor *accent = [SCIUtils SCIColor_Primary];

    return @[
        [SCIWhatsNewItem itemWithSymbol:@"line.3.horizontal"
                                  title:SCILocalized(@"wn_i1_title")
                                 detail:SCILocalized(@"wn_i1_detail")
                                   tint:accent],
        [SCIWhatsNewItem itemWithSymbol:@"magnifyingglass"
                                  title:SCILocalized(@"wn_i2_title")
                                 detail:SCILocalized(@"wn_i2_detail")
                                   tint:[UIColor systemBlueColor]],
        [SCIWhatsNewItem itemWithSymbol:@"arrow.down.circle.fill"
                                  title:SCILocalized(@"wn_i3_title")
                                 detail:SCILocalized(@"wn_i3_detail")
                                   tint:[UIColor systemGreenColor]]
    ];
}

+ (NSArray<SCIWhatsNewItem *> *)itemsForFirstInstall:(BOOL)firstInstall {
    UIColor *accent = [SCIUtils SCIColor_Primary];

    // First install answers "what is this and where do I start".
    // An update answers "what changed since you last looked".
    if (firstInstall) {
        return @[
            [SCIWhatsNewItem itemWithSymbol:@"arrow.down.circle.fill"
                                      title:SCILocalized(@"wn_w1_title")
                                     detail:SCILocalized(@"wn_w1_detail")
                                       tint:accent],
            [SCIWhatsNewItem itemWithSymbol:@"eye.slash.fill"
                                      title:SCILocalized(@"wn_w2_title")
                                     detail:SCILocalized(@"wn_w2_detail")
                                       tint:[UIColor systemIndigoColor]],
            [SCIWhatsNewItem itemWithSymbol:@"sparkles"
                                      title:SCILocalized(@"wn_w3_title")
                                     detail:SCILocalized(@"wn_w3_detail")
                                       tint:[UIColor systemTealColor]],
            [SCIWhatsNewItem itemWithSymbol:@"hand.tap.fill"
                                      title:SCILocalized(@"wn_w4_title")
                                     detail:SCILocalized(@"wn_w4_detail")
                                       tint:[UIColor systemPinkColor]],
            [SCIWhatsNewItem itemWithSymbol:@"stethoscope"
                                      title:SCILocalized(@"wn_w5_title")
                                     detail:SCILocalized(@"wn_w5_detail")
                                       tint:[UIColor systemOrangeColor]]
        ];
    }

    return @[
        [SCIWhatsNewItem itemWithSymbol:@"infinity"
                                  title:SCILocalized(@"wn_u1_title")
                                 detail:SCILocalized(@"wn_u1_detail")
                                   tint:accent],
        [SCIWhatsNewItem itemWithSymbol:@"speaker.wave.3.fill"
                                  title:SCILocalized(@"wn_u2_title")
                                 detail:SCILocalized(@"wn_u2_detail")
                                   tint:[UIColor systemPurpleColor]],
        [SCIWhatsNewItem itemWithSymbol:@"doc.on.doc.fill"
                                  title:SCILocalized(@"wn_u3_title")
                                 detail:SCILocalized(@"wn_u3_detail")
                                   tint:[UIColor systemTealColor]],
        [SCIWhatsNewItem itemWithSymbol:@"arrow.down.circle.fill"
                                  title:SCILocalized(@"wn_u4_title")
                                 detail:SCILocalized(@"wn_u4_detail")
                                   tint:[UIColor systemGreenColor]],
        [SCIWhatsNewItem itemWithSymbol:@"checkmark.seal.fill"
                                  title:SCILocalized(@"wn_u5_title")
                                 detail:SCILocalized(@"wn_u5_detail")
                                   tint:[UIColor systemBlueColor]]
    ];
}

@end
