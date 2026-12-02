//
//  SCITTMediaProbe.m
//  Albrhi for TikTok
//
//  The counters and accessor dumps of the Status report.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTMediaInternal.h"

NSString *sciLastAttemptState = nil;

/// Successes and the winning chain are kept apart from the last attempt: the last attempt is nearly always a model asked too early.
NSUInteger sciResolveSuccesses = 0;
NSUInteger sciResolveAttempts = 0;
NSString *sciWinningChain = nil;

/// The kind of link that won, as host plus last path component: tells a music CDN from a video CDN without putting a signed URL in a report.
NSString *sciWinningURLShape = nil;

NSString *SCITTURLShape(NSURL *url) {
    if (!url) return @"nil";
    return [NSString stringWithFormat:@"%@/…/%@",
        url.host ?: @"?", url.lastPathComponent ?: @"?"];
}

@implementation SCITTMedia (Probe)

+ (NSString *)lastAttemptState {
    if (!sciResolveAttempts) return @"nothing captured yet";

    NSMutableString *out = [NSMutableString stringWithFormat:@"%lu resolved of %lu tried",
        (unsigned long)sciResolveSuccesses, (unsigned long)sciResolveAttempts];

    if (sciWinningChain) {
        [out appendFormat:@"; via %@", sciWinningChain];
    }
    if (sciWinningURLShape) {
        [out appendFormat:@"; link %@", sciWinningURLShape];
    }
    [out appendFormat:@"; %lu kept", (unsigned long)SCITTRecentCopy().count];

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
