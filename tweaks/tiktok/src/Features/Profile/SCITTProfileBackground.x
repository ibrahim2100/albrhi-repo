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

@interface TTKProfileBaseComponentModel : NSObject
- (void)setBizData:(id)bizData;
@end

static NSString *sciPBGState = nil;
static NSUInteger sciPBGAllowAnswered = 0, sciPBGComponentSupplied = 0, sciPBGEditorResolves = 0;

/// How many editor snapshot resolves are on this thread's stack.
static _Thread_local NSUInteger sciPBGEditorDepth = 0;

static BOOL SCITTPBGHas(Class cls, BOOL meta, const char *selector, const char *encoding) {
    if (!cls) return NO;
    Method method = class_getInstanceMethod(meta ? object_getClass(cls) : cls, sel_registerName(selector));
    const char *types = method ? method_getTypeEncoding(method) : NULL;
    return types && strcmp(types, encoding) == 0;
}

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
    NSMutableArray<NSString *> *installed = [NSMutableArray array];
    NSMutableArray<NSString *> *skipped = [NSMutableArray array];

    if (SCITTPBGHas(NSClassFromString(@"TTKABTest"), YES, "profileBgInAllowList", "q16@0:8")) {
        %init(SCITTProfileBgFlag);
        [installed addObject:@"+TTKABTest profileBgInAllowList"];
    } else {
        [skipped addObject:@"+TTKABTest profileBgInAllowList"];
    }

    if (SCITTPBGHas(NSClassFromString(@"TIKTOKProfileEditMainViewController"), NO, "p_resolveProfileBackgroundSnapshot", "v16@0:8")) {
        %init(SCITTProfileBgEditor);
        [installed addObject:@"-p_resolveProfileBackgroundSnapshot"];
    } else {
        [skipped addObject:@"TIKTOKProfileEditMainViewController -p_resolveProfileBackgroundSnapshot"];
    }

    Class component = NSClassFromString(@"TTKProfileBaseComponentModel");
    if (SCITTPBGHas(NSClassFromString(@"TTKProfileComponentResponseModel"), NO, "profileBackground", "@16@0:8")
        && SCITTPBGHas(component, NO, "setBizData:", "v24@0:8@16")) {
        %init(SCITTProfileBgComponent);
        [installed addObject:@"-profileBackground (stand-in)"];
    } else {
        [skipped addObject:@"TTKProfileComponentResponseModel -profileBackground"];
    }

    sciPBGState = [NSString stringWithFormat:@"%@%@",
        installed.count ? [@"installed: " stringByAppendingString:[installed componentsJoinedByString:@", "]] : @"nothing installed",
        skipped.count ? [NSString stringWithFormat:@" — skipped: %@", [skipped componentsJoinedByString:@"; "]] : @""];
    SCILogV(@"[ProfileBackground] %@", sciPBGState);
}
