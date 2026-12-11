#import "../SCISettingsRegistry.h"
#import "../TweakSettings.h"
#import "../SCISymbol.h"
#import "../SCIUnsentLogViewController.h"
#import "../../Features/StoriesAndMessages/SCIUnsentLog.h"

///
/// Messages: the chat itself, the inbox around it, and visual messages. What Instagram tells
/// others about you (seen, typing, screenshots) is on Privacy.
///
@interface SCIPageStoriesMessages : NSObject
@end

@implementation SCIPageStoriesMessages

+ (void)load {
    [SCISettingsRegistry registerFeaturePageWithTitle:^NSString *{ return SCILocalized(@"page_stories_messages"); }
                                              summary:^NSString *{ return SCILocalized(@"sum_messages"); }
                                                 icon:@"bubble.left.and.bubble.right.fill"
                                                color:[UIColor systemBlueColor]
                                                order:40
                                             sections:^NSArray *{
        SCISetting *chatButtons = [SCISetting checklistCellWithTitle:SCILocalized(@"cl_chat_buttons")
                                                                icon:[SCISymbol symbolWithName:@"bubble.left.and.bubble.right"]
                                                               items:@[
            [SCISetting switchCellWithTitle:SCILocalized(@"p_dm_voicecall_t") subtitle:SCILocalized(@"p_dm_voicecall_s") defaultsKey:@"hide_voice_call_button" requiresRestart:YES],
            [SCISetting switchCellWithTitle:SCILocalized(@"p_dm_videocall_t") subtitle:SCILocalized(@"p_dm_videocall_s") defaultsKey:@"hide_video_call_button" requiresRestart:YES],
            [SCISetting switchCellWithTitle:SCILocalized(@"p_reels_blend_t") subtitle:SCILocalized(@"p_reels_blend_s") defaultsKey:@"hide_reels_blend"]
        ]];

        return @[
            @{
                @"header": SCILocalized(@"p_hdr_messages"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_dm_lastactive_t") subtitle:SCILocalized(@"p_dm_lastactive_s") defaultsKey:@"dm_full_last_active"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_dm_keepunsent_t") subtitle:SCILocalized(@"p_dm_keepunsent_s") defaultsKey:@"keep_unsent_messages" requiresRestart:YES],
                    [SCISetting navigationCellWithTitle:SCILocalized(@"unsent_log_title")
                                               subtitle:SCILocalized(@"unsent_log_sub")
                                                   icon:[SCISymbol symbolWithName:@"trash.slash.fill" color:[UIColor systemRedColor] size:20.0]
                                         viewController:[[SCIUnsentLogViewController alloc] init]],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_dm_sendfile_t") subtitle:SCILocalized(@"p_dm_sendfile_s") defaultsKey:@"send_file" requiresRestart:YES]
                ]
            },
            @{
                @"header": SCILocalized(@"p_hdr_cleanup_inbox"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_general_hidenotes_t") subtitle:SCILocalized(@"p_general_hidenotes_s") defaultsKey:@"hide_notes_tray"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_general_friendsmap_t") subtitle:SCILocalized(@"p_general_friendsmap_s") defaultsKey:@"hide_friends_map"],
                    chatButtons
                ]
            },
            @{
                @"header": SCILocalized(@"p_hdr_visual"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_sm_replay_t") subtitle:SCILocalized(@"p_sm_replay_s") defaultsKey:@"unlimited_replay"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_sm_viewonce_t") subtitle:SCILocalized(@"p_sm_viewonce_s") defaultsKey:@"disable_view_once_limitations"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_sm_instants_t") subtitle:SCILocalized(@"p_sm_instants_s") defaultsKey:@"disable_instants_creation" requiresRestart:YES]
                ]
            }
        ];
    }];
}

@end
