//
//  SCITTSectionLayout.m
//  Albrhi for TikTok
//
//  The settings screen's sections and which rows each holds, in order. The rows themselves are in SCITTRowCatalog.m.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import "SCITTSectionRegistry.h"
#import "../Localization/SCILocalize.h"
#import "../Prefs.h"
#import "../Tweak.h"

static NSArray<NSDictionary *> *SCITTRows(NSArray<NSString *> *names) {
    NSMutableArray<NSDictionary *> *rows = [NSMutableArray array];
    for (NSString *name in names) {
        NSDictionary *row = SCITTRowNamed(name);
        if (row) [rows addObject:row];
    }
    return rows;
}

static void SCITTSection(NSInteger order, NSString *titleKey, NSString *icon, UIColor *(^color)(void), NSArray<NSString *> *rows) {
    SCITTRegisterSection(order, ^NSDictionary *{
        return @{
            kSCISectionIcon: icon,
            kSCISectionColor: color(),
            kSCISectionTitle: SCILocalized(titleKey),
            kSCISectionNote: SCILocalized([titleKey stringByAppendingString:@"_note"]),
            kSCISectionRows: SCITTRows(rows),
        };
    });
}

@interface SCITTSectionLayout : NSObject
@end

@implementation SCITTSectionLayout

+ (void)load {
    SCITTSection(10, @"section_download", @"arrow.down.circle.fill", ^{ return SCIAccent(); }, @[
        @"row_download_button", @"row_button_style", @"row_button_label",
        @"row_photo_download", @"row_photo_audio", @"row_audio_save",
        @"row_copy_menu", @"row_save_avatar", @"row_external_hd",
    ]);

    SCITTSection(20, @"section_clean", @"wand.and.stars", ^{ return [UIColor systemPurpleColor]; }, @[
        @"row_ads", @"row_no_surveys", @"row_skip_suggested", @"row_hide_live",
        @"row_hide_tako", @"row_hide_tikbot", @"row_hide_pendants", @"row_hide_boards",
        @"row_hide_warnings", @"row_no_sensitive_mask", @"row_hide_search_history",
    ]);

    SCITTSection(30, @"section_watching", @"play.rectangle.fill", ^{ return [UIColor systemOrangeColor]; }, @[
        @"row_progress_bar", @"row_no_loop", @"row_speed", @"row_unmute", @"row_auto_advance", @"row_open_following",
        @"row_video_date", @"row_video_stats", @"row_budget_videos", @"row_budget_minutes",
    ]);

    SCITTSection(40, @"section_profiles", @"person.crop.circle.fill", ^{ return [UIColor systemIndigoColor]; }, @[
        @"row_exact_counts", @"row_video_count", @"row_sort_any", @"row_long_bio",
        @"row_profile_bg", @"row_visitors", @"row_accounts",
    ]);

    SCITTSection(50, @"section_comments", @"text.bubble.fill", ^{ return [UIColor systemTealColor]; }, @[
        @"row_comment_search", @"row_comment_translate", @"row_comment_clean_copy", @"row_comment_save_sticker",
        @"row_long_comments", @"row_disabled_comments",
    ]);

    SCITTSection(60, @"section_privacy", @"hand.raised.fill", ^{ return [UIColor systemBlueColor]; }, @[
        @"row_privacy_story", @"row_privacy_messages", @"row_privacy_profile",
        @"row_hide_online", @"row_hide_typing", @"row_read_alert",
        @"row_keep_recalled", @"row_confirm_delete", @"row_undo_delete",
    ]);

    SCITTSection(70, @"section_confirm", @"checkmark.shield.fill", ^{ return [UIColor systemGreenColor]; }, @[
        @"row_confirm_like", @"row_confirm_follow", @"row_confirm_comment_like", @"row_confirm_comment_dislike",
    ]);

    SCITTSection(80, @"section_general", @"gearshape.fill", ^{ return [UIColor systemGrayColor]; }, @[
        @"row_open_safari", @"row_oled_keyboard", @"row_lock", @"row_region", @"row_cache_auto", @"row_cache_clear",
    ]);

    SCITTSection(90, @"section_advanced", @"wrench.and.screwdriver.fill", ^{ return [UIColor systemGrayColor]; }, @[
        @"row_gesture", @"row_welcome", @"row_report",
    ]);
}

@end
