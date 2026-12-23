//
//  SCILocalize.m
//  Albrhi for TikTok
//
//  Looks a string up in the phone's language, falling back to English and then to the key itself.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCILocalize.h"
#import "SCILocalizeTables.h"

static NSString *const kSCILanguageKey = @"albrhi_language";

NSString *SCILanguageOverride(void) {
    NSString *chosen = [[NSUserDefaults standardUserDefaults] stringForKey:kSCILanguageKey];
    return ([chosen isEqualToString:@"ar"] || [chosen isEqualToString:@"en"]) ? chosen : nil;
}

void SCISetLanguageOverride(NSString *code) {
    if (code) [[NSUserDefaults standardUserDefaults] setObject:code forKey:kSCILanguageKey];
    else [[NSUserDefaults standardUserDefaults] removeObjectForKey:kSCILanguageKey];
}

BOOL SCIInterfaceIsArabic(void) {
    static BOOL phoneIsArabic;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        phoneIsArabic = [([[NSLocale preferredLanguages] firstObject] ?: @"en") hasPrefix:@"ar"];
    });
    NSString *chosen = SCILanguageOverride();
    return chosen ? [chosen isEqualToString:@"ar"] : phoneIsArabic;
}

NSString *SCILocalized(NSString *key) {
    static NSDictionary *english, *arabic;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        english = SCIEnglishTable();
        arabic = SCIArabicTable();
    });

    return (SCIInterfaceIsArabic() ? arabic[key] : nil) ?: english[key] ?: key;
}
