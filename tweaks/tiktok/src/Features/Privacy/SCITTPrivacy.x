//
//  SCITTPrivacy.x
//  Albrhi for TikTok
//
//  Withholds the three reports that tell TikTok's servers what was seen.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <objc/runtime.h>
#import <string.h>
#import "SCITTPrivacy.h"
#import "../../Prefs.h"
#import "../../SCILog.h"
#import "../../Diagnostics/SCITTDiagnostics.h"

@interface TTKStoryNetworkService : NSObject
@end

@interface AWEIMMessageReadComponent : NSObject
@end

@interface TTKProfileViewsVisitor : NSObject
@end


/// The story report is a class method of the network service, and it was hooked on the wrong class for as long as this file existed.
%group PrivacyStory
%hook TTKStoryNetworkService

+ (void)reportStoryViewedWithStoryID:(id)storyID uid:(id)uid completion:(id)completion {
    if (!SCIPrefEnabled(SCIPrefPrivacyStory)) {
        %orig;
        return;
    }
    [SCITTDiagnostics recordPrivacyAnswer:@"story view report withheld"];
}

+ (void)reportStoryViewedWithStoryID:(id)storyID uid:(id)uid unlocked:(id)unlocked completion:(id)completion {
    if (!SCIPrefEnabled(SCIPrefPrivacyStory)) {
        %orig;
        return;
    }
    [SCITTDiagnostics recordPrivacyAnswer:@"story view report withheld"];
}

%end
%end

%group PrivacyMessages
%hook AWEIMMessageReadComponent

- (void)p_markReadSyncToServerWithMessage:(id)message {
    if (!SCIPrefEnabled(SCIPrefPrivacyMessages)) {
        %orig;
        return;
    }
    [SCITTDiagnostics recordPrivacyAnswer:@"message read-sync withheld"];
}

%end
%end

%group PrivacyProfile
%hook TTKProfileViewsVisitor

- (void)reportProfileView {
    if (!SCIPrefEnabled(SCIPrefPrivacyProfile)) {
        %orig;
        return;
    }
    [SCITTDiagnostics recordPrivacyAnswer:@"profile view withheld"];
}

- (BOOL)p_shouldReportProfileView {
    if (!SCIPrefEnabled(SCIPrefPrivacyProfile)) return %orig;
    [SCITTDiagnostics recordPrivacyAnswer:@"profile view withheld"];
    return NO;
}

- (void)visit:(id)profile {
    if (!SCIPrefEnabled(SCIPrefPrivacyProfile)) {
        %orig;
        return;
    }
    [SCITTDiagnostics recordPrivacyAnswer:@"profile view withheld"];
}

- (BOOL)p_shouldReportHasVeiwedProfileForUser:(id)user {
    if (!SCIPrefEnabled(SCIPrefPrivacyProfile)) return %orig;
    [SCITTDiagnostics recordPrivacyAnswer:@"profile view withheld"];
    return NO;
}

%end
%end


static BOOL SCITTPrivacyHas(Class cls, BOOL meta, const char *selector, const char *encoding) {
    if (!cls) return NO;
    Method method = meta ? class_getClassMethod(cls, sel_registerName(selector))
                         : class_getInstanceMethod(cls, sel_registerName(selector));
    const char *types = method ? method_getTypeEncoding(method) : NULL;
    return types && strcmp(types, encoding) == 0;
}

void SCITTInstallPrivacy(void) {
    Class story = NSClassFromString(@"TTKStoryNetworkService");
    if (SCITTPrivacyHas(story, YES, "reportStoryViewedWithStoryID:uid:completion:", "v40@0:8@16@24@?32") &&
        SCITTPrivacyHas(story, YES, "reportStoryViewedWithStoryID:uid:unlocked:completion:", "v48@0:8@16@24@32@?40")) {
        %init(PrivacyStory);
        SCILogV(@"privacy: story report attached");
    } else {
        SCILogV(@"privacy: story report selectors absent or differently typed -- not attached");
    }

    Class message = NSClassFromString(@"AWEIMMessageReadComponent");
    if (SCITTPrivacyHas(message, NO, "p_markReadSyncToServerWithMessage:", "v24@0:8@16")) {
        %init(PrivacyMessages);
        SCILogV(@"privacy: message read-sync attached");
    } else {
        SCILogV(@"privacy: message read-sync selector absent or differently typed -- not attached");
    }

    Class visitor = NSClassFromString(@"TTKProfileViewsVisitor");
    if (SCITTPrivacyHas(visitor, NO, "reportProfileView", "v16@0:8") &&
        SCITTPrivacyHas(visitor, NO, "p_shouldReportProfileView", "B16@0:8") &&
        SCITTPrivacyHas(visitor, NO, "visit:", "v24@0:8@16") &&
        SCITTPrivacyHas(visitor, NO, "p_shouldReportHasVeiwedProfileForUser:", "B24@0:8@16")) {
        %init(PrivacyProfile);
        SCILogV(@"privacy: profile view attached");
    } else {
        SCILogV(@"privacy: profile-view selectors absent or differently typed -- not attached");
    }
}
