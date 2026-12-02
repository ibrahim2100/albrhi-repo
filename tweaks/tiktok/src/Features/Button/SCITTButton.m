//
//  SCITTButton.m
//  Albrhi for TikTok
//
//  Installs the feed button and its date, and reports on them.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import "SCITTButton.h"
#import "SCITTButtonInternal.h"

void SCITTInstallButton(void) {
    SCITTAuthorRowInstall();
    SCITTRailInstall();
}

NSString *SCITTButtonReport(void) {
    return [NSString stringWithFormat:@"%@ | %@", SCITTRailReport(), SCITTButtonDesignReport()];
}
