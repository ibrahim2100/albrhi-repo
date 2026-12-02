//
//  SCITTRegion.x
//  Albrhi for TikTok
//
//  The country TikTok believes the phone is in, chosen by the person.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "SCITTRegion.h"
#import "SCITTRegionTable.h"
#import "../../Prefs.h"
#import "../../SCILog.h"
#import "Runtime/SCITTInstallLog.h"
#import "Runtime/SCITTRuntime.h"

static NSUInteger sciRegionAnswered = 0;
static NSString *sciRegionState = nil;

static NSDictionary *SCITTChosenRegion(void) {
    if (!SCIPanelAllowsThisApp()) return nil;
    NSString *code = [[NSUserDefaults standardUserDefaults] stringForKey:SCIPrefRegionCode];
    return code.length ? SCITTRegionFind(code) : nil;
}

static NSString *SCITTRegionCodeLower(void)  { NSDictionary *r = SCITTChosenRegion(); if (r) sciRegionAnswered++; return [r[@"code"] lowercaseString]; }
static NSString *SCITTRegionCodeUpper(void)  { NSDictionary *r = SCITTChosenRegion(); if (r) sciRegionAnswered++; return [r[@"code"] uppercaseString]; }
static NSString *SCITTRegionMCCMNC(void)     { NSDictionary *r = SCITTChosenRegion(); if (!r) return nil; sciRegionAnswered++; return [r[@"mcc"] stringByAppendingString:r[@"mnc"]]; }
static NSString *SCITTRegionMCC(void)        { NSDictionary *r = SCITTChosenRegion(); if (r) sciRegionAnswered++; return r[@"mcc"]; }
static NSString *SCITTRegionMNC(void)        { NSDictionary *r = SCITTChosenRegion(); if (r) sciRegionAnswered++; return r[@"mnc"]; }

%group SCITTRegionStoreService
%hook TTKStoreRegionService
- (id)storeRegion {
    NSString *mine = SCITTRegionCodeLower();
    if (!mine) return %orig;
    return mine;
}
- (id)getStoreRegion {
    NSString *mine = SCITTRegionCodeLower();
    if (!mine) return %orig;
    return mine;
}
%end
%end

%group SCITTRegionManagerGroup
%hook TIKTOKRegionManager
+ (id)region {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
+ (id)systemRegion {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
+ (id)storeRegion {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
+ (id)currentRegionV2 {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
+ (id)localRegion {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
+ (id)carrierRegion {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
+ (id)mccmnc {
    NSString *mine = SCITTRegionMCCMNC();
    if (!mine) return %orig;
    return mine;
}
%end
%end

%group SCITTRegionCache
%hook ATSRegionCacheManager
- (id)getRegion {
    NSString *mine = SCITTRegionCodeLower();
    if (!mine) return %orig;
    return mine;
}
- (id)region {
    NSString *mine = SCITTRegionCodeLower();
    if (!mine) return %orig;
    return mine;
}
- (id)storeRegionFromCache {
    NSString *mine = SCITTRegionCodeLower();
    if (!mine) return %orig;
    return mine;
}
%end
%end

%group SCITTRegionModelGroup
%hook TTKStoreRegionModel
- (id)storeRegion {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
%end
%end

%group SCITTRegionInstallID
%hook TTInstallIDManager
- (id)currentAppRegion {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
%end
%end

%group SCITTRegionInstallConfig
%hook BDInstallGlobalConfig
- (id)currentAppRegion {
    NSString *mine = SCITTRegionCodeUpper();
    if (!mine) return %orig;
    return mine;
}
%end
%end

%group SCITTRegionCarrier
%hook CTCarrier
- (id)isoCountryCode {
    NSString *mine = SCITTRegionCodeLower();
    if (!mine) return %orig;
    return mine;
}
- (id)mobileCountryCode {
    NSString *mine = SCITTRegionMCC();
    if (!mine) return %orig;
    return mine;
}
- (id)mobileNetworkCode {
    NSString *mine = SCITTRegionMNC();
    if (!mine) return %orig;
    return mine;
}
%end
%end

NSString *SCITTRegionReport(void) {
    NSDictionary *chosen = SCITTChosenRegion();
    return [NSString stringWithFormat:@"%@; chosen: %@; answered with it: %lu",
            sciRegionState ?: @"not installed", chosen ? chosen[@"code"] : @"real (nothing rewritten)", (unsigned long)sciRegionAnswered];
}

void SCITTInstallRegion(void) {
    SCITTInstallLog *log = [[SCITTInstallLog alloc] init];
    const char *obj = "@16@0:8";

    Class service = NSClassFromString(@"TTKStoreRegionService");
    if ([log record:SCITTMethodIs(service, NO, "storeRegion", obj) && SCITTMethodIs(service, NO, "getStoreRegion", obj) installed:@"TTKStoreRegionService" skipped:@"TTKStoreRegionService"]) {
        %init(SCITTRegionStoreService);
    }

    Class manager = NSClassFromString(@"TIKTOKRegionManager");
    BOOL managerOK = manager != nil;
    const char *managerSelectors[] = { "region", "systemRegion", "storeRegion", "currentRegionV2", "localRegion", "carrierRegion", "mccmnc" };
    for (size_t i = 0; i < sizeof(managerSelectors) / sizeof(managerSelectors[0]); i++) managerOK = managerOK && SCITTMethodIs(manager, YES, managerSelectors[i], obj);
    if ([log record:managerOK installed:@"TIKTOKRegionManager" skipped:@"TIKTOKRegionManager"]) {
        %init(SCITTRegionManagerGroup);
    }

    Class cache = NSClassFromString(@"ATSRegionCacheManager");
    if ([log record:SCITTMethodIs(cache, NO, "getRegion", obj) && SCITTMethodIs(cache, NO, "region", obj) && SCITTMethodIs(cache, NO, "storeRegionFromCache", obj) installed:@"ATSRegionCacheManager" skipped:@"ATSRegionCacheManager"]) {
        %init(SCITTRegionCache);
    }

    if ([log record:SCITTMethodIs(NSClassFromString(@"TTKStoreRegionModel"), NO, "storeRegion", obj) installed:@"TTKStoreRegionModel" skipped:@"TTKStoreRegionModel"]) {
        %init(SCITTRegionModelGroup);
    }

    if ([log record:SCITTMethodIs(NSClassFromString(@"TTInstallIDManager"), NO, "currentAppRegion", obj) installed:@"TTInstallIDManager" skipped:@"TTInstallIDManager"]) {
        %init(SCITTRegionInstallID);
    }

    if ([log record:SCITTMethodIs(NSClassFromString(@"BDInstallGlobalConfig"), NO, "currentAppRegion", obj) installed:@"BDInstallGlobalConfig" skipped:@"BDInstallGlobalConfig"]) {
        %init(SCITTRegionInstallConfig);
    }

    Class carrier = NSClassFromString(@"CTCarrier");
    if ([log record:SCITTMethodIs(carrier, NO, "isoCountryCode", obj) && SCITTMethodIs(carrier, NO, "mobileCountryCode", obj) && SCITTMethodIs(carrier, NO, "mobileNetworkCode", obj) installed:@"CTCarrier" skipped:@"CTCarrier"]) {
        %init(SCITTRegionCarrier);
    }

    sciRegionState = log.summary;
    SCILogV(@"[Region] %@", sciRegionState);
}
