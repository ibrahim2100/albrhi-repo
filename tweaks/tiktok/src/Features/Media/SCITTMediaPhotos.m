//
//  SCITTMediaPhotos.m
//  Albrhi for TikTok
//
//  The pictures of a photo post and the album's live index.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTMediaInternal.h"

@implementation SCITTMedia (Photos)

static NSUInteger sciPhotoIndex = NSNotFound;

/// The photo chain, recorded as it is walked, so the report describes the walk that happened: a post that saves one picture of several loses the others.
static NSString *sciPhotoHolder = nil;
static NSString *sciPhotoListVia = nil;
static NSString *sciPhotoElement = nil;
static NSUInteger sciPhotoListCount = 0;
static NSUInteger sciPhotoResolved = 0;
static NSUInteger sciPhotoVariantCount = 0;

/// Whether the app's own VVIC-replacement flag was there to ask (a build without it is a different finding from one that answers with the same links).
static BOOL sciPhotoVVICAsked = NO;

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

/// The links this URL model gives when asked for something other than VVIC, through the app's own `needReplaceVVICFormat` flag.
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

/// The same picture asked for in a format the phone can read, by rewriting the CDN's own template.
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

/// The object that holds the pictures: the post's wrapper when the build has one, else the model itself.
static id SCITTPhotoHolderOf(id model) {
    for (NSString *wrapper in @[@"imagePostInfo", @"photoAlbum"]) {
        id wrapped = SCITTObjectAnswer(model, wrapper);
        if (wrapped) return wrapped;
    }
    return model;
}

/// The picture list of a holder, and the accessor that answered.
static NSArray *SCITTPhotoListOf(id holder, NSString **outVia) {
    for (NSString *name in @[@"photos", @"images", @"imageList", @"displayImageList"]) {
        id value = SCITTObjectAnswer(holder, name);
        if ([value isKindOfClass:[NSArray class]] && [(NSArray *)value count]) {
            if (outVia) *outVia = name;
            return value;
        }
    }
    return nil;
}

static void SCITTAddVariant(NSMutableArray<NSURL *> *variants, NSURL *url, NSString *origin) {
    if (!url || [variants containsObject:url]) return;
    [variants addObject:url];
    SCITTRecordPhotoOrigin(url, origin);
}

/// Every link one picture is offered under, in preference order: the picture as posted and the other clean copies first, watermarked copies last
/// (the saver walks the list until something decodes), then the app's own VVIC replacements, then guessed template rewrites.
static NSArray<NSURL *> *SCITTVariantsOfPicture(id picture) {
    NSMutableArray<NSURL *> *variants = [NSMutableArray array];

    for (NSString *accessor in @[@"originPhotoURL", @"photoRankedURLModels", @"dynamicImageURL", @"lightURLModel", @"localURLModel",
                                 @"darkURLModel", @"displayImage", @"thumbnailPhotoURL", @"ownerWatermarkedPhotoURL", @"userWatermarkedPhotoURL"]) {
        id answer = SCITTObjectAnswer(picture, accessor);
        NSArray *urlModels = [answer isKindOfClass:[NSArray class]] ? answer : (answer ? @[answer] : @[]);

        for (id urlModel in urlModels) {
            for (NSString *listName in @[@"originURLList", @"URLList", @"urlList"]) {
                if (![urlModel respondsToSelector:NSSelectorFromString(listName)]) continue;
                NSURL *url = SCITTURLFromValue(SCITTObjectAnswer(urlModel, listName));
                if (url && SCITTURLLooksDownloadable(url)) SCITTAddVariant(variants, url, accessor);
                break;
            }
            for (NSURL *replaced in SCITTVVICReplacementURLs(urlModel)) {
                SCITTAddVariant(variants, replaced, [accessor stringByAppendingString:@" (VVIC replaced)"]);
            }
        }
    }

    for (NSURL *known in [variants copy]) {
        for (NSURL *rewritten in SCITTRewrittenPictureURLs(known)) SCITTAddVariant(variants, rewritten, @"template rewrite");
    }
    return variants;
}

/// Every picture of a photo post, in order, one array of links per picture; nil for an ordinary video. Records the walk for the Status report.
NSArray<NSArray<NSURL *> *> *SCITTPhotoURLsFromModel(id model) {
    if (!model) return nil;

    id holder = SCITTPhotoHolderOf(model);
    sciPhotoIndex = NSNotFound;
    SEL currentIndex = NSSelectorFromString(@"currentIndex");
    if (holder != model && [holder respondsToSelector:currentIndex]) {
        NSInteger index = ((NSInteger (*)(id, SEL))objc_msgSend)(holder, currentIndex);
        if (index >= 0) sciPhotoIndex = (NSUInteger)index;
    }

    NSString *via = nil;
    NSArray *list = SCITTPhotoListOf(holder, &via);
    if (!list.count) return nil;

    NSMutableArray<NSArray<NSURL *> *> *groups = [NSMutableArray array];
    for (id picture in list) {
        NSArray<NSURL *> *variants = SCITTVariantsOfPicture(picture);
        if (variants.count) [groups addObject:variants];
    }
    if (!groups.count) return nil;

    sciPhotoHolder = NSStringFromClass([holder class]);
    sciPhotoListVia = via;
    sciPhotoListCount = list.count;
    sciPhotoElement = NSStringFromClass([list.firstObject class]);
    sciPhotoResolved = groups.count;
    sciPhotoVariantCount = 0;
    for (NSArray<NSURL *> *group in groups) sciPhotoVariantCount = MAX(sciPhotoVariantCount, group.count);
    return groups;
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


NSUInteger SCITTPhotoIndexOfLastWalk(void) { return sciPhotoIndex; }


@end
