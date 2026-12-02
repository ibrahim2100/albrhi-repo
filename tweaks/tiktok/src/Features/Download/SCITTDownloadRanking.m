//
//  SCITTDownloadRanking.m
//  Albrhi for TikTok
//
//  Measuring candidate links and ordering them, largest clean video first.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTDownloadInternal.h"
#import "../../Localization/SCILocalize.h"
#import "../../SCILog.h"
#import "../../Prefs.h"
#import "../../UI/SCITTToast.h"
#import "../../UI/SCITTSheet.h"
#import <Photos/Photos.h>
#import <AVFoundation/AVFoundation.h>
#import <ImageIO/ImageIO.h>

/// Headers a plain `NSURLSession` request does not send: the external HD service declined a request that does not look like a browser's.
void SCITTAddBrowserHeaders(NSMutableURLRequest *request) {
    [request setValue:@"Mozilla/5.0 (iPhone; CPU iPhone OS 16_1 like Mac OS X) AppleWebKit/605.1.15"
                       " (KHTML, like Gecko) Version/16.1 Mobile/15E148 Safari/604.1"
   forHTTPHeaderField:@"User-Agent"];
    [request setValue:@"*/*" forHTTPHeaderField:@"Accept"];
}

/// Asks the external service for its HD link, or nil.
NSURL *SCITTExternalHDLink(NSString *identifier) {
    NSString *address = [NSString stringWithFormat:
        @"https://tikwm.com/api/?url=https://www.tiktok.com/@/video/%@&hd=1", identifier];

    NSURL *endpoint = [NSURL URLWithString:address];
    if (!endpoint) return nil;

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:endpoint];
    request.timeoutInterval = 12;
    SCITTAddBrowserHeaders(request);

    __block NSURL *resolved = nil;
    dispatch_semaphore_t wait = dispatch_semaphore_create(0);

    NSURLSessionDataTask *task = [[NSURLSession sharedSession]
        dataTaskWithRequest:request
          completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        if (data.length) {
            id json = [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL];
            id payload = [json isKindOfClass:[NSDictionary class]] ? json[@"data"] : nil;

            if ([payload isKindOfClass:[NSDictionary class]]) {
                for (NSString *key in @[@"hdplay", @"play"]) {
                    NSString *link = payload[key];
                    if ([link isKindOfClass:[NSString class]] && link.length) {
                        resolved = [NSURL URLWithString:link];
                        if (resolved) break;
                    }
                }
            }
        }
        dispatch_semaphore_signal(wait);
    }];
    SCITTTrack(task);
    [task resume];

    dispatch_semaphore_wait(wait, dispatch_time(DISPATCH_TIME_NOW, 15ull * NSEC_PER_SEC));
    return resolved;
}

long long SCITTMeasure(NSURL *url, NSString **outKind) {
    if (!url) return 0;

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.HTTPMethod = @"HEAD";
    request.timeoutInterval = 8;
    SCITTAddBrowserHeaders(request);

    __block long long length = 0;
    __block NSString *kind = nil;
    dispatch_semaphore_t wait = dispatch_semaphore_create(0);

    NSURLSessionDataTask *task = [[NSURLSession sharedSession]
        dataTaskWithRequest:request
          completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = [response isKindOfClass:[NSHTTPURLResponse class]]
            ? (NSHTTPURLResponse *)response : nil;
        if (http.statusCode >= 200 && http.statusCode < 300) {
            length = response.expectedContentLength;

            kind = response.MIMEType.lowercaseString;
        }
        dispatch_semaphore_signal(wait);
    }];
    SCITTTrack(task);
    [task resume];

    dispatch_semaphore_wait(wait, dispatch_time(DISPATCH_TIME_NOW, 10ull * NSEC_PER_SEC));

    if (outKind) *outKind = kind;
    return length > 0 ? length : 0;
}

/// The same question asked a second way, for servers that refuse HEAD: a one-byte range GET answers.
long long SCITTMeasureByRange(NSURL *url, NSString **outKind) {
    if (!url) return 0;

    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 8;
    [request setValue:@"bytes=0-0" forHTTPHeaderField:@"Range"];
    SCITTAddBrowserHeaders(request);

    __block long long length = 0;
    __block NSString *kind = nil;
    dispatch_semaphore_t wait = dispatch_semaphore_create(0);

    NSURLSessionDataTask *task = [[NSURLSession sharedSession]
        dataTaskWithRequest:request
          completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = [response isKindOfClass:[NSHTTPURLResponse class]]
            ? (NSHTTPURLResponse *)response : nil;
        if (http.statusCode >= 200 && http.statusCode < 300) {
            kind = response.MIMEType.lowercaseString;

            NSString *range = http.allHeaderFields[@"Content-Range"];
            NSString *total = [[range componentsSeparatedByString:@"/"] lastObject];
            length = total.longLongValue;

            // A server that ignores the range and sends the file answers the question too.
            if (length <= 0 && response.expectedContentLength > 0) {
                length = response.expectedContentLength;
            }
        }
        dispatch_semaphore_signal(wait);
    }];
    SCITTTrack(task);
    [task resume];

    dispatch_semaphore_wait(wait, dispatch_time(DISPATCH_TIME_NOW, 12ull * NSEC_PER_SEC));

    if (outKind) *outKind = kind;
    return length > 0 ? length : 0;
}

/// How a candidate ranks before its size is looked at: 2 answered as video, 1 would not say, 0 answered as audio. Audio never wins on size, and
/// a link whose server refuses HEAD still outranks it.
// host-test:begin kindrank
static NSInteger SCITTKindRank(NSString *kind, NSURL *url) {
    NSString *extension = url.pathExtension.lowercaseString;

    if ([kind hasPrefix:@"audio/"] ||
        [@[@"mp3", @"m4a", @"aac", @"wav"] containsObject:extension]) return 0;

    if ([kind hasPrefix:@"video/"] ||
        [@[@"mp4", @"mov", @"m4v"] containsObject:extension]) return 2;

    return 1;
}

// host-test:end kindrank

/// The last measurement, for the settings screen.
static NSString *sciMeasured = nil;

NSString *SCITTMeasuredReport(void) {
    return sciMeasured ?: @"nothing measured yet this launch";
}

/// Whether a link should lose to a smaller one from a better source: `downloadURL` is the watermarked save copy and usually the largest, and
/// `h264DownloadURL` is a compatibility transcode (`AWEVideoBSModel` declares `codec` and `isBytevc1`; H.264 needs far more bits for the same
/// picture, so a larger H.264 and a smaller HEVC file are not comparable). Size has answered the wrong question three times: audio, watermark, codec.
// host-test:begin demoted
static BOOL SCITTOriginIsDemoted(NSString *origin) {
    return [origin isEqualToString:@"downloadURL"] || [origin isEqualToString:@"h264DownloadURL"];
}

// host-test:end demoted


@implementation SCITTDownload (Ranking)

/// Reorders an item's candidate links so the largest file is tried first (off the main thread, skipped for a single link).
+ (NSArray<NSURL *> *)orderByMeasuredSize:(NSArray<NSURL *> *)links
                                 origins:(NSArray<NSString *> *)origins {
    if (links.count < 2) return links;

    NSMutableArray<NSURL *> *measured = [NSMutableArray array];
    NSMutableDictionary<NSURL *, NSNumber *> *sizes = [NSMutableDictionary dictionary];
    NSMutableDictionary<NSURL *, NSNumber *> *ranks = [NSMutableDictionary dictionary];
    NSMutableArray<NSString *> *report = [NSMutableArray array];

    for (NSURL *url in links) {
        NSString *kind = nil;
        long long size = SCITTMeasure(url, &kind);
        if (size <= 0) {
            NSString *rangeKind = nil;
            size = SCITTMeasureByRange(url, &rangeKind);
            if (rangeKind.length) kind = rangeKind;
        }
        NSInteger rank = SCITTKindRank(kind, url);

        NSUInteger index = [links indexOfObjectIdenticalTo:url];
        NSString *origin = index < origins.count ? origins[index] : nil;
        if (rank == 2 && SCITTOriginIsDemoted(origin)) rank = 1;

        if ([origin isEqualToString:@"tikwm HD"] && size > 0) rank = 3;

        sizes[url] = @(size);
        ranks[url] = @(rank);
        [measured addObject:url];
        [report addObject:[NSString stringWithFormat:@"%@ %.1f MB %@",
                           url.path.lastPathComponent ?: @"?", size / 1048576.0,
                           origin ?: (kind ?: @"?")]];
    }

    [measured sortUsingComparator:^NSComparisonResult(NSURL *a, NSURL *b) {
        if (![ranks[a] isEqual:ranks[b]]) return [ranks[b] compare:ranks[a]];
        return [sizes[b] compare:sizes[a]];
    }];

    sciMeasured = [NSString stringWithFormat:@"%@ — took %@",
                   [report componentsJoinedByString:@", "],
                   measured.firstObject.path.lastPathComponent ?: @"?"];

    return measured;
}


@end
