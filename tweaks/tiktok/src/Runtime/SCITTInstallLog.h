//
//  SCITTInstallLog.h
//  Albrhi for TikTok
//
//  What a feature's install found: which hooks went in and which classes or selectors this build lacks, for the Status line.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

@interface SCITTInstallLog : NSObject

/// Notes the outcome of one check and returns it, so the caller installs its hook group when it is YES.
- (BOOL)record:(BOOL)available installed:(NSString *)installedName skipped:(NSString *)skippedName;

/// For installs that do not fit one check: notes a hook that went in, or a class or selector this build lacks.
- (void)installed:(NSString *)name;
- (void)skipped:(NSString *)name;

/// "installed: a, b — skipped: c, d"
@property (nonatomic, readonly) NSString *summary;
@end
