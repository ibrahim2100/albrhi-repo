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

NSString *SCILocalized(NSString *key) {
    static NSDictionary *english, *arabic;
    static BOOL phoneIsArabic;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        english = SCIEnglishTable();
        arabic = SCIArabicTable();
        phoneIsArabic = [([[NSLocale preferredLanguages] firstObject] ?: @"en") hasPrefix:@"ar"];
    });

    return (phoneIsArabic ? arabic[key] : nil) ?: english[key] ?: key;
}
