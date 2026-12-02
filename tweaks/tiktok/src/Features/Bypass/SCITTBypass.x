//
//  SCITTBypass.x
//  Albrhi for TikTok
//
//  Answers the jailbreak questions TikTok and its SDKs ask.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "SCITTBypass.h"
#import "../../Prefs.h"
#import "../../SCILog.h"
#import "../../Diagnostics/SCITTDiagnostics.h"

@interface TTAdSplashDeviceHelper : NSObject
@end

@interface GULAppEnvironmentUtil : NSObject
@end

@interface FBSDKAppEventsUtility : NSObject
@end

@interface AWEAPMManager : NSObject
@end

@interface AWESecurity : NSObject
- (void)resetCollectMode;
@end

@interface AppsFlyerUtils : NSObject
@end

@interface IESLiveDeviceInfo : NSObject
@end

@interface TTInstallUtil : NSObject
@end


@interface IOSSecuritySuite : NSObject
@end

/// There is no switch for this any more (0.29.0, the owner's decision).
static inline BOOL SCITTBypassOn(void) {
    return SCIPanelAllowsThisApp();
}

%group Bypass

%hook TTAdSplashDeviceHelper

+ (BOOL)isJailBroken {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"isJailBroken"];
    return NO;
}

%end


%hook GULAppEnvironmentUtil

+ (BOOL)isFromAppStore {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"isFromAppStore"];
    return YES;
}

+ (BOOL)isAppStoreReceiptSandbox {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"isAppStoreReceiptSandbox"];
    return NO;
}

+ (BOOL)isAppExtension {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"isAppExtension"];
    return YES;
}

%end


%hook FBSDKAppEventsUtility

- (BOOL)isDebugBuild {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"isDebugBuild"];
    return NO;
}

%end


// TikTok's own signing-info check, answered as a plain App Store install.
%hook AWEAPMManager

+ (id)signInfo {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"signInfo"];
    return @"AppStore";
}

%end


%hook AWESecurity

- (void)resetCollectMode {
    if (!SCITTBypassOn()) {
        %orig;
        return;
    }
    [SCITTDiagnostics recordBypassAnswer:@"resetCollectMode"];
}

%end


%hook AppsFlyerUtils

+ (BOOL)isJailbrokenWithSkipAdvancedJailbreakValidation:(BOOL)skip {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"AppsFlyer isJailbroken"];
    return NO;
}

%end


%hook IESLiveDeviceInfo

+ (BOOL)isJailBroken {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"IESLiveDeviceInfo isJailBroken"];
    return NO;
}

%end


%hook TTInstallUtil

+ (BOOL)isJailBroken {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"TTInstallUtil isJailBroken"];
    return NO;
}

%end


%hook BDADeviceHelper

+ (BOOL)isJailBroken {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"BDADeviceHelper isJailBroken"];
    return NO;
}

%end




%hook NSBundle

- (NSString *)pathForResource:(NSString *)name ofType:(NSString *)extension {
    if ([extension isEqualToString:@"mobileprovision"] && SCITTBypassOn()) {
        [SCITTDiagnostics recordBypassAnswer:@"mobileprovision lookup"];
        return nil;
    }
    return %orig;
}

%end

%end


%group BypassWide

%hook IOSSecuritySuite

+ (BOOL)amIJailbroken {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"IOSSecuritySuite amIJailbroken"];
    return NO;
}

%end

%hook NSObject

- (BOOL)jailbroken {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"NSObject jailbroken"];
    return NO;
}

%end

%end

%group BypassUIDevice
%hook UIDevice

- (BOOL)btd_isJailBroken {
    if (!SCITTBypassOn()) return %orig;
    [SCITTDiagnostics recordBypassAnswer:@"btd_isJailBroken"];
    return NO;
}

%end
%end

void SCITTInstallBypass(void) {
    %init(Bypass);
    %init(BypassWide);

    NSMutableArray *absent = [NSMutableArray array];
    if (class_getInstanceMethod([UIDevice class], sel_registerName("btd_isJailBroken"))) {
        %init(BypassUIDevice);
    } else {
        [absent addObject:@"-[UIDevice btd_isJailBroken]"];
    }
    SCILogV(@"bypass hooks attached; not attached, selector not in this process: %@",
            absent.count ? [absent componentsJoinedByString:@", "] : @"none");
}
