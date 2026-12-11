#import "../SCISettingsRegistry.h"
#import "../TweakSettings.h"

@interface SCIPageReels : NSObject
@end

@implementation SCIPageReels

+ (void)load {
    [SCISettingsRegistry registerFeaturePageWithTitle:^NSString *{ return SCILocalized(@"page_reels"); }
                                              summary:^NSString *{ return SCILocalized(@"sum_reels"); }
                                                 icon:@"play.rectangle.fill"
                                                color:[UIColor systemPinkColor]
                                                order:20
                                             sections:^NSArray *{
        return @[
            @{
                @"header": SCILocalized(@"hdr_reels_playback"),
                @"rows": @[
                    [SCISetting menuCellWithTitle:SCILocalized(@"p_reels_tap_t") subtitle:SCILocalized(@"p_reels_tap_s") menu:[SCITweakSettings menus][@"reels_tap_control"]],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_reels_scrubber_t") subtitle:SCILocalized(@"p_reels_scrubber_s") defaultsKey:@"reels_show_scrubber"]
                ]
            },
            @{
                @"header": SCILocalized(@"hdr_reels_sound"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_reels_sound_t") subtitle:SCILocalized(@"p_reels_sound_s") defaultsKey:@"always_play_sound" requiresRestart:YES],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_reels_unmute_t") subtitle:SCILocalized(@"p_reels_unmute_s") defaultsKey:@"disable_auto_unmuting_reels" requiresRestart:YES]
                ]
            },
            @{
                @"header": SCILocalized(@"hdr_reels_screen"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_reels_native_autoscroll_t") subtitle:SCILocalized(@"p_reels_native_autoscroll_s") defaultsKey:@"reels_native_autoscroll_button"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_reels_date_t") subtitle:SCILocalized(@"p_reels_date_s") defaultsKey:@"reels_show_date"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_reels_header_t") subtitle:SCILocalized(@"p_reels_header_s") defaultsKey:@"hide_reels_header"]
                ]
            }
        ];
    }];
}

@end
