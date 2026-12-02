//
//  SCITTMedia.m
//  Albrhi for TikTok
//
//  The item, and resolving a video when it is shown.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTMediaInternal.h"

@implementation SCITTMediaItem

/// The first link of each picture — what a caller wants when it only needs to count them or index into them.
- (NSArray<NSURL *> *)photoURLs {
    NSMutableArray<NSURL *> *first = [NSMutableArray array];
    for (NSArray<NSURL *> *group in self.photoVariants) {
        if (group.firstObject) [first addObject:group.firstObject];
    }
    return first;
}
@end

@implementation SCITTMedia

+ (void)captureSettledModel:(AWEAwemeModel *)model {
    if (!model) return;

    SCITTReadFactsFromModel(model);

    @try {
        SEL videoSel = NSSelectorFromString(@"video");
        id videoModel = [model respondsToSelector:videoSel]
            ? ((id (*)(id, SEL))objc_msgSend)(model, videoSel) : nil;

        // Pictures first: a photo post also has a video model (TikTok renders the slideshow as one), so a video-first order saved a video.
        if (SCIPrefEnabled(SCIPrefPhotoDownload)) {
            NSArray<NSArray<NSURL *> *> *photos = SCITTPhotoURLsFromModel(model);
            if (photos.count) {
                SCITTAddPhotoPost(photos, SCITTAudioURLFromModel(model));
                sciLastAttemptState = [NSString stringWithFormat:@"settled photo post — %lu picture(s)",
                    (unsigned long)photos.count];
                return;
            }
        }

        if (videoModel) {
            NSString *via = nil;
            NSArray<NSString *> *origins = nil;
            NSArray<NSURL *> *links = SCITTAllLinksForVideoModel(videoModel, &via, &origins);
            if (links.count) {
                SCITTSetPendingOrigins(origins);
                SCITTAddResolvedList(links);
                sciWinningChain = via;
                sciLastAttemptState = [NSString stringWithFormat:@"settled — %@", via];
                return;
            }
        }
        // The model's own chains, for a video whose gears have not arrived yet.
        NSURL *url = [self resolveURLForModel:model];
        if (url) SCITTAddResolved(url);
    } @catch (NSException *exception) {
        sciLastAttemptState = [NSString stringWithFormat:@"threw: %@", exception.reason ?: @"?"];
        SCILogV(@"media resolve: %@", exception.reason);
    }
}

+ (NSURL *)soundURLForModel:(id)model {
    return model ? SCITTAudioURLFromModel(model) : nil;
}

// MARK: - One resolution per video, asked for when it is shown

/// When each video was last resolved and how many times, by its own id (or by address for a model with none).
static NSMutableDictionary<NSString *, NSNumber *> *sciResolveStamp = nil;
static NSMutableDictionary<NSString *, NSNumber *> *sciResolveTries = nil;

/// A video is resolved when it is shown, not when its data arrives: once straight away, again after 0.4 s while nothing came out, and twice
/// more, 2 s apart, while its gears are still arriving.
+ (SCITTMediaItem *)settledItemForModel:(id)model {
    if (!model) return nil;

    NSString *identifier = SCITTItemIDOfModel(model);
    BOOL hasID = identifier != nil;
    NSString *key = identifier ?: [NSString stringWithFormat:@"%p", model];

    SCITTMediaItem *item = hasID ? [self itemForModel:model] : nil;
    if (!sciResolveStamp) { sciResolveStamp = [NSMutableDictionary dictionary]; sciResolveTries = [NSMutableDictionary dictionary]; }

    NSUInteger tries = sciResolveTries[key].unsignedIntegerValue;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    double last = sciResolveStamp[key].doubleValue;
    double wait = item ? 2.0 : 0.4;
    BOOL done = item && tries >= 3;
    if (done || (last > 0 && now - last < wait)) return hasID ? item : SCITTRecentFirst();

    if (sciResolveStamp.count > 120) { [sciResolveStamp removeAllObjects]; [sciResolveTries removeAllObjects]; }
    sciResolveStamp[key] = @(now);
    sciResolveTries[key] = @(tries + 1);

    sciResolveAttempts++;
    [self captureSettledModel:model];
    item = hasID ? [self itemForModel:model] : SCITTRecentFirst();
    if (item) sciResolveSuccesses++;
    return item;
}

+ (SCITTMediaItem *)itemForModel:(id)model {
    NSString *identifier = SCITTItemIDOfModel(model);
    if (!identifier) return nil;
    for (SCITTMediaItem *item in SCITTRecentCopy()) {
        if ([item.itemID isEqualToString:identifier]) return item;
    }
    return nil;
}

@end
