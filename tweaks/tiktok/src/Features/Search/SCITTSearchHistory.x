//
//  SCITTSearchHistory.x
//  Albrhi for TikTok
//
//  Hides the search history without forbidding or erasing it.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "SCITTSearchHistory.h"
#import "../../Prefs.h"
#import "../../SCILog.h"

static NSString *sciSearchState = nil;
static NSUInteger sciSearchReads = 0;

static BOOL SCITTSearchHas(Class cls, const char *selector, const char *encoding) {
    if (!cls) return NO;
    Method method = class_getInstanceMethod(cls, sel_registerName(selector));
    const char *types = method ? method_getTypeEncoding(method) : NULL;
    return types && strcmp(types, encoding) == 0;
}

%group SCITTSearchHistoryGroup
%hook TTKSearchHistoryManager

- (id)fetchHistoriesWordsWithKey:(id)key {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoriesWordsWithKey:(id)key filterType:(unsigned long long)filter {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoriesWordsWithKey:(id)key historyType:(long long)type {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryWordsForKey:(id)key {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryWordsForKey:(id)key historyType:(long long)type {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryWordsForKey:(id)key historyType:(long long)type maxCount:(long long)count {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryWordsForKey:(id)key historyType:(long long)type rootEnterFromType:(long long)root {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryWordsForKey:(id)key historyType:(long long)type rootEnterFromType:(long long)root maxCount:(long long)count {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryWordsForKey:(id)key maxCount:(long long)count {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryWordsForKey:(id)key maxCount:(long long)count filterType:(unsigned long long)filter {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryTimerForKey:(id)key maxCount:(long long)count {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchHistoryTimerForKey:(id)key maxCount:(long long)count filterType:(unsigned long long)filter {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchMultipleHistoriesWordsWithKey:(id)key filterType:(unsigned long long)filter {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)fetchMultipleHistoriesWordsWithKey:(id)key filterType:(unsigned long long)filter maxCount:(long long)count {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

%end
%end

// The shop search keeps its own history, behind its own manager.
%group SCITTSearchHistoryShop
%hook TTKECSearchHistoryManager

- (id)getHistoryKeywordsWithRootEnterFromType:(long long)root enableShowCount:(BOOL)show {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

- (id)getHistoryKeywordsWithRootEnterFromType:(long long)root enableShowCount:(BOOL)show showMaxCount:(long long)max {
    if (!SCIPrefEnabled(SCIPrefHideSearchHistory)) return %orig;
    sciSearchReads++;
    return [NSMutableArray array];
}

%end
%end

NSString *SCITTSearchHistoryReport(void) {
    return [NSString stringWithFormat:@"%@; reads answered with nothing %lu",
        sciSearchState ?: @"not installed", (unsigned long)sciSearchReads];
}

void SCITTInstallSearchHistory(void) {
    NSMutableArray<NSString *> *installed = [NSMutableArray array];
    NSMutableArray<NSString *> *skipped = [NSMutableArray array];

    static const struct { const char *selector; const char *encoding; } kReads[] = {
        {"fetchHistoriesWordsWithKey:", "@24@0:8@16"},
        {"fetchHistoriesWordsWithKey:filterType:", "@32@0:8@16Q24"},
        {"fetchHistoriesWordsWithKey:historyType:", "@32@0:8@16q24"},
        {"fetchHistoryWordsForKey:", "@24@0:8@16"},
        {"fetchHistoryWordsForKey:historyType:", "@32@0:8@16q24"},
        {"fetchHistoryWordsForKey:historyType:maxCount:", "@40@0:8@16q24q32"},
        {"fetchHistoryWordsForKey:historyType:rootEnterFromType:", "@40@0:8@16q24q32"},
        {"fetchHistoryWordsForKey:historyType:rootEnterFromType:maxCount:", "@48@0:8@16q24q32q40"},
        {"fetchHistoryWordsForKey:maxCount:", "@32@0:8@16q24"},
        {"fetchHistoryWordsForKey:maxCount:filterType:", "@40@0:8@16q24Q32"},
        {"fetchHistoryTimerForKey:maxCount:", "@32@0:8@16q24"},
        {"fetchHistoryTimerForKey:maxCount:filterType:", "@40@0:8@16q24Q32"},
        {"fetchMultipleHistoriesWordsWithKey:filterType:", "@32@0:8@16Q24"},
        {"fetchMultipleHistoriesWordsWithKey:filterType:maxCount:", "@40@0:8@16Q24q32"},
    };
    Class manager = NSClassFromString(@"TTKSearchHistoryManager");
    BOOL all = manager != Nil;
    NSString *missing = nil;
    for (size_t i = 0; all && i < sizeof(kReads) / sizeof(kReads[0]); i++) {
        if (!SCITTSearchHas(manager, kReads[i].selector, kReads[i].encoding)) {
            all = NO;
            missing = [NSString stringWithUTF8String:kReads[i].selector];
        }
    }
    if (all) {
        %init(SCITTSearchHistoryGroup);
        [installed addObject:@"search history"];
    } else {
        [skipped addObject:[NSString stringWithFormat:@"TTKSearchHistoryManager (%@)", missing ?: @"class absent"]];
    }

    Class shop = NSClassFromString(@"TTKECSearchHistoryManager");
    if (SCITTSearchHas(shop, "getHistoryKeywordsWithRootEnterFromType:enableShowCount:", "@28@0:8q16B24")
        && SCITTSearchHas(shop, "getHistoryKeywordsWithRootEnterFromType:enableShowCount:showMaxCount:", "@36@0:8q16B24q28")) {
        %init(SCITTSearchHistoryShop);
        [installed addObject:@"shop search history"];
    } else {
        [skipped addObject:@"TTKECSearchHistoryManager"];
    }

    sciSearchState = [NSString stringWithFormat:@"%@%@",
        installed.count ? [@"installed: " stringByAppendingString:[installed componentsJoinedByString:@", "]] : @"nothing installed",
        skipped.count ? [NSString stringWithFormat:@" — skipped: %@", [skipped componentsJoinedByString:@"; "]] : @""];
    SCILogV(@"[SearchHistory] %@", sciSearchState);
}
