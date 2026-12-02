#import "SCITTMedia.h"
#import "../../Prefs.h"   // SCIPrefEnabled, SCIPrefPhotoDownload
#import "../../TikTokHeaders.h"
#import "../../SCILog.h"
#import <objc/message.h>
#import <objc/runtime.h>

@implementation SCITTMediaItem

/// The first link of each picture — what a caller wants when it only needs to count them or index
/// into them. Derived, never stored, so it cannot disagree with the variants it comes from.
- (NSArray<NSURL *> *)photoURLs {
    NSMutableArray<NSURL *> *first = [NSMutableArray array];
    for (NSArray<NSURL *> *group in self.photoVariants) {
        if (group.firstObject) [first addObject:group.firstObject];
    }
    return first;
}
@end


static NSMutableArray<SCITTMediaItem *> *sciRecent = nil;
/// `sciRecent` is read and written from the main thread, the download's background queues and the diagnostics; one lock around each touch (never
/// around a call into TikTok, which could wait on the main thread while the main thread waits here).
static NSObject *SCITTRecentLock(void) {
    static NSObject *lock;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ lock = [[NSObject alloc] init]; });
    return lock;
}
static SCITTMediaItem *SCITTRecentFirst(void) { @synchronized (SCITTRecentLock()) { return sciRecent.firstObject; } }
static NSArray<SCITTMediaItem *> *SCITTRecentCopy(void) { @synchronized (SCITTRecentLock()) { return [sciRecent copy] ?: @[]; } }
static NSUInteger const kSCIMediaCap = 30;
static NSString *sciLastAttemptState = nil;

/// Successes and the winning chain are kept apart from the last attempt: the last attempt is nearly always a model asked too early, and a
/// report built on it read "every chain failed" while the button was visibly working.
static NSUInteger sciResolveSuccesses = 0;
static NSUInteger sciResolveAttempts = 0;
static NSString *sciWinningChain = nil;

/// The kind of link that won, as host plus last path component: tells a music CDN from a video CDN without putting a signed URL in a report.
static NSString *sciWinningURLShape = nil;

static void SCITTAddResolvedList(NSArray<NSURL *> *urls);
static void SCITTAddPhotoPost(NSArray<NSArray<NSURL *> *> *photos, NSURL *audio);

static NSString *SCITTURLShape(NSURL *url) {
    if (!url) return @"nil";
    return [NSString stringWithFormat:@"%@/…/%@",
        url.host ?: @"?", url.lastPathComponent ?: @"?"];
}

@implementation SCITTMedia

/// A value however TikTok hands it back (URL, string, or a list of either), turned into a URL: the first usable entry.
static NSURL *SCITTURLFromValue(id value) {
    if (!value) return nil;
    if ([value isKindOfClass:[NSURL class]]) return value;
    if ([value isKindOfClass:[NSString class]]) return [NSURL URLWithString:value];
    // A list of URLs/strings (several candidate chains from the live property dump
    // end in one, e.g. -URLList) -- the first entry is the same choice this project's
    // other "several plausible sources" pickers make elsewhere.
    if ([value isKindOfClass:[NSArray class]]) {
        for (id entry in (NSArray *)value) {
            NSURL *url = SCITTURLFromValue(entry);
            if (url) return url;
        }
    }
    return nil;
}

/// Sends `name` to `obj` if it answers, guarded the same way every step in this file
/// already is. `outFailure` is set to why it did not, only when it did not.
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

static BOOL SCITTURLLooksDownloadable(NSURL *url);   // declared ahead of use; defined with the URL helpers below

/// Every picture of a photo post, in order, or nil for an ordinary video. The pictures are on the aweme model (`photoAlbum`/`imagePostInfo`),
/// not on the video model, and a post is six or eight pictures, so all are collected and the caller saves the lot. Every step is asked
/// with `-respondsToSelector:`: an accessor list says a name exists somewhere, never on what.
/// The index the photo album is showing, recorded alongside the URLs it resolved.
static NSUInteger sciPhotoIndex = NSNotFound;

/// The photo chain, recorded as it is walked, so the report describes the walk that happened: a post that saves one picture of several loses
/// the others at exactly one of these steps.
static NSString *sciPhotoHolder = nil;
static NSString *sciPhotoListVia = nil;
static NSString *sciPhotoElement = nil;
static NSUInteger sciPhotoListCount = 0;
static NSUInteger sciPhotoResolved = 0;
static NSUInteger sciPhotoVariantCount = 0;

/// Whether the app's own VVIC-replacement flag was there to ask (a build without it is a different finding from one that answers with the same links).
static BOOL sciPhotoVVICAsked = NO;

/// Which accessor produced each link, one inner array per picture, built in the same pass as the
/// links themselves.
static NSMutableArray<NSArray<NSString *> *> *sciPhotoOrigins = nil;

/// Link -> the accessor that produced it. A dictionary, not a second array kept in step by hand (labels once named the previous link).
static NSMutableDictionary<NSString *, NSString *> *sciPhotoOriginByURL = nil;

static void SCITTRecordPhotoOrigin(NSURL *url, NSString *origin) {
    if (!url.absoluteString.length || !origin.length) return;
    if (!sciPhotoOriginByURL) sciPhotoOriginByURL = [NSMutableDictionary dictionary];
    // Only the pictures of the posts being looked at matter; the table is forgotten whole rather than growing for the length of a session.
    if (sciPhotoOriginByURL.count > 300) [sciPhotoOriginByURL removeAllObjects];
    sciPhotoOriginByURL[url.absoluteString] = origin;
}

/// Where the live index came from, or why it did not.
static NSString *sciPhotoIndexVia = nil;

/// The links this URL model gives when asked for something other than VVIC, through the app's own `needReplaceVVICFormat` flag. The flag is
/// restored before returning: the model is TikTok's and drives what the app requests for its own display.
static NSArray<NSURL *> *SCITTVVICReplacementURLs(id urlModel) {
    SEL getter = NSSelectorFromString(@"needReplaceVVICFormat");
    SEL setter = NSSelectorFromString(@"setNeedReplaceVVICFormat:");
    if (![urlModel respondsToSelector:getter] || ![urlModel respondsToSelector:setter]) return @[];

    BOOL original = ((BOOL (*)(id, SEL))objc_msgSend)(urlModel, getter);
    ((void (*)(id, SEL, BOOL))objc_msgSend)(urlModel, setter, YES);

    NSMutableArray<NSURL *> *out = [NSMutableArray array];
    for (NSString *name in @[@"originURLList", @"URLList", @"urlList"]) {
        SEL selector = NSSelectorFromString(name);
        if (![urlModel respondsToSelector:selector]) continue;

        NSURL *url = SCITTURLFromValue(((id (*)(id, SEL))objc_msgSend)(urlModel, selector));
        if (url && SCITTURLLooksDownloadable(url) && ![out containsObject:url]) [out addObject:url];
    }

    ((void (*)(id, SEL, BOOL))objc_msgSend)(urlModel, setter, original);
    sciPhotoVVICAsked = YES;
    return out;
}

/// The same picture asked for in a format the phone can read, by rewriting the CDN's own template (everything after `~` in a ByteDance image
/// URL is a processing template the server applies on the way out). A guess: these sit after every link the model offered, are decoded before
/// they are offered to Photos, and are named in the report when they are what worked. Same host, same object, so no privacy cost.
static NSArray<NSURL *> *SCITTRewrittenPictureURLs(NSURL *url) {
    NSString *text = url.absoluteString;
    NSRange marker = [text rangeOfString:@"~tplv-" options:NSBackwardsSearch];
    if (marker.location == NSNotFound) return @[];

    NSString *stem = [text substringToIndex:marker.location];
    NSMutableArray<NSURL *> *out = [NSMutableArray array];

    for (NSString *suffix in @[@"~tplv-photomode-image.jpeg", @"", @"~tplv-photomode-image.heic"]) {
        NSURL *rewritten = [NSURL URLWithString:[stem stringByAppendingString:suffix]];
        if (rewritten && ![rewritten isEqual:url]) [out addObject:rewritten];
    }

    return out;
}

static NSArray<NSArray<NSURL *> *> *SCITTPhotoURLsFromModel(id model) {
    if (!model) return nil;

    id holder = model;

    // `AWEAwemeModel` answers `-images` itself and has no `imagePostInfo` in 47.x; the wrappers are asked first because a build that has one
    // puts the list inside it.
    for (NSString *wrapper in @[@"imagePostInfo", @"photoAlbum"]) {
        SEL info = NSSelectorFromString(wrapper);
        if (![model respondsToSelector:info]) continue;
        id posted = ((id (*)(id, SEL))objc_msgSend)(model, info);
        if (posted) { holder = posted; break; }
    }

    // A photo post here is an `AWEPhotoAlbumModel` reached through `-photoAlbum` whose list is `photos` (`images` is the other container's name).
    // `currentIndex` is read beside the list it indexes into, so the two cannot describe different posts.
    sciPhotoIndex = NSNotFound;
    NSString *chainHolder = NSStringFromClass([holder class]);
    NSString *chainVia = nil;
    SEL current = NSSelectorFromString(@"currentIndex");
    if (holder != model && [holder respondsToSelector:current]) {
        NSInteger index = ((NSInteger (*)(id, SEL))objc_msgSend)(holder, current);
        if (index >= 0) sciPhotoIndex = (NSUInteger)index;
    }

    NSArray *list = nil;
    for (NSString *name in @[@"photos", @"images", @"imageList", @"displayImageList"]) {
        SEL selector = NSSelectorFromString(name);
        if (![holder respondsToSelector:selector]) continue;

        id value = ((id (*)(id, SEL))objc_msgSend)(holder, selector);
        if ([value isKindOfClass:[NSArray class]] && [(NSArray *)value count]) {
            list = value;
            chainVia = name;
            break;
        }
    }
    if (!list.count) return nil;

    NSMutableArray<NSArray<NSURL *> *> *groups = [NSMutableArray array];
    sciPhotoOrigins = [NSMutableArray array];

    for (id entry in list) {
        // Every accessor, not the first that answers: a device once returned a VVC still iOS cannot decode with nothing behind it to try.
        NSMutableArray<NSURL *> *variants = [NSMutableArray array];
        NSMutableArray<NSString *> *origins = [NSMutableArray array];

        // The accessors of the two element classes, in preference order. `AWEPhotoAlbumPhoto` (from `photoAlbum.photos`) offers the picture at
        // several qualities, `originPhotoURL` being the one as posted; `AWEImageModel` (from `-images`) names its URL models by appearance.
        // Every clean copy comes before any watermarked one (the saver walks the list until something decodes, so the order is the decision: a
        // post whose original is an undecodable VVIC used to fall through to the watermarked copy, which cannot be undone). A thumbnail is small
        // but usable, so it still beats a watermark. `photoRankedURLModels` is an array of URL models, TikTok's own ranking, second after the original.
        for (NSString *inner in @[@"originPhotoURL", @"photoRankedURLModels", @"dynamicImageURL",
                                  @"lightURLModel", @"localURLModel", @"darkURLModel",
                                  @"displayImage", @"thumbnailPhotoURL",
                                  @"ownerWatermarkedPhotoURL", @"userWatermarkedPhotoURL"]) {
            SEL selector = NSSelectorFromString(inner);
            if (![entry respondsToSelector:selector]) continue;
            id resolved = ((id (*)(id, SEL))objc_msgSend)(entry, selector);
            if (!resolved) continue;

            // One accessor answers with a list; the rest answer with a single model. Both are
            // walked the same way below rather than branching twice.
            NSArray *models = [resolved isKindOfClass:[NSArray class]] ? resolved : @[resolved];
            for (id model in models) {

            // `URLList` with that casing is what AWEURLModel declares; the lowercase spelling is
            // kept only because a different build might use it, and it costs one failed question.
            for (NSString *name in @[@"originURLList", @"URLList", @"urlList"]) {
                SEL listSelector = NSSelectorFromString(name);
                if (![model respondsToSelector:listSelector]) continue;

                NSURL *url = SCITTURLFromValue(((id (*)(id, SEL))objc_msgSend)(model, listSelector));
                if (url && SCITTURLLooksDownloadable(url) && ![variants containsObject:url]) {
                    [variants addObject:url];
                    [origins addObject:inner];
                    SCITTRecordPhotoOrigin(url, inner);
                }
                break;
            }

            // TikTok's own answer to the unreadable format: `AWEURLModel.needReplaceVVICFormat` (`B16@0:8`, setter `v20@0:8B16`), the app's flag for
            // "hand me this picture in something other than VVIC". Set, read and put back (the object is TikTok's and decides its own requests from it).
            for (NSURL *replaced in SCITTVVICReplacementURLs(model)) {
                if (![variants containsObject:replaced]) {
                    [variants addObject:replaced];
                    NSString *label = [inner stringByAppendingString:@" (VVIC replaced)"];
                    [origins addObject:label];
                    SCITTRecordPhotoOrigin(replaced, label);
                }
            }
            }  // models
        }

        // The rewrites go after everything the model offered, so a post whose links are all in a format this phone cannot read still has somewhere to go.
        for (NSURL *known in [variants copy]) {
            for (NSURL *rewritten in SCITTRewrittenPictureURLs(known)) {
                if (![variants containsObject:rewritten]) {
                    [variants addObject:rewritten];
                    [origins addObject:@"template rewrite"];
                    SCITTRecordPhotoOrigin(rewritten, @"template rewrite");
                }
            }
        }

        // Origins are recorded beside the links in one pass, never matched up afterwards by value (a label once named the link before it).
        if (variants.count) [sciPhotoOrigins addObject:origins];

        if (variants.count) [groups addObject:variants];
    }

    if (!groups.count) return nil;

    // Committed only on success: these are written by every model the resolver walks, nearly all of them videos with no album, and a record
    // built from several calls described nothing that happened.
    sciPhotoHolder = chainHolder;
    sciPhotoListVia = chainVia;
    sciPhotoListCount = list.count;
    sciPhotoElement = NSStringFromClass([list.firstObject class]);
    // `groups.count`, read plainly: a KVC collection operator here once reported zero pictures on a post that had just saved one.
    sciPhotoResolved = groups.count;

    // The largest number of ways one picture is offered: says whether a failed save had anywhere left to go.
    sciPhotoVariantCount = 0;
    for (NSArray<NSURL *> *group in groups) {
        if (group.count > sciPhotoVariantCount) sciPhotoVariantCount = group.count;
    }

    return groups;
}

/// A declared integer property, read through the cast its own type encoding names. The type is asked of the runtime, never assumed: reading a
/// property through the wrong cast crashed the app in 0.12.0. An encoding not recognised answers 0, which costs a line in a report and never a process.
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

/// The highest-bitrate variant TikTok offers for this video, or nil. A chain of named accessors cannot answer this: `bitrateModels` is a list
/// of alternatives and the right one is chosen by comparing them (taking `firstObject` yielded the SD copy as often as not). Each entry has
/// `-bitrate`, `-gearName`, `-qualityType` and its own `-playAddr`. Only ever called for a settled model (`+captureSettledModel:`).

/// Every gear the last settled video offered, as text, with the chosen one marked: the report then says what was available, not just what
/// was taken ("the picker chose wrong" against "there was nothing better").
static NSString *sciGearLadder = nil;

static NSURL *SCITTBestBitrateURL(id videoModel, NSString **outVia) {
    if (!videoModel) return nil;

    // `bitrateModels`, `SDRBitrateModels` and `HDRBitrateModels` are gathered into one ladder: a gear missing from one list is not a gear the
    // app does not have. The winner's list is named in the report.
    NSMutableArray *list = [NSMutableArray array];
    NSMutableArray<NSString *> *sources = [NSMutableArray array];

    // The playback ladder first: `__playBSModel` and its siblings are the player's own models, and carry the same gear names at about four times
    // the bitrate of `bitrateModels` (`adapt_lower_720_1`: 1,512,265 against 373,349), so downloads had been taking a reduced copy of the right
    // gear. They are methods, not declared properties, so each is asked behind `-respondsToSelector:` and accepted only if it looks like a gear
    // list (an array whose members answer `playAddr`).
    for (NSString *name in @[@"__playBSModel", @"__playBSModelV2", @"awe_playBSModel",
                             @"ttk_playBSModel",
                             @"bitrateModels", @"SDRBitrateModels", @"HDRBitrateModels"]) {
        SEL models = NSSelectorFromString(name);
        if (![videoModel respondsToSelector:models]) continue;

        id value = ((id (*)(id, SEL))objc_msgSend)(videoModel, models);

        // A single gear rather than a list is still a gear.
        if (value && ![value isKindOfClass:[NSArray class]]) {
            value = [value respondsToSelector:NSSelectorFromString(@"playAddr")] ? @[value] : nil;
        }
        if (![value isKindOfClass:[NSArray class]] || ![(NSArray *)value count]) continue;

        id first = [(NSArray *)value firstObject];
        if (![first respondsToSelector:NSSelectorFromString(@"playAddr")]) continue;

        [list addObjectsFromArray:(NSArray *)value];
        [sources addObject:[NSString stringWithFormat:@"%@×%lu",
                            name, (unsigned long)[(NSArray *)value count]]];
    }
    if (!list.count) return nil;

    id best = nil;
    double bestRate = -1;
    NSUInteger bestIndex = NSNotFound;

    NSMutableArray<NSString *> *ladder = [NSMutableArray array];

    for (id entry in (NSArray *)list) {
        double rate = SCITTBitRateOf(entry);

        // `gearName` encodes the resolution ("…_720_…"), the part of this report a person can read.
        NSString *gear = nil;
        SEL gearSel = NSSelectorFromString(@"gearName");
        if ([entry respondsToSelector:gearSel]) {
            id value = ((id (*)(id, SEL))objc_msgSend)(entry, gearSel);
            if ([value isKindOfClass:[NSString class]]) gear = value;
        }

        // Deduplicated by what the gear is, not by object identity (the three lists are identical objects apart). Frame rate and codec go
        // beside the bitrate because neither the gear name nor the byte count says whether a clip is 30 or 60 fps; both are declared integer
        // properties on `AWEVideoBSModel`, read through their own encoding.
        long long fps = SCITTIntegerOf(entry, @"fps");
        long long hevc = SCITTIntegerOf(entry, @"isBytevc1");

        NSString *label = [NSString stringWithFormat:@"%@ @ %.0f%@%@",
                           gear ?: NSStringFromClass([entry class]), rate,
                           fps > 0 ? [NSString stringWithFormat:@", %lldfps", fps] : @"",
                           hevc > 0 ? @", hevc" : @", h264"];
        if ([ladder containsObject:label]) {
            if (rate > bestRate) { bestRate = rate; best = entry; }
            continue;
        }
        [ladder addObject:label];

        if (rate > bestRate) {
            bestRate = rate;
            best = entry;
            bestIndex = ladder.count - 1;   // the label just appended
        }
    }

    sciGearLadder = [NSString stringWithFormat:@"%lu gear(s) from %@: %@ — took %@",
                     (unsigned long)ladder.count,
                     [sources componentsJoinedByString:@" + "],
                     [ladder componentsJoinedByString:@", "],
                     bestIndex == NSNotFound ? @"none" : ladder[bestIndex]];

    // Every gear answered 0 (an unreadable type, or a list of something else): the ordinary chains still produce a file.
    if (!best || bestRate <= 0) return nil;

    // `playAddr` (a URL model) or `playURLList` (a plain array): whichever this build populated.
    id urlModel = nil;
    for (NSString *addr in @[@"playAddr", @"playURLList"]) {
        SEL selector = NSSelectorFromString(addr);
        if (![best respondsToSelector:selector]) continue;
        id value = ((id (*)(id, SEL))objc_msgSend)(best, selector);
        if (!value) continue;

        // An array here is already the list; anything else is a URL model to ask.
        if ([value isKindOfClass:[NSArray class]]) {
            NSURL *url = SCITTURLFromValue(value);
            if (url && SCITTURLLooksDownloadable(url)) {
                if (outVia) {
                    *outVia = [NSString stringWithFormat:@"bitrateModels[%.0f bps].%@",
                               bestRate, addr];
                }
                return url;
            }
            continue;
        }
        urlModel = value;
        break;
    }
    if (!urlModel) return nil;

    for (NSString *name in @[@"originURLList", @"URLList", @"urlList"]) {
        SEL selector = NSSelectorFromString(name);
        if (![urlModel respondsToSelector:selector]) continue;

        NSURL *url = SCITTURLFromValue(((id (*)(id, SEL))objc_msgSend)(urlModel, selector));
        if (!url || !SCITTURLLooksDownloadable(url)) continue;

        if (outVia) {
            *outVia = [NSString stringWithFormat:@"bitrateModels[%.0f bps].playAddr.%@",
                       bestRate, name];
        }
        return url;
    }

    return nil;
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

/// A usable download link: http(s), and never the music (a `.mp3` or a `-music-` host got in as a candidate once and made the report lie about
/// what was resolved). `NSURL URLWithString:` happily builds a URL out of an internal identifier that is not fetchable.
static BOOL SCITTURLLooksDownloadable(NSURL *url) {
    NSString *scheme = url.scheme.lowercaseString;
    if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) return NO;

    // Audio by its own address never belongs on the list.
    NSString *extension = url.pathExtension.lowercaseString;
    if ([@[@"mp3", @"m4a", @"aac", @"wav"] containsObject:extension]) return NO;
    if ([url.host.lowercaseString containsString:@"-music-"]) return NO;

    return YES;
}

+ (NSURL *)resolveURLForModel:(AWEAwemeModel *)model {
    if (!model) return nil;

    @try {
        // The aweme model's own chains, for a video whose `-video` is not populated yet when it is first shown: asked again by `+settledItemForModel:`
        // once the app has filled the model in. Confirmed against TikTok's own metadata (`MusicallyCore`), not a reference tweak's list, whose
        // `bestURLtoDownload`, `bitratePlayURL` and `downloadHDVideo:` are not in this build. `URLList` and `playURIString` are left out on purpose:
        // the first is the *sound's* list (every "success" was an audio-only file), the second answers a non-http(s) identifier.
        // Order of preference: `bitrateModels` (the HD ladder, read separately), `downloadNoWatermarkURL`, `downloadURL`, `h264DownloadURL`,
        // `playURL` (the streaming copy).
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

        // Every chain is run, not just up to the first that answers: one resolving is not the same as it resolving the video (`originURLList`
        // once answered reliably and every file it produced was audio only). The downloader gets all of them and the file picks the winner.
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

/// The post id belonging to the links about to be recorded.
static NSString *sciPendingItemID = nil;

/// The publish date, set where the model is in scope and read where the item is built (like the id and the origins).
static NSDate *sciPendingPosted = nil;
static NSString *sciPendingStats = nil;

/// Counted separately: "no date appeared" was true for four different reasons and one number could not say which.
static NSUInteger sciDateReads = 0;
static NSUInteger sciDateMisses = 0;

/// Which accessor produced each of the links about to be recorded.
static NSArray<NSString *> *sciPendingOrigins = nil;

static void SCITTAddResolvedList(NSArray<NSURL *> *urls) {
    if (!urls.count) return;
    NSURL *primary = urls.firstObject;

    // Same video seen twice -- a recycled cell rebound, a scroll back up -- moves
    // to the front rather than duplicating.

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

/// A photo post: its own entry, holding every picture. Not folded into `SCITTAddResolvedList`, which treats its array as alternative links to
/// one file (a six-picture post would save one picture and record a success).
///
/// The post's own sound: `AWEAwemeModel.music.playURL`, then `addedSoundMusicInfo` (a sound added after the fact, which the app plays when present).
static NSURL *SCITTAudioURLFromModel(id model) {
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

/// The video's region as a flag, from `-region` (confirmed on 46.4.0). Never throws a missing selector. (The like count that used to be read
/// beside it was removed on the owner's word: nothing here reads `-statistics` any more.)
static void SCITTCaptureStats(id model) {
    sciPendingStats = nil;
    if (!model) return;

    NSMutableArray<NSString *> *parts = [NSMutableArray array];
    SEL regionSel = NSSelectorFromString(@"region");
    id region = [model respondsToSelector:regionSel] ? ((id (*)(id, SEL))objc_msgSend)(model, regionSel) : nil;
    if ([region isKindOfClass:[NSString class]] && [region length]) [parts addObject:SCITTFlagFor(region)];

    sciPendingStats = parts.count ? [parts componentsJoinedByString:@"  "] : nil;
}

static void SCITTCapturePostedDate(id model) {
    sciPendingPosted = nil;
    // **Which video this capture is about, for every route** (it used to be set on the video route only, so a photo post's item could
    // not be told from its neighbours'). `+itemForModel:` finds the item by this, and a date label must never be read from "whatever
    // was captured last": the feed captures the videos around the visible one too.
    sciPendingItemID = nil;
    if (model) {
        SEL idSel = NSSelectorFromString(@"itemID");
        id identifier = [model respondsToSelector:idSel] ? ((id (*)(id, SEL))objc_msgSend)(model, idSel) : nil;
        if ([identifier isKindOfClass:[NSString class]] && [(NSString *)identifier length]) sciPendingItemID = identifier;
    }
    SCITTCaptureStats(model);
    if (!model) return;

    SEL createdSel = NSSelectorFromString(@"createTime");
    id created = [model respondsToSelector:createdSel]
        ? ((id (*)(id, SEL))objc_msgSend)(model, createdSel) : nil;

    if ([created isKindOfClass:[NSNumber class]] && [created doubleValue] > 0) {
        sciPendingPosted = [NSDate dateWithTimeIntervalSince1970:[created doubleValue]];
        sciDateReads++;
    } else {
        sciDateMisses++;
    }
}

static void SCITTAddPhotoPost(NSArray<NSArray<NSURL *> *> *photos, NSURL *audio) {
    if (!photos.count) return;
    NSURL *primary = photos.firstObject.firstObject;


    SCITTMediaItem *item = [[SCITTMediaItem alloc] init];
    item.url = primary;
    item.photoVariants = photos;
    item.itemID = sciPendingItemID;
    item.photoIndex = (sciPhotoIndex < photos.count) ? sciPhotoIndex : NSNotFound;
    item.audioURL = audio;

    // The same pending date and stats as `SCITTAddResolvedList`: a photo post does not go through that function (a list of pictures and a list of
    // alternative links to one file mean different things), and a value set in one place and consumed in two is only right when both consume it.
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

static void SCITTAddResolved(NSURL *url) {
    if (url) SCITTAddResolvedList(@[url]);
}

/// Every link this video model can offer. Nothing is preferred here: the ladder holds only the gears TikTok is streaming (one video had five,
/// the next exactly `comet_lowest_540_1`), so preferring it over `downloadNoWatermarkURL` would take the worse file. The downloader measures them.
static NSArray<NSURL *> *SCITTAllLinksForVideoModel(id videoModel, NSString **outVia,
                                                    NSArray<NSString *> **outOrigins) {
    if (!videoModel) return nil;

    NSMutableArray<NSURL *> *links = [NSMutableArray array];

    // Which accessor each link came from, kept beside it: size alone cannot tell a watermarked copy from a clean one (`downloadURL` is the
    // watermarked save copy and usually the largest file).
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

+ (void)refreshPhotoIndexFromController:(id)controller item:(SCITTMediaItem *)item {
    // The item of the video this controller shows, handed in: "the newest capture" is whichever neighbour was seen last.
    if (!controller || !item.photoURLs.count) return;

    // Read through each candidate's own type encoding (`currentIndex` is `Q` on the paging controller, `q` on the album model).
    NSArray<NSArray<NSString *> *> *routes = @[
        @[@"activePhotoAlbumController", @"currentIndex"],
        @[@"cachedPhotoAlbumController", @"currentIndex"],
        @[@"", @"photoClearModeCurrentPage"],
    ];

    for (NSArray<NSString *> *route in routes) {
        id target = controller;

        if (route.firstObject.length) {
            SEL hop = NSSelectorFromString(route.firstObject);
            if (![controller respondsToSelector:hop]) continue;
            target = ((id (*)(id, SEL))objc_msgSend)(controller, hop);
            if (!target) continue;
        }

        NSString *name = route.lastObject;
        SEL selector = NSSelectorFromString(name);
        if (![target respondsToSelector:selector]) continue;

        Method method = class_getInstanceMethod([target class], selector);
        const char *types = method ? method_getTypeEncoding(method) : NULL;
        if (!types) continue;

        NSUInteger index = NSNotFound;
        if (types[0] == 'Q') {
            index = (NSUInteger)((unsigned long long (*)(id, SEL))objc_msgSend)(target, selector);
        } else if (types[0] == 'q') {
            long long value = ((long long (*)(id, SEL))objc_msgSend)(target, selector);
            if (value >= 0) index = (NSUInteger)value;
        } else {
            // An encoding this does not recognise loses rather than being guessed at, the same rule
            // the bitrate read follows.
            continue;
        }

        if (index >= item.photoURLs.count) continue;

        item.photoIndex = index;
        sciPhotoIndex = index;
        sciPhotoIndexVia = [NSString stringWithFormat:@"%@%@ (%c)",
            route.firstObject.length ? [route.firstObject stringByAppendingString:@"."] : @"",
            name, types[0]];
        return;
    }

    sciPhotoIndexVia = @"nothing live answered";
}

+ (NSString *)photoOriginFor:(NSURL *)url {
    return url.absoluteString.length ? sciPhotoOriginByURL[url.absoluteString] : nil;
}

+ (NSString *)photoReport {
    if (!sciPhotoHolder) return @"no photo post seen yet";

    SCITTMediaItem *item = SCITTRecentFirst();

    return [NSString stringWithFormat:
        @"%@ → %@ ×%lu (%@) → %lu picture(s), up to %lu link(s) each; showing index %@ via %@; "
        @"VVIC replacement %@",
        sciPhotoHolder,
        sciPhotoListVia ?: @"no list accessor answered",
        (unsigned long)sciPhotoListCount,
        sciPhotoElement ?: @"empty",
        (unsigned long)sciPhotoResolved,
        (unsigned long)sciPhotoVariantCount,
        // Read off the item, not the static: the static is reset at the top of every resolution, while the item keeps the index the tap used.
        item.photoIndex == NSNotFound ? @"unknown" : @(item.photoIndex),
        sciPhotoIndexVia ?: @"not asked",
        sciPhotoVVICAsked ? @"asked" : @"absent"];
}

+ (NSString *)gearLadder {
    return sciGearLadder ?: @"no video has been asked for its gears yet this launch";
}

+ (void)captureSettledModel:(AWEAwemeModel *)model {
    if (!model) return;

    // The date, stats and id are set here, where the model is, once and before any branch: a pending value written on one path and read on
    // several is either missing or stale.
    SCITTCapturePostedDate(model);

    // Only ever called for a model the app has finished building and is showing (the feed cell's button), never from its `-init`: the same walk
    // there crashed the app in 0.12.0.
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
                sciPendingOrigins = origins;
                SEL idSel = NSSelectorFromString(@"itemID");
                id identifier = [model respondsToSelector:idSel]
                    ? ((id (*)(id, SEL))objc_msgSend)(model, idSel) : nil;
                sciPendingItemID = [identifier isKindOfClass:[NSString class]] ? identifier : nil;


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

/// When each video was last resolved and how many times, by its own id (or by address for a model with none). Main thread only: every caller is
/// a layout pass, a bind or a tap. Bounded: past 120 entries both are dropped, which costs one more resolution per video on screen.
static NSMutableDictionary<NSString *, NSNumber *> *sciResolveStamp = nil;
static NSMutableDictionary<NSString *, NSNumber *> *sciResolveTries = nil;

/// A video is resolved when it is *shown*, not when its data arrives: at most once straight away, again after 0.4 s while nothing came out
/// (the app fills a model in after handing it over), and twice more, 2 s apart, while its gears are still arriving. Never once per layout pass.
/// A tap resolves afresh (`+captureSettledModel:`). (Before 0.32.0 every model the feed parsed was walked the moment it existed.)
+ (SCITTMediaItem *)settledItemForModel:(id)model {
    if (!model) return nil;

    SEL idSel = NSSelectorFromString(@"itemID");
    id identifier = [model respondsToSelector:idSel] ? ((id (*)(id, SEL))objc_msgSend)(model, idSel) : nil;
    BOOL hasID = [identifier isKindOfClass:[NSString class]] && [(NSString *)identifier length];
    NSString *key = hasID ? identifier : [NSString stringWithFormat:@"%p", model];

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
    if (!model) return nil;
    SEL idSel = NSSelectorFromString(@"itemID");
    id identifier = [model respondsToSelector:idSel] ? ((id (*)(id, SEL))objc_msgSend)(model, idSel) : nil;
    if (![identifier isKindOfClass:[NSString class]] || ![(NSString *)identifier length]) return nil;
    for (SCITTMediaItem *item in SCITTRecentCopy()) {
        if ([item.itemID isEqualToString:identifier]) return item;
    }
    return nil;
}

+ (NSString *)lastAttemptState {
    if (!sciResolveAttempts) return @"nothing captured yet";

    // Successes first and prominently -- see the note beside sciResolveSuccesses for
    // why the last attempt's own text alone was actively misleading.
    NSMutableString *out = [NSMutableString stringWithFormat:@"%lu resolved of %lu tried",
        (unsigned long)sciResolveSuccesses, (unsigned long)sciResolveAttempts];

    if (sciWinningChain) {
        [out appendFormat:@"; via %@", sciWinningChain];
    }
    if (sciWinningURLShape) {
        [out appendFormat:@"; link %@", sciWinningURLShape];
    }
    [out appendFormat:@"; %lu kept", (unsigned long)SCITTRecentCopy().count];

    // The last attempt's own detail is kept, but only after the counts, and only when
    // nothing has ever succeeded -- once one chain works, two hundred lines about
    // models that were merely asked too early say nothing worth the space.
    if (!sciResolveSuccesses && sciLastAttemptState) {
        [out appendFormat:@" — last: %@", sciLastAttemptState];
    }

    return out;
}

+ (NSString *)candidateAccessorsOnAwemeModel {
    return [self accessorsOnClassNamed:@"AWEAwemeModel"
                              matching:@[@"video", @"play", @"url", @"media",
                                         @"cover", @"download", @"aweme"]];
}
/// Whether `name` passes the filter; an empty filter passes everything.
static BOOL SCITTNameMatches(NSString *name, NSArray<NSString *> *keywords) {
    if (!keywords.count) return YES;

    NSString *lower = name.lowercaseString;
    for (NSString *keyword in keywords) {
        if ([lower containsString:keyword.lowercaseString]) return YES;
    }
    return NO;
}


+ (NSString *)accessorsOnClassNamed:(NSString *)className
                            matching:(NSArray<NSString *> *)keywords {
    Class cls = NSClassFromString(className);
    if (!cls) return [NSString stringWithFormat:@"%@ not in this build", className];

    NSMutableOrderedSet<NSString *> *names = [NSMutableOrderedSet orderedSet];

    // The accessor may sit on a superclass rather than on the named class itself --
    // TikTok's own hierarchy is not something this project has a class dump of, so a
    // few levels up are read too rather than assuming it is declared exactly here.
    Class walk = cls;
    for (int depth = 0; walk && depth < 4; depth++) {
        unsigned int propCount = 0;
        objc_property_t *props = class_copyPropertyList(walk, &propCount);
        for (unsigned int i = 0; i < propCount; i++) {
            NSString *name = [NSString stringWithUTF8String:property_getName(props[i])];
            if (SCITTNameMatches(name, keywords)) [names addObject:name];
        }
        if (props) free(props);

        unsigned int methodCount = 0;
        Method *methods = class_copyMethodList(walk, &methodCount);
        for (unsigned int i = 0; i < methodCount; i++) {
            NSString *name = NSStringFromSelector(method_getName(methods[i]));
            if ([name containsString:@":"]) continue; // getters only, no arguments
            if (SCITTNameMatches(name, keywords)) [names addObject:name];
        }
        if (methods) free(methods);

        walk = class_getSuperclass(walk);
    }

    if (!names.count) {
        return keywords.count
            ? [NSString stringWithFormat:@"%@: nothing matches %@",
                className, [keywords componentsJoinedByString:@"/"]]
            : [NSString stringWithFormat:@"%@: no accessors at all", className];
    }
    return [[names array] componentsJoinedByString:@", "];
}

@end
