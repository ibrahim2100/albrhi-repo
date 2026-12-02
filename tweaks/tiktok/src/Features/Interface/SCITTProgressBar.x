//
//  SCITTProgressBar.x
//  Albrhi for TikTok
//
//  Keeps the playback progress bar on screen.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import "SCITTProgressBar.h"
#import "../../Prefs.h"
#import "../../SCILog.h"

@interface AWEFeedPlayerBottomProgressBar : UIView
@end

static BOOL sciAttached = NO;
static NSUInteger sciKeptVisible = 0;

%group ProgressBar

%hook AWEFeedPlayerBottomProgressBar

- (void)setHidden:(BOOL)hidden {
    if (!SCIPrefEnabled(SCIPrefProgressBar)) {
        %orig;
        return;
    }

    %orig(NO);
    sciKeptVisible++;
}

- (void)setAlpha:(CGFloat)alpha {
    if (!SCIPrefEnabled(SCIPrefProgressBar)) {
        %orig;
        return;
    }

    %orig(alpha <= 0.01 ? 1.0 : alpha);
}

%end

%end

void SCITTInstallProgressBar(void) {
    if (!NSClassFromString(@"AWEFeedPlayerBottomProgressBar")) {
        SCILogV(@"progress bar: AWEFeedPlayerBottomProgressBar is not in this build");
        return;
    }

    %init(ProgressBar);
    sciAttached = YES;
    SCILogV(@"progress bar: attached");
}

NSString *SCITTProgressBarReport(void) {
    if (!sciAttached) return @"AWEFeedPlayerBottomProgressBar is not in this build";
    if (!SCIPrefEnabled(SCIPrefProgressBar)) return @"attached, switched off";
    return [NSString stringWithFormat:@"attached — %lu kept visible",
            (unsigned long)sciKeptVisible];
}
