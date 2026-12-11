#import "../SCISettingsRegistry.h"
#import "../TweakSettings.h"

///
/// Home and Explore: what is taken off those two screens. The suggestion switches are one
/// checklist row, because the question is "which of these".
///
@interface SCIPageFeed : NSObject
@end

@implementation SCIPageFeed

+ (void)load {
    [SCISettingsRegistry registerFeaturePageWithTitle:^NSString *{ return SCILocalized(@"page_feed"); }
                                              summary:^NSString *{ return SCILocalized(@"sum_feed"); }
                                                 icon:@"house.fill"
                                                color:[UIColor systemOrangeColor]
                                                order:30
                                             sections:^NSArray *{
        SCISetting *suggestions = [SCISetting checklistCellWithTitle:SCILocalized(@"cl_suggestions")
                                                                icon:[SCISymbol symbolWithName:@"person.crop.rectangle.stack"]
                                                               items:@[
            [SCISetting switchCellWithTitle:SCILocalized(@"p_feed_nosuggposts_t") subtitle:SCILocalized(@"p_feed_nosuggposts_s") defaultsKey:@"no_suggested_post"],
            [SCISetting switchCellWithTitle:SCILocalized(@"p_feed_nosuggacct_t") subtitle:SCILocalized(@"p_feed_nosuggacct_s") defaultsKey:@"no_suggested_account"],
            [SCISetting switchCellWithTitle:SCILocalized(@"p_feed_nosuggreels_t") subtitle:SCILocalized(@"p_feed_nosuggreels_s") defaultsKey:@"no_suggested_reels"],
            [SCISetting switchCellWithTitle:SCILocalized(@"p_feed_nosuggthreads_t") subtitle:SCILocalized(@"p_feed_nosuggthreads_s") defaultsKey:@"no_suggested_threads"],
            [SCISetting switchCellWithTitle:SCILocalized(@"p_general_nosuggusers_t") subtitle:SCILocalized(@"p_general_nosuggusers_s") defaultsKey:@"no_suggested_users"],
            [SCISetting switchCellWithTitle:SCILocalized(@"p_general_nosuggchats_t") subtitle:SCILocalized(@"p_general_nosuggchats_s") defaultsKey:@"no_suggested_chats"]
        ]];

        return @[
            @{
                @"header": SCILocalized(@"p_hdr_cleanup_ads"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_general_ads_t") subtitle:SCILocalized(@"p_general_ads_s") defaultsKey:@"hide_ads"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_general_metaai_t") subtitle:SCILocalized(@"p_general_metaai_s") defaultsKey:@"hide_meta_ai"]
                ]
            },
            @{
                @"header": SCILocalized(@"p_hdr_cleanup_feed"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_feed_storytray_t") subtitle:SCILocalized(@"p_feed_storytray_s") defaultsKey:@"hide_stories_tray"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_feed_entirefeed_t") subtitle:SCILocalized(@"p_feed_entirefeed_s") defaultsKey:@"hide_entire_feed"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_feed_autoplay_t") subtitle:SCILocalized(@"p_feed_autoplay_s") defaultsKey:@"disable_feed_autoplay"],
                    suggestions
                ]
            },
            @{
                @"header": SCILocalized(@"p_hdr_cleanup_explore"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_general_exploregrid_t") subtitle:SCILocalized(@"p_general_exploregrid_s") defaultsKey:@"hide_explore_grid"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_general_trending_t") subtitle:SCILocalized(@"p_general_trending_s") defaultsKey:@"hide_trending_searches"]
                ]
            }
        ];
    }];
}

@end
