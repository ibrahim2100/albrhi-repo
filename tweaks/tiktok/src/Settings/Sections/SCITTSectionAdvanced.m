//
//  SCITTSectionAdvanced.m
//  Albrhi for TikTok
//
//  Settings: advanced switches.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "../SCITTStatus.h"
#import "../SCITTReport.h"
#import "../SCITTBadge.h"
#import "../../UI/SCITTWelcome.h"
#import "../../Tweak.h"
#import "../../Prefs.h"
#import "../../Localization/SCILocalize.h"
#import <objc/runtime.h>
#import "../SCITTSectionRegistry.h"

@interface SCITTSectionAdvanced : NSObject
@end

@implementation SCITTSectionAdvanced

+ (void)load {
    SCITTRegisterSection(70, ^NSDictionary *{
        return @{
            kSCISectionIcon: @"wrench.and.screwdriver.fill",
            kSCISectionColor: [UIColor systemGrayColor],
            kSCISectionTitle: SCILocalized(@"section_advanced"),
            kSCISectionRows: @[
                @{
                    kSCIRowKind: kSCIKindSwitch,
                    kSCIRowPref: SCIPrefGestureOpen,
                    kSCIRowTitle: SCILocalized(@"row_gesture"),
                    kSCIRowNote: SCILocalized(@"row_gesture_note"),
                    kSCIRowIcon: @"hand.tap.fill",
                    kSCIRowColor: [UIColor systemGrayColor],
                },
                @{
                    kSCIRowKind: kSCIKindLink,
                    kSCIRowDestination: kSCIDestinationWelcome,
                    kSCIRowTitle: SCILocalized(@"row_welcome"),
                    kSCIRowNote: SCILocalized(@"row_welcome_note"),
                    kSCIRowIcon: @"sparkles",
                    kSCIRowColor: SCIAccent(),
                },
                @{
                    kSCIRowKind: kSCIKindLink,
                    kSCIRowDestination: kSCIDestinationReport,
                    kSCIRowTitle: SCILocalized(@"row_report"),
                    kSCIRowNote: SCILocalized(@"row_report_note"),
                    kSCIRowIcon: @"stethoscope",
                    kSCIRowColor: [UIColor systemGrayColor],
                },
            ],
        };
    });
}

@end
