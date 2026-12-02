//
//  SCITTInstallLog.m
//  Albrhi for TikTok
//
//  What a feature's install found: which hooks went in and which classes or selectors this build lacks, for the Status line.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTInstallLog.h"

@implementation SCITTInstallLog {
    NSMutableArray<NSString *> *_installed;
    NSMutableArray<NSString *> *_skipped;
}

- (instancetype)init {
    if ((self = [super init])) {
        _installed = [NSMutableArray array];
        _skipped = [NSMutableArray array];
    }
    return self;
}

- (BOOL)record:(BOOL)available installed:(NSString *)installedName skipped:(NSString *)skippedName {
    if (available) [self installed:installedName]; else [self skipped:skippedName];
    return available;
}

- (void)installed:(NSString *)name { [_installed addObject:name]; }

- (void)skipped:(NSString *)name { [_skipped addObject:name]; }

- (NSString *)summary {
    NSString *installed = _installed.count ? [_installed componentsJoinedByString:@", "] : @"none";
    NSString *skipped = _skipped.count ? [@" — skipped: " stringByAppendingString:[_skipped componentsJoinedByString:@", "]] : @"";
    return [NSString stringWithFormat:@"installed: %@%@", installed, skipped];
}

@end
