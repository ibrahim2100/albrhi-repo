//
//  SCITTRowCatalog.m
//  Albrhi for TikTok
//
//  Every settings row, defined once and looked up by the key of its title. Where each one is shown is decided in SCITTSectionLayout.m.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "../Features/Button/SCITTButtonStyle.h"
#import "../Features/Region/SCITTRegionTable.h"
#import "../Features/Storage/SCITTCache.h"
#import "../Localization/SCILocalize.h"
#import "../Prefs.h"
#import "../Tweak.h"
#import "../UI/SCITTToast.h"
#import "../UI/SCITTWelcome.h"
#import "SCITTReport.h"
#import "SCITTSectionRegistry.h"
#import "SCITTStatus.h"
#import <UIKit/UIKit.h>
#import <objc/runtime.h>

static NSDictionary *SCITTSwitch(NSString *pref, NSString *title, NSString *note, NSString *icon, UIColor *color) {
    return @{
        kSCIRowKind: kSCIKindSwitch,
        kSCIRowPref: pref,
        kSCIRowTitle: title,
        kSCIRowNote: note,
        kSCIRowIcon: icon,
        kSCIRowColor: color,
    };
}

/// One option per design, each with a picture of itself. The first (the tool's own mark) is the default and stores nothing.
static NSArray<NSDictionary *> *SCITTButtonStyleOptions(void) {
    NSMutableArray *options = [NSMutableArray array];
    for (NSUInteger i = 0; i < SCITTButtonStyleCount(); i++) {
        [options addObject:@{
            @"value": i == 0 ? @"" : SCITTButtonStyleID(i),
            @"title": SCILocalized(SCITTButtonStyleNameKey(i)),
            @"image": SCITTButtonStylePreview(i, 28),
        }];
    }
    return options;
}

NSDictionary *SCITTRowNamed(NSString *name) {
    typedef NSDictionary *(^RowBuilder)(void);
    static NSDictionary<NSString *, RowBuilder> *builders;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        builders = @{
            @"row_gesture": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefGestureOpen,
                        kSCIRowTitle: SCILocalized(@"row_gesture"),
                        kSCIRowNote: SCILocalized(@"row_gesture_note"),
                        kSCIRowIcon: @"hand.tap.fill",
                        kSCIRowColor: [UIColor systemGrayColor],
                    };
            },
            @"row_welcome": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindLink,
                        kSCIRowDestination: kSCIDestinationWelcome,
                        kSCIRowTitle: SCILocalized(@"row_welcome"),
                        kSCIRowNote: SCILocalized(@"row_welcome_note"),
                        kSCIRowIcon: @"sparkles",
                        kSCIRowColor: SCIAccent(),
                    };
            },
            @"row_report": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindLink,
                        kSCIRowDestination: kSCIDestinationReport,
                        kSCIRowTitle: SCILocalized(@"row_report"),
                        kSCIRowNote: SCILocalized(@"row_report_note"),
                        kSCIRowIcon: @"stethoscope",
                        kSCIRowColor: [UIColor systemGrayColor],
                    };
            },
            @"row_open_safari": ^NSDictionary *{
        return SCITTSwitch(SCIPrefOpenInSafari, SCILocalized(@"row_open_safari"), SCILocalized(@"row_open_safari_note"), @"safari.fill", [UIColor systemBlueColor]);
            },
            @"row_hide_warnings": ^NSDictionary *{
        return SCITTSwitch(SCIPrefHideWarnings, SCILocalized(@"row_hide_warnings"), SCILocalized(@"row_hide_warnings_note"), @"exclamationmark.triangle.fill", [UIColor systemOrangeColor]);
            },
            @"row_hide_tikbot": ^NSDictionary *{
        return SCITTSwitch(SCIPrefHideTikBot, SCILocalized(@"row_hide_tikbot"), SCILocalized(@"row_hide_tikbot_note"), @"sparkles", [UIColor systemPurpleColor]);
            },
            @"row_unmute": ^NSDictionary *{
        return SCITTSwitch(SCIPrefUnmute, SCILocalized(@"row_unmute"), SCILocalized(@"row_unmute_note"), @"speaker.wave.2.fill", [UIColor systemGreenColor]);
            },
            @"row_auto_advance": ^NSDictionary *{
        return SCITTSwitch(SCIPrefAutoAdvance, SCILocalized(@"row_auto_advance"), SCILocalized(@"row_auto_advance_note"), @"arrow.down.to.line", [UIColor systemIndigoColor]);
            },
            @"row_open_following": ^NSDictionary *{
        return SCITTSwitch(SCIPrefOpenFollowing, SCILocalized(@"row_open_following"), SCILocalized(@"row_open_following_note"), @"person.2.fill", [UIColor systemIndigoColor]);
            },
            @"row_long_bio": ^NSDictionary *{
        return SCITTSwitch(SCIPrefLongBio, SCILocalized(@"row_long_bio"), SCILocalized(@"row_long_bio_note"), @"text.alignleft", [UIColor systemTealColor]);
            },
            @"row_copy_menu": ^NSDictionary *{
        return SCITTSwitch(SCIPrefCopyMenu, SCILocalized(@"row_copy_menu"), SCILocalized(@"row_copy_menu_note"), @"doc.on.doc.fill", [UIColor systemTealColor]);
            },
            @"row_save_avatar": ^NSDictionary *{
        return SCITTSwitch(SCIPrefSaveAvatar, SCILocalized(@"row_save_avatar"), SCILocalized(@"row_save_avatar_note"), @"person.crop.circle.fill", [UIColor systemTealColor]);
            },
            @"row_no_surveys": ^NSDictionary *{
        return SCITTSwitch(SCIPrefNoSurveys, SCILocalized(@"row_no_surveys"), SCILocalized(@"row_no_surveys_note"), @"list.bullet.clipboard.fill", [UIColor systemOrangeColor]);
            },
            @"row_hide_tako": ^NSDictionary *{
        return SCITTSwitch(SCIPrefHideTako, SCILocalized(@"row_hide_tako"), SCILocalized(@"row_hide_tako_note"), @"sparkles", [UIColor systemPurpleColor]);
            },
            @"row_hide_pendants": ^NSDictionary *{
        return SCITTSwitch(SCIPrefHidePendants, SCILocalized(@"row_hide_pendants"), SCILocalized(@"row_hide_pendants_note"), @"gift.fill", [UIColor systemPinkColor]);
            },
            @"row_hide_boards": ^NSDictionary *{
        return SCITTSwitch(SCIPrefHideBoards, SCILocalized(@"row_hide_boards"), SCILocalized(@"row_hide_boards_note"), @"rectangle.on.rectangle.fill", [UIColor systemIndigoColor]);
            },
            @"row_hide_search_history": ^NSDictionary *{
        return SCITTSwitch(SCIPrefHideSearchHistory, SCILocalized(@"row_hide_search_history"), SCILocalized(@"row_hide_search_history_note"), @"clock.arrow.circlepath", [UIColor systemTealColor]);
            },
            @"row_no_sensitive_mask": ^NSDictionary *{
        return SCITTSwitch(SCIPrefNoSensitiveMask, SCILocalized(@"row_no_sensitive_mask"), SCILocalized(@"row_no_sensitive_mask_note"), @"eye.trianglebadge.exclamationmark.fill", [UIColor systemRedColor]);
            },
            @"row_comment_search": ^NSDictionary *{
        return SCITTSwitch(SCIPrefCommentSearch, SCILocalized(@"row_comment_search"), SCILocalized(@"row_comment_search_note"), @"magnifyingglass", [UIColor systemTealColor]);
            },
            @"row_comment_translate": ^NSDictionary *{
        return SCITTSwitch(SCIPrefCommentTranslate, SCILocalized(@"row_comment_translate"), SCILocalized(@"row_comment_translate_note"), @"character.bubble.fill", [UIColor systemBlueColor]);
            },
            @"row_comment_clean_copy": ^NSDictionary *{
        return SCITTSwitch(SCIPrefCommentCleanCopy, SCILocalized(@"row_comment_clean_copy"), SCILocalized(@"row_comment_clean_copy_note"), @"doc.on.doc.fill", [UIColor systemIndigoColor]);
            },
            @"row_comment_save_sticker": ^NSDictionary *{
        return SCITTSwitch(SCIPrefCommentSaveSticker, SCILocalized(@"row_comment_save_sticker"), SCILocalized(@"row_comment_save_sticker_note"), @"arrow.down.to.line", [UIColor systemGreenColor]);
            },
            @"row_confirm_like": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefConfirmLike,
                        kSCIRowTitle: SCILocalized(@"row_confirm_like"),
                        kSCIRowNote: SCILocalized(@"row_confirm_like_note"),
                        kSCIRowIcon: @"heart.fill",
                        kSCIRowColor: [UIColor systemRedColor],
                    };
            },
            @"row_confirm_follow": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefConfirmFollow,
                        kSCIRowTitle: SCILocalized(@"row_confirm_follow"),
                        kSCIRowNote: SCILocalized(@"row_confirm_follow_note"),
                        kSCIRowIcon: @"person.badge.plus",
                        kSCIRowColor: [UIColor systemPinkColor],
                    };
            },
            @"row_confirm_comment_like": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefConfirmCommentLike,
                        kSCIRowTitle: SCILocalized(@"row_confirm_comment_like"),
                        kSCIRowNote: SCILocalized(@"row_confirm_comment_like_note"),
                        kSCIRowIcon: @"text.bubble.fill",
                        kSCIRowColor: [UIColor systemRedColor],
                    };
            },
            @"row_confirm_comment_dislike": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefConfirmCommentDislike,
                        kSCIRowTitle: SCILocalized(@"row_confirm_comment_dislike"),
                        kSCIRowNote: SCILocalized(@"row_confirm_comment_dislike_note"),
                        kSCIRowIcon: @"hand.thumbsdown.fill",
                        kSCIRowColor: [UIColor systemOrangeColor],
                    };
            },
            @"row_confirm_delete": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefConfirmDelete,
                        kSCIRowTitle: SCILocalized(@"row_confirm_delete"),
                        kSCIRowNote: SCILocalized(@"row_confirm_delete_note"),
                        kSCIRowIcon: @"trash.fill",
                        kSCIRowColor: [UIColor systemRedColor],
                    };
            },
            @"row_undo_delete": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefUndoDelete,
                        kSCIRowTitle: SCILocalized(@"row_undo_delete"),
                        kSCIRowNote: SCILocalized(@"row_undo_delete_note"),
                        kSCIRowIcon: @"arrow.uturn.backward.circle.fill",
                        kSCIRowColor: [UIColor systemOrangeColor],
                    };
            },
            @"row_download_button": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefDownloadButton,
                        kSCIRowTitle: SCILocalized(@"row_download_button"),
                        kSCIRowNote: SCILocalized(@"row_download_button_note"),
                        kSCIRowIcon: @"arrow.down",
                        kSCIRowColor: SCIAccent(),
                    };
            },
            @"row_button_style": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindChoice,
                        kSCIRowPref: SCIPrefButtonStyle,
                        kSCIRowOptions: SCITTButtonStyleOptions(),
                        kSCIRowChoiceFooter: SCILocalized(@"button_style_footer"),
                        kSCIRowTitle: SCILocalized(@"row_button_style"),
                        kSCIRowNote: SCILocalized(@"row_button_style_note"),
                        kSCIRowIcon: @"paintbrush",
                        kSCIRowColor: SCIAccent(),
                    };
            },
            @"row_button_label": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindChoice,
                        kSCIRowPref: SCIPrefButtonLabel,
                        kSCIRowOptions: @[
                            @{@"value": @"",     @"title": SCILocalized(@"btn_label_name")},
                            @{@"value": @"word", @"title": SCILocalized(@"btn_label_word")},
                            @{@"value": @"none", @"title": SCILocalized(@"btn_label_none")},
                        ],
                        kSCIRowChoiceFooter: SCILocalized(@"button_label_footer"),
                        kSCIRowTitle: SCILocalized(@"row_button_label"),
                        kSCIRowNote: SCILocalized(@"row_button_label_note"),
                        kSCIRowIcon: @"textformat",
                        kSCIRowColor: SCIAccent(),
                    };
            },
            @"row_photo_download": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefPhotoDownload,
                        kSCIRowTitle: SCILocalized(@"row_photo_download"),
                        kSCIRowNote: SCILocalized(@"row_photo_download_note"),
                        kSCIRowIcon: @"photo.on.rectangle.angled",
                        kSCIRowColor: [UIColor systemPinkColor],
                    };
            },
            @"row_photo_audio": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefPhotoAudio,
                        kSCIRowTitle: SCILocalized(@"row_photo_audio"),
                        kSCIRowNote: SCILocalized(@"row_photo_audio_note"),
                        kSCIRowIcon: @"music.note",
                        kSCIRowColor: [UIColor systemPurpleColor],
                    };
            },
            @"row_external_hd": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefExternalHD,
                        kSCIRowTitle: SCILocalized(@"row_external_hd"),
                        kSCIRowNote: SCILocalized(@"row_external_hd_note"),
                        kSCIRowIcon: @"antenna.radiowaves.left.and.right",
                        kSCIRowColor: [UIColor systemOrangeColor],
                        kSCIRowWarns: @YES,
                    };
            },
            @"row_accounts": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefUnlimitedAccounts,
                        kSCIRowTitle: SCILocalized(@"row_accounts"),
                        kSCIRowNote: SCILocalized(@"row_accounts_note"),
                        kSCIRowIcon: @"person.2.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_profile_bg": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefProfileBackground,
                        kSCIRowTitle: SCILocalized(@"row_profile_bg"),
                        kSCIRowNote: SCILocalized(@"row_profile_bg_note"),
                        kSCIRowIcon: @"photo.on.rectangle",
                        kSCIRowColor: [UIColor systemTealColor],
                    };
            },
            @"row_no_loop": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefNoLoop,
                        kSCIRowTitle: SCILocalized(@"row_no_loop"),
                        kSCIRowNote: SCILocalized(@"row_no_loop_note"),
                        kSCIRowIcon: @"repeat.circle.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_speed": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindChoice,
                        kSCIRowPref: SCIPrefSpeedRate,
                        kSCIRowOptions: @[
                            @{@"value": @1.0,  @"title": SCILocalized(@"speed_normal")},
                            @{@"value": @0.5,  @"title": @"0.5×"},
                            @{@"value": @0.75, @"title": @"0.75×"},
                            @{@"value": @1.25, @"title": @"1.25×"},
                            @{@"value": @1.5,  @"title": @"1.5×"},
                            @{@"value": @1.75, @"title": @"1.75×"},
                            @{@"value": @2.0,  @"title": @"2×"},
                            @{@"value": @3.0,  @"title": @"3×"},
                        ],
                        kSCIRowTitle: SCILocalized(@"row_speed"),
                        kSCIRowNote: SCILocalized(@"row_speed_note"),
                        kSCIRowIcon: @"speedometer",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_long_comments": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefLongComments,
                        kSCIRowTitle: SCILocalized(@"row_long_comments"),
                        kSCIRowNote: SCILocalized(@"row_long_comments_note"),
                        kSCIRowIcon: @"text.bubble.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_disabled_comments": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefDisabledComments,
                        kSCIRowTitle: SCILocalized(@"row_disabled_comments"),
                        kSCIRowNote: SCILocalized(@"row_disabled_comments_note"),
                        kSCIRowIcon: @"bubble.left.and.exclamationmark.bubble.right.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_sort_any": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefSortAnyProfile,
                        kSCIRowTitle: SCILocalized(@"row_sort_any"),
                        kSCIRowNote: SCILocalized(@"row_sort_any_note"),
                        kSCIRowIcon: @"arrow.up.arrow.down.circle.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_video_count": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefVideoCount,
                        kSCIRowTitle: SCILocalized(@"row_video_count"),
                        kSCIRowNote: SCILocalized(@"row_video_count_note"),
                        kSCIRowIcon: @"number.circle.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_lock": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefAppLock,
                        kSCIRowTitle: SCILocalized(@"row_lock"),
                        kSCIRowNote: SCILocalized(@"row_lock_note"),
                        kSCIRowIcon: @"lock.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_keep_recalled": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefKeepRecalled,
                        kSCIRowTitle: SCILocalized(@"row_keep_recalled"),
                        kSCIRowNote: SCILocalized(@"row_keep_recalled_note"),
                        kSCIRowIcon: @"arrow.uturn.backward.circle.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_video_date": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefVideoDate,
                        kSCIRowTitle: SCILocalized(@"row_video_date"),
                        kSCIRowNote: SCILocalized(@"row_video_date_note"),
                        kSCIRowIcon: @"calendar",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_visitors": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefVisitorLog,
                        kSCIRowTitle: SCILocalized(@"row_visitors"),
                        kSCIRowNote: SCILocalized(@"row_visitors_note"),
                        kSCIRowIcon: @"eye.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_exact_counts": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefExactCounts,
                        kSCIRowTitle: SCILocalized(@"row_exact_counts"),
                        kSCIRowNote: SCILocalized(@"row_exact_counts_note"),
                        kSCIRowIcon: @"number.circle.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_oled_keyboard": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefOLEDKeyboard,
                        kSCIRowTitle: SCILocalized(@"row_oled_keyboard"),
                        kSCIRowNote: SCILocalized(@"row_oled_keyboard_note"),
                        kSCIRowIcon: @"keyboard.fill",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_audio_save": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefAudioSave,
                        kSCIRowTitle: SCILocalized(@"row_audio_save"),
                        kSCIRowNote: SCILocalized(@"row_audio_save_note"),
                        kSCIRowIcon: @"waveform",
                        kSCIRowColor: [UIColor systemIndigoColor],
                    };
            },
            @"row_privacy_story": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefPrivacyStory,
                        kSCIRowTitle: SCILocalized(@"row_privacy_story"),
                        kSCIRowNote: SCILocalized(@"row_privacy_story_note"),
                        kSCIRowIcon: @"eye.slash.fill",
                        kSCIRowColor: [UIColor systemTealColor],
                    };
            },
            @"row_privacy_messages": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefPrivacyMessages,
                        kSCIRowTitle: SCILocalized(@"row_privacy_messages"),
                        kSCIRowNote: SCILocalized(@"row_privacy_messages_note"),
                        kSCIRowIcon: @"message.fill",
                        kSCIRowColor: [UIColor systemTealColor],
                    };
            },
            @"row_privacy_profile": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefPrivacyProfile,
                        kSCIRowTitle: SCILocalized(@"row_privacy_profile"),
                        kSCIRowNote: SCILocalized(@"row_privacy_profile_note"),
                        kSCIRowIcon: @"person.fill.questionmark",
                        kSCIRowColor: [UIColor systemTealColor],
                    };
            },
            @"row_read_alert": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefReadAlert,
                        kSCIRowTitle: SCILocalized(@"row_read_alert"),
                        kSCIRowNote: SCILocalized(@"row_read_alert_note"),
                        kSCIRowIcon: @"bell.badge.fill",
                        kSCIRowColor: [UIColor systemTealColor],
                    };
            },
            @"row_hide_online": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefHideOnline,
                        kSCIRowTitle: SCILocalized(@"row_hide_online"),
                        kSCIRowNote: SCILocalized(@"row_hide_online_note"),
                        kSCIRowIcon: @"circle.slash",
                        kSCIRowColor: [UIColor systemTealColor],
                    };
            },
            @"row_hide_typing": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefHideTyping,
                        kSCIRowTitle: SCILocalized(@"row_hide_typing"),
                        kSCIRowNote: SCILocalized(@"row_hide_typing_note"),
                        kSCIRowIcon: @"ellipsis.bubble.fill",
                        kSCIRowColor: [UIColor systemTealColor],
                    };
            },
            @"row_region": ^NSDictionary *{
        // The first option is "real": it removes the key, so nothing is rewritten.
            NSMutableArray *options = [NSMutableArray arrayWithObject:@{@"value": @"", @"title": SCILocalized(@"region_real")}];
            for (NSDictionary *entry in SCITTRegionTable()) {
                [options addObject:@{@"value": entry[@"code"], @"title": [NSString stringWithFormat:@"%@ — %@", SCITTRegionName(entry), entry[@"code"]]}];
            }
            return @{
                        kSCIRowKind: kSCIKindChoice,
                        kSCIRowPref: SCIPrefRegionCode,
                        kSCIRowOptions: options,
                        kSCIRowChoiceFooter: SCILocalized(@"region_footer"),
                        kSCIRowTitle: SCILocalized(@"row_region"),
                        kSCIRowNote: SCILocalized(@"row_region_note"),
                        kSCIRowIcon: @"globe",
                        kSCIRowColor: [UIColor systemTealColor],
                        kSCIRowWarns: @YES,
                    };
            },
            @"row_cache_auto": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindChoice,
                        kSCIRowPref: SCIPrefCacheAuto,
                        kSCIRowOptions: @[
                            @{@"value": @0,    @"title": SCILocalized(@"cache_auto_off")},
                            @{@"value": @1,    @"title": SCILocalized(@"cache_auto_always")},
                            @{@"value": @500,  @"title": SCILocalized(@"cache_auto_500")},
                            @{@"value": @1000, @"title": SCILocalized(@"cache_auto_1000")},
                            @{@"value": @2000, @"title": SCILocalized(@"cache_auto_2000")},
                        ],
                        kSCIRowChoiceFooter: SCILocalized(@"cache_auto_footer"),
                        kSCIRowTitle: SCILocalized(@"row_cache_auto"),
                        kSCIRowNote: SCILocalized(@"row_cache_auto_note"),
                        kSCIRowIcon: @"clock.arrow.circlepath",
                        kSCIRowColor: [UIColor systemGreenColor],
                    };
            },
            @"row_cache_clear": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindAction,
                        kSCIRowAction: ^{
                            [SCITTToast noticeWithText:SCILocalized(@"cache_clearing") symbol:@"trash"];
                            SCITTCacheClearNow(^(unsigned long long freed) {
                                NSString *size = [NSByteCountFormatter stringFromByteCount:(long long)freed countStyle:NSByteCountFormatterCountStyleFile];
                                [SCITTToast noticeWithText:freed ? [NSString stringWithFormat:SCILocalized(@"cache_cleared"), size] : SCILocalized(@"cache_nothing")
                                                    symbol:@"checkmark.circle.fill"];
                            });
                        },
                        kSCIRowTitle: SCILocalized(@"row_cache_clear"),
                        // The live number: what is in the two folders right now, measured when the page opens.
                        kSCIRowNote: [NSString stringWithFormat:SCILocalized(@"row_cache_clear_note"), SCITTCacheSummary()],
                        kSCIRowIcon: @"trash",
                        kSCIRowColor: [UIColor systemGreenColor],
                    };
            },
            @"row_ads": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefHideAds,
                        kSCIRowTitle: SCILocalized(@"row_ads"),
                        kSCIRowNote: SCILocalized(@"row_ads_note"),
                        kSCIRowIcon: @"nosign",
                        kSCIRowColor: [UIColor systemRedColor],
                    };
            },
            @"row_progress_bar": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefProgressBar,
                        kSCIRowTitle: SCILocalized(@"row_progress_bar"),
                        kSCIRowNote: SCILocalized(@"row_progress_bar_note"),
                        kSCIRowIcon: @"slider.horizontal.below.rectangle",
                        kSCIRowColor: [UIColor systemBlueColor],
                    };
            },
            @"row_hide_live": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefHideLive,
                        kSCIRowTitle: SCILocalized(@"row_hide_live"),
                        kSCIRowNote: SCILocalized(@"row_hide_live_note"),
                        kSCIRowIcon: @"dot.radiowaves.left.and.right",
                        kSCIRowColor: [UIColor systemRedColor],
                    };
            },
            @"row_skip_suggested": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefSkipSuggested,
                        kSCIRowTitle: SCILocalized(@"row_skip_suggested"),
                        kSCIRowNote: SCILocalized(@"row_skip_suggested_note"),
                        kSCIRowIcon: @"person.crop.circle.badge.xmark",
                        kSCIRowColor: [UIColor systemRedColor],
                    };
            },
            @"row_budget_videos": ^NSDictionary *{
        return @{
                        // A soft daily limit: a card with the numbers and a choice, never a lock. Both off by default.
                        kSCIRowKind: kSCIKindChoice,
                        kSCIRowPref: SCIPrefBudgetVideos,
                        kSCIRowOptions: @[
                            @{@"value": @0,   @"title": SCILocalized(@"budget_off")},
                            @{@"value": @20,  @"title": @"20"},
                            @{@"value": @50,  @"title": @"50"},
                            @{@"value": @100, @"title": @"100"},
                            @{@"value": @200, @"title": @"200"},
                        ],
                        kSCIRowChoiceFooter: SCILocalized(@"budget_videos_footer"),
                        kSCIRowTitle: SCILocalized(@"row_budget_videos"),
                        kSCIRowNote: SCILocalized(@"row_budget_videos_note"),
                        kSCIRowIcon: @"hourglass",
                        kSCIRowColor: [UIColor systemOrangeColor],
                    };
            },
            @"row_budget_minutes": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindChoice,
                        kSCIRowPref: SCIPrefBudgetMinutes,
                        kSCIRowOptions: @[
                            @{@"value": @0,   @"title": SCILocalized(@"budget_off")},
                            @{@"value": @15,  @"title": @"15"},
                            @{@"value": @30,  @"title": @"30"},
                            @{@"value": @60,  @"title": @"60"},
                            @{@"value": @120, @"title": @"120"},
                        ],
                        kSCIRowChoiceFooter: SCILocalized(@"budget_minutes_footer"),
                        kSCIRowTitle: SCILocalized(@"row_budget_minutes"),
                        kSCIRowNote: SCILocalized(@"row_budget_minutes_note"),
                        kSCIRowIcon: @"timer",
                        kSCIRowColor: [UIColor systemOrangeColor],
                    };
            },
            @"row_video_stats": ^NSDictionary *{
        return @{
                        kSCIRowKind: kSCIKindSwitch,
                        kSCIRowPref: SCIPrefVideoStats,
                        kSCIRowTitle: SCILocalized(@"row_video_stats"),
                        kSCIRowNote: SCILocalized(@"row_video_stats_note"),
                        kSCIRowIcon: @"flag",
                        kSCIRowColor: [UIColor systemBlueColor],
                    };
            },
        };
    });
    RowBuilder build = builders[name];
    return build ? build() : nil;
}
