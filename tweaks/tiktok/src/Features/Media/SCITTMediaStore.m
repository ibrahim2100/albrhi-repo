//
//  SCITTMediaStore.m
//  Albrhi for TikTok
//
//  Items built from what was resolved, and the list of recent ones.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTMediaInternal.h"

static NSMutableArray<SCITTMediaItem *> *sciRecent = nil;
/// `sciRecent` is read and written from the main thread, the download's background queues and the diagnostics; one lock around each touch.
static NSObject *SCITTRecentLock(void) {
    static NSObject *lock;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ lock = [[NSObject alloc] init]; });
    return lock;
}
SCITTMediaItem *SCITTRecentFirst(void) { @synchronized (SCITTRecentLock()) { return sciRecent.firstObject; } }
NSArray<SCITTMediaItem *> *SCITTRecentCopy(void) { @synchronized (SCITTRecentLock()) { return [sciRecent copy] ?: @[]; } }
static NSUInteger const kSCIMediaCap = 30;
/// The post id belonging to the links about to be recorded.
static NSString *sciPendingItemID = nil;

/// The publish date, set where the model is in scope and read where the item is built (like the id and the origins).
static NSDate *sciPendingPosted = nil;
static NSString *sciPendingStats = nil;

/// Counted separately: "no date appeared" was true for four different reasons and one number could not say which.
static NSArray<NSString *> *sciPendingOrigins = nil;

void SCITTAddResolvedList(NSArray<NSURL *> *urls) {
    if (!urls.count) return;
    NSURL *primary = urls.firstObject;


    SCITTMediaItem *item = [[SCITTMediaItem alloc] init];
    item.url = primary;
    item.candidates = urls;
    item.itemID = sciPendingItemID;

    item.posted = sciPendingPosted;
    item.stats = sciPendingStats;
    item.candidateOrigins = sciPendingOrigins;
    item.seen = [NSDate date];
    @synchronized (SCITTRecentLock()) {
        if (!sciRecent) sciRecent = [NSMutableArray array];
        // Same video seen twice -- a recycled cell rebound, a scroll back up -- moves to the front rather than duplicating.
        for (SCITTMediaItem *existing in [sciRecent copy]) {
            if ([existing.url isEqual:primary]) [sciRecent removeObject:existing];
        }
        [sciRecent insertObject:item atIndex:0];
        while (sciRecent.count > kSCIMediaCap) [sciRecent removeLastObject];
    }
}

/// A photo post: its own entry, holding every picture.
NSURL *SCITTAudioURLFromModel(id model) {
    if (!model) return nil;

    for (NSString *name in @[@"music", @"addedSoundMusicInfo"]) {
        SEL selector = NSSelectorFromString(name);
        if (![model respondsToSelector:selector]) continue;

        id music = ((id (*)(id, SEL))objc_msgSend)(model, selector);
        if (!music) continue;

        for (NSString *link in @[@"playURL", @"fullSongPlayURL"]) {
            SEL linkSel = NSSelectorFromString(link);
            if (![music respondsToSelector:linkSel]) continue;

            id urlModel = ((id (*)(id, SEL))objc_msgSend)(music, linkSel);
            if (!urlModel) continue;

            for (NSString *listName in @[@"originURLList", @"URLList", @"urlList"]) {
                SEL listSel = NSSelectorFromString(listName);
                if (![urlModel respondsToSelector:listSel]) continue;

                NSURL *url = SCITTURLFromValue(((id (*)(id, SEL))objc_msgSend)(urlModel, listSel));
                if (url) return url;
            }
        }
    }

    return nil;
}

/// A two-letter country code as the flag it draws (regional-indicator letters), or the code itself when it is not two letters.
static NSString *SCITTFlagFor(NSString *code) {
    if (code.length != 2) return code;
    NSMutableString *flag = [NSMutableString string];
    for (NSUInteger i = 0; i < 2; i++) {
        unichar c = [[code uppercaseString] characterAtIndex:i];
        if (c < 'A' || c > 'Z') return code;
        uint32_t scalar = 0x1F1E6 + (c - 'A');
        [flag appendString:[[NSString alloc] initWithBytes:&scalar length:4 encoding:NSUTF32LittleEndianStringEncoding]];
    }
    return flag;
}

/// The video's region as a flag, from `-region` (confirmed on 46.4.0).
static void SCITTCaptureStats(id model) {
    sciPendingStats = nil;
    if (!model) return;

    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    SEL regionSel = NSSelectorFromString(@"region");
    id region = [model respondsToSelector:regionSel] ? ((id (*)(id, SEL))objc_msgSend)(model, regionSel) : nil;
    if ([region isKindOfClass:[NSString class]] && [region length]) [parts addObject:SCITTFlagFor(region)];

    sciPendingStats = parts.count ? [parts componentsJoinedByString:@"  "] : nil;
}

NSString *SCITTItemIDOfModel(id model) {
    SEL selector = NSSelectorFromString(@"itemID");
    id identifier = [model respondsToSelector:selector] ? ((id (*)(id, SEL))objc_msgSend)(model, selector) : nil;
    return [identifier isKindOfClass:[NSString class]] && [(NSString *)identifier length] ? identifier : nil;
}

void SCITTReadFactsFromModel(id model) {
    sciPendingPosted = nil;
    sciPendingItemID = SCITTItemIDOfModel(model);
    SCITTCaptureStats(model);
    if (!model) return;

    SEL createdSel = NSSelectorFromString(@"createTime");
    id created = [model respondsToSelector:createdSel]
        ? ((id (*)(id, SEL))objc_msgSend)(model, createdSel) : nil;

    if ([created isKindOfClass:[NSNumber class]] && [created doubleValue] > 0) {
        sciPendingPosted = [NSDate dateWithTimeIntervalSince1970:[created doubleValue]];
    }
}

void SCITTAddPhotoPost(NSArray<NSArray<NSURL *> *> *photos, NSURL *audio) {
    if (!photos.count) return;
    NSURL *primary = photos.firstObject.firstObject;


    SCITTMediaItem *item = [[SCITTMediaItem alloc] init];
    item.url = primary;
    item.photoVariants = photos;
    item.itemID = sciPendingItemID;
    item.photoIndex = (SCITTPhotoIndexOfLastWalk() < photos.count) ? SCITTPhotoIndexOfLastWalk() : NSNotFound;
    item.audioURL = audio;

    item.posted = sciPendingPosted;
    item.stats = sciPendingStats;
    item.seen = [NSDate date];
    @synchronized (SCITTRecentLock()) {
        if (!sciRecent) sciRecent = [NSMutableArray array];
        // Same video seen twice -- a recycled cell rebound, a scroll back up -- moves to the front rather than duplicating.
        for (SCITTMediaItem *existing in [sciRecent copy]) {
            if ([existing.url isEqual:primary]) [sciRecent removeObject:existing];
        }
        [sciRecent insertObject:item atIndex:0];
        while (sciRecent.count > kSCIMediaCap) [sciRecent removeLastObject];
    }
}

void SCITTAddResolved(NSURL *url) {
    if (url) SCITTAddResolvedList(@[url]);
}


void SCITTSetPendingOrigins(NSArray<NSString *> *origins) { sciPendingOrigins = origins; }

