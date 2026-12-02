//
//  SCITTMediaLinks.m
//  Albrhi for TikTok
//
//  The links of a video: the gear ladder and the model's own chains.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTMediaInternal.h"

@implementation SCITTMedia (Links)

/// A value however TikTok hands it back (URL, string, or a list of either), turned into a URL: the first usable entry.
NSURL *SCITTURLFromValue(id value) {
    if (!value) return nil;
    if ([value isKindOfClass:[NSURL class]]) return value;
    if ([value isKindOfClass:[NSString class]]) return [NSURL URLWithString:value];
    if ([value isKindOfClass:[NSArray class]]) {
        for (id entry in (NSArray *)value) {
            NSURL *url = SCITTURLFromValue(entry);
            if (url) return url;
        }
    }
    return nil;
}

/// Sends `name` to `obj` if it answers, guarded the same way every step in this file already is.
static id SCITTTry(id obj, NSString *name, NSString **outFailure) {
    if (!obj) {
        if (outFailure) *outFailure = @"nil object";
        return nil;
    }
    SEL selector = NSSelectorFromString(name);
    if (![obj respondsToSelector:selector]) {
        if (outFailure) *outFailure = [NSString stringWithFormat:
            @"%@ has no -%@", NSStringFromClass([obj class]), name];
        return nil;
    }
    id result = ((id (*)(id, SEL))objc_msgSend)(obj, selector);
    if (!result && outFailure) {
        *outFailure = [NSString stringWithFormat:@"-%@ answered nil", name];
    }
    return result;
}

/// A usable download link: http(s), and never the music (a `.mp3` or a `-music-` host got in as a candidate once and made the report lie about what was.
BOOL SCITTURLLooksDownloadable(NSURL *url) {
    NSString *scheme = url.scheme.lowercaseString;
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return NO;

    // Audio by its own address never belongs on the list.
    NSString *extension = url.pathExtension.lowercaseString;
    if ([@[@"mp3", @"m4a", @"aac", @"wav"] containsObject:extension]) return NO;
    if ([url.host.lowercaseString containsString:@"-music-"]) return NO;

    return YES;
}

/// A declared integer property, read through the cast its own type encoding names.
static long long SCITTIntegerOf(id entry, NSString *name) {
    SEL selector = NSSelectorFromString(name);
    if (![entry respondsToSelector:selector]) return 0;

    objc_property_t property = class_getProperty([entry class], name.UTF8String);
    const char *attributes = property ? property_getAttributes(property) : NULL;
    if (!attributes || attributes[0] != 'T') return 0;

    switch (attributes[1]) {
        case 'q': case 'l':
            return ((long long (*)(id, SEL))objc_msgSend)(entry, selector);
        case 'i': case 's': case 'c': case 'B':
            return (long long)((int (*)(id, SEL))objc_msgSend)(entry, selector);
        case 'Q': case 'L': case 'I':
            return (long long)((unsigned long long (*)(id, SEL))objc_msgSend)(entry, selector);
        case 'd':
            return (long long)((double (*)(id, SEL))objc_msgSend)(entry, selector);
        case '@': {
            id boxed = ((id (*)(id, SEL))objc_msgSend)(entry, selector);
            return [boxed respondsToSelector:@selector(longLongValue)] ? [boxed longLongValue] : 0;
        }
        default:
            return 0;
    }
}

static double SCITTBitRateOf(id entry) {
    if (!entry) return 0;

    // `bitrate` (the feed's `AWEVideoBSModel`), then `bitRate` (a different class, `TTKECVideoBitModel`): whichever the object answers is read.
    NSString *name = nil;
    SEL selector = NULL;
    for (NSString *candidate in @[@"bitrate", @"bitRate"]) {
        SEL trial = NSSelectorFromString(candidate);
        if (![entry respondsToSelector:trial]) continue;
        name = candidate;
        selector = trial;
        break;
    }
    if (!selector) return 0;

    objc_property_t property = class_getProperty([entry class], name.UTF8String);
    const char *attributes = property ? property_getAttributes(property) : NULL;

    // A plain method with no property entry has a type this cannot read: unknown, never a guessed cast.
    if (!attributes || attributes[0] != 'T') return 0;

    switch (attributes[1]) {
        case 'q': case 'l':
            return (double)((long long (*)(id, SEL))objc_msgSend)(entry, selector);
        case 'i': case 's':
            return (double)((int (*)(id, SEL))objc_msgSend)(entry, selector);
        case 'Q': case 'L': case 'I':
            return (double)((unsigned long long (*)(id, SEL))objc_msgSend)(entry, selector);
        case 'd':
            return ((double (*)(id, SEL))objc_msgSend)(entry, selector);
        case 'f':
            return (double)((float (*)(id, SEL))objc_msgSend)(entry, selector);
        case '@': {
            id boxed = ((id (*)(id, SEL))objc_msgSend)(entry, selector);
            return [boxed respondsToSelector:@selector(doubleValue)] ? [boxed doubleValue] : 0;
        }
        default:
            return 0;
    }
}

/// Every gear the last settled video offered, as text, with the chosen one marked: the report then says what was available, not just what was taken.
static NSString *sciGearLadder = nil;

static NSArray<NSString *> *SCITTURLListNames(void) { return @[@"originURLList", @"URLList", @"urlList"]; }

/// The first usable link of a URL model.
static NSURL *SCITTLinkOfURLModel(id urlModel) {
    for (NSString *name in SCITTURLListNames()) {
        NSURL *url = SCITTURLFromValue(SCITTObjectAnswer(urlModel, name));
        if (url && SCITTURLLooksDownloadable(url)) return url;
    }
    return nil;
}

static BOOL SCITTIsGear(id object) { return [object respondsToSelector:NSSelectorFromString(@"playAddr")]; }

/// Every gear of the video from the player's own models and the declared lists, gathered into one ladder. `sources` names each list that answered.
static NSArray *SCITTGearsOfVideo(id videoModel, NSMutableArray<NSString *> *sources) {
    NSMutableArray *gears = [NSMutableArray array];
    for (NSString *name in @[@"__playBSModel", @"__playBSModelV2", @"awe_playBSModel", @"ttk_playBSModel",
                             @"bitrateModels", @"SDRBitrateModels", @"HDRBitrateModels"]) {
        id value = SCITTObjectAnswer(videoModel, name);
        if (value && ![value isKindOfClass:[NSArray class]]) value = SCITTIsGear(value) ? @[value] : nil;
        if (![value isKindOfClass:[NSArray class]] || ![(NSArray *)value count]) continue;
        if (!SCITTIsGear([(NSArray *)value firstObject])) continue;

        [gears addObjectsFromArray:value];
        [sources addObject:[NSString stringWithFormat:@"%@×%lu", name, (unsigned long)[(NSArray *)value count]]];
    }
    return gears;
}

static NSString *SCITTGearLabel(id gear, double rate) {
    id name = SCITTObjectAnswer(gear, @"gearName");
    long long fps = SCITTIntegerOf(gear, @"fps");
    long long hevc = SCITTIntegerOf(gear, @"isBytevc1");
    return [NSString stringWithFormat:@"%@ @ %.0f%@%@",
            [name isKindOfClass:[NSString class]] ? name : NSStringFromClass([gear class]), rate,
            fps > 0 ? [NSString stringWithFormat:@", %lldfps", fps] : @"",
            hevc > 0 ? @", hevc" : @", h264"];
}

/// The link of one gear: `playAddr` (a URL model) or `playURLList` (a plain array), whichever this build populated.
static NSURL *SCITTLinkOfGear(id gear, double rate, NSString **outVia) {
    for (NSString *name in @[@"playAddr", @"playURLList"]) {
        id value = SCITTObjectAnswer(gear, name);
        if (!value) continue;

        BOOL isList = [value isKindOfClass:[NSArray class]];
        NSURL *url = isList ? SCITTURLFromValue(value) : SCITTLinkOfURLModel(value);
        if (!url || !SCITTURLLooksDownloadable(url)) continue;
        if (outVia) *outVia = [NSString stringWithFormat:@"bitrateModels[%.0f bps].%@", rate, name];
        return url;
    }
    return nil;
}

/// The highest-bitrate variant TikTok offers for this video, or nil. Records every gear in `sciGearLadder`.
static NSURL *SCITTBestBitrateURL(id videoModel, NSString **outVia) {
    if (!videoModel) return nil;

    NSMutableArray<NSString *> *sources = [NSMutableArray array];
    NSArray *gears = SCITTGearsOfVideo(videoModel, sources);
    if (!gears.count) return nil;

    id best = nil;
    double bestRate = -1;
    NSString *bestLabel = nil;
    NSMutableArray<NSString *> *ladder = [NSMutableArray array];

    for (id gear in gears) {
        double rate = SCITTBitRateOf(gear);
        NSString *label = SCITTGearLabel(gear, rate);
        BOOL repeated = [ladder containsObject:label];
        if (!repeated) [ladder addObject:label];
        if (rate > bestRate) { bestRate = rate; best = gear; bestLabel = label; }
    }

    sciGearLadder = [NSString stringWithFormat:@"%lu gear(s) from %@: %@ — took %@", (unsigned long)ladder.count,
                     [sources componentsJoinedByString:@" + "], [ladder componentsJoinedByString:@", "], bestLabel ?: @"none"];

    if (!best || bestRate <= 0) return nil;
    return SCITTLinkOfGear(best, bestRate, outVia);
}

static NSURL *SCITTResolveChain(id model, NSArray<NSString *> *chain, NSString **outFailure) {
    id current = model;
    for (NSString *step in chain) {
        NSString *failure = nil;
        current = SCITTTry(current, step, &failure);
        if (!current) {
            if (outFailure) *outFailure = failure;
            return nil;
        }
    }
    NSURL *url = SCITTURLFromValue(current);
    if (!url && outFailure) {
        *outFailure = [NSString stringWithFormat:@"chain ended at %@, not a URL or string",
            NSStringFromClass([current class])];
    }
    return url;
}

+ (NSURL *)resolveURLForModel:(AWEAwemeModel *)model {
    if (!model) return nil;

    @try {
        NSArray<NSArray<NSString *> *> *chains = @[
            @[@"video", @"downloadNoWatermarkURL", @"originURLList"],
            @[@"video", @"downloadNoWatermarkURL", @"urlList"],
            @[@"video", @"downloadNoWatermarkURL", @"URLList"],

            @[@"video", @"downloadURL", @"originURLList"],
            @[@"video", @"downloadURL", @"urlList"],
            @[@"video", @"downloadURL", @"URLList"],

            @[@"video", @"playURL", @"originURLList"],
            @[@"video", @"playURL", @"urlList"],
            @[@"video", @"h264DownloadURL"],
            @[@"video", @"h264DownloadURL", @"originURLList"],
            @[@"video", @"playURLList", @"originURLList"],
            @[@"video", @"playURLList", @"urlList"],
            @[@"video", @"originURLList"],
            // `downloadInfoModel` (capital I; the lower-case spelling never answered).
            @[@"downloadInfoModel", @"originURLList"],
        ];

        sciResolveAttempts++;

        NSMutableArray<NSURL *> *found = [NSMutableArray array];
        NSMutableArray<NSString *> *failures = [NSMutableArray array];

        for (NSArray<NSString *> *chain in chains) {
            NSString *failure = nil;
            NSURL *url = SCITTResolveChain(model, chain, &failure);
            if (url && !SCITTURLLooksDownloadable(url)) {
                failure = [NSString stringWithFormat:@"non-http(s) (%@)",
                    url.scheme ?: @"no scheme"];
                url = nil;
            }
            if (url) {
                if (![found containsObject:url]) [found addObject:url];
                if (!sciWinningChain) {
                    sciWinningChain = [chain componentsJoinedByString:@"."];
                    sciWinningURLShape = SCITTURLShape(url);
                }
                continue;
            }
            [failures addObject:[NSString stringWithFormat:@"%@: %@",
                [chain componentsJoinedByString:@"."], failure ?: @"?"]];
        }

        if (found.count) {
            sciResolveSuccesses++;
            sciLastAttemptState = [NSString stringWithFormat:@"%lu candidate link(s)",
                (unsigned long)found.count];
            SCITTAddResolvedList(found);
            return found.firstObject;
        }

        sciLastAttemptState = [NSString stringWithFormat:@"every chain failed — %@",
            [failures componentsJoinedByString:@" | "]];
        return nil;
    } @catch (NSException *exception) {
        sciLastAttemptState = [NSString stringWithFormat:@"threw: %@", exception.reason ?: @"?"];
        SCILogV(@"media resolve: %@", exception.reason);
        return nil;
    }
}

/// Every link this video model can offer.
NSArray<NSURL *> *SCITTAllLinksForVideoModel(id videoModel, NSString **outVia,
                                                    NSArray<NSString *> **outOrigins) {
    if (!videoModel) return nil;

    NSMutableArray<NSURL *> *links = [NSMutableArray array];

    NSMutableArray<NSString *> *origins = [NSMutableArray array];

    NSString *via = nil;
    NSURL *best = SCITTBestBitrateURL(videoModel, &via);
    if (best) {
        [links addObject:best];
        [origins addObject:@"bitrateModels"];
    }

    // The app's own save copies first: `downloadNoWatermarkURL` is what TikTok hands out for a download.
    for (NSString *name in @[@"downloadNoWatermarkURL", @"downloadURL", @"h264DownloadURL",
                             @"playURL"]) {
        SEL selector = NSSelectorFromString(name);
        if (![videoModel respondsToSelector:selector]) continue;

        id urlModel = ((id (*)(id, SEL))objc_msgSend)(videoModel, selector);
        if (!urlModel) continue;

        for (NSString *list in @[@"originURLList", @"URLList", @"urlList"]) {
            SEL inner = NSSelectorFromString(list);
            if (![urlModel respondsToSelector:inner]) continue;

            NSURL *url = SCITTURLFromValue(((id (*)(id, SEL))objc_msgSend)(urlModel, inner));
            if (url && SCITTURLLooksDownloadable(url) && ![links containsObject:url]) {
                [links addObject:url];
                [origins addObject:name];
            }
            break;
        }
    }

    if (outOrigins) *outOrigins = origins;
    if (outVia) {
        *outVia = links.count
            ? [NSString stringWithFormat:@"%lu candidate(s)%@",
               (unsigned long)links.count, via ? [@", ladder: " stringByAppendingString:via] : @""]
            : nil;
    }
    return links.count ? links : nil;
}

+ (NSString *)gearLadder {
    return sciGearLadder ?: @"no video has been asked for its gears yet this launch";
}


@end
