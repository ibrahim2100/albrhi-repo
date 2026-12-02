//
//  SCITTWatermark.x
//  Albrhi for TikTok
//
//  Answers TikTok's watermark question at the object that decides it.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import "SCITTWatermark.h"
#import "../../Prefs.h"
#import "../../Localization/SCILocalize.h"
#import "../../SCILog.h"
#import "../../TikTokHeaders.h"

/// The class that carries a post's watermark decision.
@interface AWEAwemeACLItem : NSObject
- (NSUInteger)watermarkType;
@end


static NSUInteger sciForced = 0;
static NSUInteger sciPermitted = 0;
static BOOL sciAttached = NO;

%group Watermark

%hook AWEAwemeACLItem

- (void)setWatermarkType:(NSUInteger)type {
    if (!SCIPrefEnabled(SCIPrefDownloadButton)) {
        %orig;
        return;
    }

    sciForced++;
    %orig(0);
}

- (NSUInteger)watermarkType {
    if (!SCIPrefEnabled(SCIPrefDownloadButton)) return %orig;

    sciForced++;

    return 0;
}

%end

%hook AWEAwemeModel

- (BOOL)preventDownload {
    if (!SCIPrefEnabled(SCIPrefDownloadButton)) return %orig;
    sciPermitted++;
    return NO;
}

- (BOOL)disableDownload {
    if (!SCIPrefEnabled(SCIPrefDownloadButton)) return %orig;
    sciPermitted++;
    return NO;
}

%end

%end

void SCITTInstallWatermarkHooks(void) {
    if (!NSClassFromString(@"AWEAwemeACLItem")) {
        SCILogV(@"watermark: AWEAwemeACLItem is not in this build");
        return;
    }

    %init(Watermark);
    sciAttached = YES;
}

NSString *SCITTWatermarkReport(void) {
    if (!sciAttached) return @"AWEAwemeACLItem is not in this build";
    if (!SCIPrefEnabled(SCIPrefDownloadButton)) return @"attached, download switched off";
    return [NSString stringWithFormat:@"attached — %lu cleared, %lu permitted",
            (unsigned long)sciForced, (unsigned long)sciPermitted];
}
