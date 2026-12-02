//
//  SCITTProfileBackground.x
//  Albrhi for TikTok
//
//  Enables TikTok's profile-background editor.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "SCITTProfileBackground.h"
#import "../../Prefs.h"
#import "../../SCILog.h"
#import "Runtime/SCITTInstallLog.h"
#import "Runtime/SCITTRuntime.h"

@interface TTKProfileBaseComponentModel : NSObject
- (void)setBizData:(id)bizData;
@end

static NSString *sciPBGState = nil;
static NSUInteger sciPBGAllowAnswered = 0, sciPBGComponentSupplied = 0, sciPBGEditorResolves = 0;

/// How many editor snapshot resolves are on this thread's stack.
static _Thread_local NSUInteger sciPBGEditorDepth = 0;

%group SCITTProfileBgFlag
%hook TTKABTest
+ (long long)profileBgInAllowList {
    if (!SCIPrefEnabled(SCIPrefProfileBackground)) return %orig;
    sciPBGAllowAnswered++;
    return 1;
}
%end
%end

%group SCITTProfileBgEditor
%hook TIKTOKProfileEditMainViewController
- (void)p_resolveProfileBackgroundSnapshot {
    sciPBGEditorResolves++;
    sciPBGEditorDepth++;
    %orig;
    sciPBGEditorDepth--;
}
%end
%end

%group SCITTProfileBgComponent
%hook TTKProfileComponentResponseModel
- (id)profileBackground {
    id real = %orig;
    if (real || sciPBGEditorDepth == 0 || !SCIPrefEnabled(SCIPrefProfileBackground)) return real;

    Class componentClass = NSClassFromString(@"TTKProfileBaseComponentModel");
    id stand = [[componentClass alloc] init];
    if (!stand) return real;
    // An empty dictionary, not nil: the component exists and carries no background of its own yet.
    [stand setBizData:@{}];
    sciPBGComponentSupplied++;
    return stand;
}
%end
%end

NSString *SCITTProfileBackgroundReport(void) {
    return [NSString stringWithFormat:@"%@; switch %@; allow-list answered: %lu; editor opened: %lu; stand-in component given: %lu",
            sciPBGState ?: @"not installed",
            SCIPrefEnabled(SCIPrefProfileBackground) ? @"on" : @"off",
            (unsigned long)sciPBGAllowAnswered, (unsigned long)sciPBGEditorResolves, (unsigned long)sciPBGComponentSupplied];
}

void SCITTInstallProfileBackground(void) {
    SCITTInstallLog *log = [[SCITTInstallLog alloc] init];

    if ([log record:SCITTMethodIs(NSClassFromString(@"TTKABTest"), YES, "profileBgInAllowList", "q16@0:8") installed:@"+TTKABTest profileBgInAllowList" skipped:@"+TTKABTest profileBgInAllowList"]) {
        %init(SCITTProfileBgFlag);
    }

    if ([log record:SCITTMethodIs(NSClassFromString(@"TIKTOKProfileEditMainViewController"), NO, "p_resolveProfileBackgroundSnapshot", "v16@0:8") installed:@"-p_resolveProfileBackgroundSnapshot" skipped:@"TIKTOKProfileEditMainViewController -p_resolveProfileBackgroundSnapshot"]) {
        %init(SCITTProfileBgEditor);
    }

    Class component = NSClassFromString(@"TTKProfileBaseComponentModel");
    if ([log record:SCITTMethodIs(NSClassFromString(@"TTKProfileComponentResponseModel"), NO, "profileBackground", "@16@0:8")
        && SCITTMethodIs(component, NO, "setBizData:", "v24@0:8@16") installed:@"-profileBackground (stand-in)" skipped:@"TTKProfileComponentResponseModel -profileBackground"]) {
        %init(SCITTProfileBgComponent);
    }

    sciPBGState = log.summary;
    SCILogV(@"[ProfileBackground] %@", sciPBGState);
}
