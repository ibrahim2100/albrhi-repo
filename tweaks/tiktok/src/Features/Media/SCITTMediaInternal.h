//
//  SCITTMediaInternal.h
//  Albrhi for TikTok
//
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import <objc/message.h>
#import <objc/runtime.h>
#import "SCITTMedia.h"
#import "../../Prefs.h"
#import "../../TikTokHeaders.h"
#import "../../SCILog.h"

/// The answer of `-name` on `object`, or nil when it does not answer.
static inline id SCITTAnswer(id object, NSString *name) {
    SEL selector = NSSelectorFromString(name);
    return [object respondsToSelector:selector] ? ((id (*)(id, SEL))objc_msgSend)(object, selector) : nil;
}

// MARK: - Links (SCITTMediaLinks.m)

NSURL *SCITTURLFromValue(id value);
BOOL SCITTURLLooksDownloadable(NSURL *url);
NSArray<NSURL *> *SCITTAllLinksForVideoModel(id videoModel, NSString **outVia, NSArray<NSString *> **outOrigins);

// MARK: - Photos (SCITTMediaPhotos.m)

NSArray<NSArray<NSURL *> *> *SCITTPhotoURLsFromModel(id model);
NSUInteger SCITTPhotoIndexOfLastWalk(void);

// MARK: - Store (SCITTMediaStore.m)

SCITTMediaItem *SCITTRecentFirst(void);
NSArray<SCITTMediaItem *> *SCITTRecentCopy(void);
NSURL *SCITTAudioURLFromModel(id model);

/// The post id of a model, or nil.
NSString *SCITTItemIDOfModel(id model);

/// Reads the id, date and region off `model` into the values the next `SCITTAddResolved…` call attaches to its item.
void SCITTReadFactsFromModel(id model);
void SCITTSetPendingOrigins(NSArray<NSString *> *origins);
void SCITTAddResolved(NSURL *url);
void SCITTAddResolvedList(NSArray<NSURL *> *urls);
void SCITTAddPhotoPost(NSArray<NSArray<NSURL *> *> *photos, NSURL *audio);

// MARK: - Counters (SCITTMediaProbe.m)

extern NSString *sciLastAttemptState;
extern NSUInteger sciResolveSuccesses;
extern NSUInteger sciResolveAttempts;
extern NSString *sciWinningChain;
extern NSString *sciWinningURLShape;
NSString *SCITTURLShape(NSURL *url);
