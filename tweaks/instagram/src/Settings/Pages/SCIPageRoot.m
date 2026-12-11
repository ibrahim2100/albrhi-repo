#import "../SCISettingsRegistry.h"
#import "../../Features/General/SCIUpdateChecker.h"
#import "../TweakSettings.h"
#import "../../Onboarding/SCIWhatsNewViewController.h"
#import "../SCIDiagnosticsViewController.h"
#import "../SCIBackup.h"
#import "../../InstagramHeaders.h"   // topMostController()
#import "../../SCIProject.h"

///
/// Root-level sections: the things that must be reachable without drilling in,
/// plus the debug page and the credits footer.
///

@interface SCIPageRoot : NSObject
@end

@implementation SCIPageRoot

+ (void)load {
    // The feature pages are listed above these, at order 300 (SCISettingsRegistry).

    // --- The app itself: general, help, about ---
    [SCISettingsRegistry registerRootSectionWithOrder:400 builder:^NSArray *{
        NSArray *general = @[
            @{
                @"header": SCILocalized(@"hdr_general_access"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"quick_access_title") subtitle:SCILocalized(@"quick_access_sub") defaultsKey:@"settings_shortcut" requiresRestart:YES],
                    [SCISetting switchCellWithTitle:SCILocalized(@"open_on_launch_title") subtitle:@"" defaultsKey:@"tweak_settings_app_launch"],
                    [SCISetting buttonCellWithTitle:SCILocalized(@"wn_show_again")
                                           subtitle:@""
                                               icon:[SCISymbol symbolWithName:@"sparkles" color:[UIColor systemPinkColor]]
                                             action:^{ [SCIWhatsNewViewController presentFromWindow:nil]; }]
                ]
            },
            @{
                @"header": SCILocalized(@"p_backup_hdr"),
                @"rows": @[
                    [SCISetting buttonCellWithTitle:SCILocalized(@"p_backup_export_t")
                                           subtitle:SCILocalized(@"p_backup_export_s")
                                               icon:[SCISymbol symbolWithName:@"square.and.arrow.up" color:[UIColor systemBlueColor]]
                                             action:^{ [SCIBackup exportFrom:topMostController()]; }],
                    [SCISetting buttonCellWithTitle:SCILocalized(@"p_backup_import_t")
                                           subtitle:SCILocalized(@"p_backup_import_s")
                                               icon:[SCISymbol symbolWithName:@"square.and.arrow.down" color:[UIColor systemBlueColor]]
                                             action:^{ [SCIBackup importFrom:topMostController()]; }]
                ]
            },
            @{
                @"header": SCILocalized(@"hdr_general_updates"),
                @"rows": @[
                    [SCISetting buttonCellWithTitle:SCILocalized(@"update_check_t")
                                       subtitle:SCILocalized(@"update_check_s")
                                           icon:[SCISymbol symbolWithName:@"arrow.triangle.2.circlepath" color:[UIColor systemGreenColor]]
                                         action:^{ [SCIUpdateChecker checkFromSettings:nil]; }],
                    [SCISetting switchCellWithTitle:SCILocalized(@"update_auto_t")
                                       subtitle:SCILocalized(@"update_auto_s")
                                    defaultsKey:@"update_check_enabled"]
                ]
            }
        ];

        NSArray *help = @[
            @{
                @"header": @"",
                @"rows": @[
                    [SCISetting navigationCellWithTitle:SCILocalized(@"diag_title")
                                               subtitle:SCILocalized(@"diag_sub")
                                                   icon:[SCISymbol symbolWithName:@"stethoscope" color:[UIColor systemTealColor]]
                                         viewController:[[SCIDiagnosticsViewController alloc] init]]
                ],
                @"footer": SCILocalized(@"diag_beta_footer")
            },
            @{
                @"header": SCILocalized(@"p_hdr_debug"),
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_verbose_t") subtitle:SCILocalized(@"p_verbose_s") defaultsKey:@"verbose_logging"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_dbg_safemode_t") subtitle:SCILocalized(@"p_dbg_safemode_s") defaultsKey:@"disable_safe_mode"],
                    [SCISetting buttonCellWithTitle:SCILocalized(@"reset_first_run_title")
                                           subtitle:@""
                                               icon:nil
                                             action:^{
                        [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"albrhi_last_seen_version"];
                        [[NSUserDefaults standardUserDefaults] removeObjectForKey:@"SCInstaFirstRun"];
                        [SCIUtils showRestartConfirmation];
                    }]
                ]
            },
            @{
                @"header": @"FLEX",
                @"rows": @[
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_dbg_flexgesture_t") subtitle:SCILocalized(@"p_dbg_flexgesture_s") defaultsKey:@"flex_instagram"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_dbg_flexlaunch_t") subtitle:SCILocalized(@"p_dbg_flexlaunch_s") defaultsKey:@"flex_app_launch"],
                    [SCISetting switchCellWithTitle:SCILocalized(@"p_dbg_flexfocus_t") subtitle:SCILocalized(@"p_dbg_flexfocus_s") defaultsKey:@"flex_app_start"]
                ]
            }
        ];

        NSArray *connect = @[@{
            @"header": SCILocalized(@"section_connect"),
            @"rows": @[
                [SCISetting linkCellWithTitle:SCILocalized(@"social_instagram_title")
                                     subtitle:@"@Ib.11p"
                                         icon:[SCISymbol symbolWithName:@"camera.circle.fill" color:[UIColor systemPurpleColor] size:20.0]
                                          url:@"https://instagram.com/Ib.11p"],
                [SCISetting linkCellWithTitle:SCILocalized(@"social_snapchat_title")
                                     subtitle:@"@Ib.1p"
                                         icon:[SCISymbol symbolWithName:@"bolt.circle.fill" color:[UIColor systemYellowColor] size:20.0]
                                          url:@"https://snapchat.com/add/Ib.1p"],
                [SCISetting linkCellWithTitle:SCILocalized(@"social_telegram_title")
                                     subtitle:@"@Ib11p"
                                         icon:[SCISymbol symbolWithName:@"paperplane.circle.fill" color:[UIColor systemBlueColor] size:20.0]
                                          url:@"https://t.me/Ib11p"]
            ],
            @"footer": SCILocalized(@"social_open_sub")
        }];
        NSArray *credits = @[@{
            @"header": SCILocalized(@"credits_title"),
            @"rows": @[
                [SCISetting linkCellWithTitle:SCILocalized(@"developer_title")
                                     subtitle:@"Ibrahim Ismail AL-Rahn"
                                         icon:[SCISymbol symbolWithName:@"person.crop.circle.fill" color:[SCIUtils SCIColor_Primary] size:20.0]
                                          url:SCIRepoURL],
                [SCISetting linkCellWithTitle:SCILocalized(@"credits_title")
                                     subtitle:SCILocalized(@"credits_sub")
                                         icon:[SCISymbol symbolWithName:@"heart.text.square.fill" color:[UIColor systemPinkColor] size:20.0]
                                          url:@"https://github.com/SoCuul/SCInsta"],
                [SCISetting linkCellWithTitle:SCILocalized(@"view_repo_title")
                                     subtitle:SCILocalized(@"view_repo_sub")
                                         icon:[SCISymbol symbolWithName:@"chevron.left.forwardslash.chevron.right" color:[SCIUtils SCIColor_Primary] size:20.0]
                                          url:SCIRepoURL]
            ],
            @"footer": [NSString stringWithFormat:@"Albrhi %@ · BETA  ·  by Ibrahim Ismail AL-Rahn\nBegan from SCInsta by SoCuul — GPLv3\n\nInstagram v%@",
                        SCIVersionString, [SCIUtils IGVersionString]]
        }];
        return @[@{
            @"header": SCILocalized(@"root_app"),
            @"rows": @[
                [SCISetting navigationCellWithTitle:SCILocalized(@"page_general")
                                           subtitle:SCILocalized(@"sum_general")
                                               icon:[SCISymbol symbolWithName:@"gearshape.fill" color:[UIColor systemGrayColor]]
                                        navSections:general],
                [SCISetting navigationCellWithTitle:SCILocalized(@"page_help")
                                           subtitle:SCILocalized(@"sum_help")
                                               icon:[SCISymbol symbolWithName:@"stethoscope" color:[UIColor systemTealColor]]
                                        navSections:help],
                [SCISetting navigationCellWithTitle:SCILocalized(@"about_row_title")
                                           subtitle:SCILocalized(@"about_row_sub")
                                               icon:[SCISymbol symbolWithName:@"info.circle.fill" color:[SCIUtils SCIColor_Primary]]
                                        navSections:[connect arrayByAddingObjectsFromArray:credits]]
            ]
        }];
    }];
}

@end
