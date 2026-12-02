//
//  SCITTRecalledStore.h
//  Albrhi for TikTok
//
//  The direct messages whose sender took them back, kept so they survive the app being closed.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Why this is a file and not a set in memory.
@interface SCITTRecalledStore : NSObject

+ (instancetype)shared;

/// `path` is where the plist lives (its folder is created); `limit` is the most entries kept. A unit test passes its own.
- (instancetype)initWithPath:(NSString *)path limit:(NSUInteger)limit;

- (BOOL)isTracked:(nullable id)serverMessageID;

/// The content kept for that id, or nil (never stored, not storable, or tracked by id alone).
- (nullable id)contentFor:(nullable id)serverMessageID;

/// Remembers a message.
- (BOOL)track:(nullable id)serverMessageID content:(nullable id)content;

- (void)forget:(nullable id)serverMessageID;

@property (nonatomic, readonly) NSUInteger count;

/// Writes now, on the calling thread. The store otherwise writes by itself, two seconds after the last change.
- (void)flush;

@end

NS_ASSUME_NONNULL_END
