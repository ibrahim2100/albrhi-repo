#import "SCITTDownload.h"
#import "../../Localization/SCILocalize.h"
#import "../../SCILog.h"
#import <ImageIO/ImageIO.h>
#import "../../UI/SCITTToast.h"
#import "../../UI/SCITTSheet.h"
#import "SCITTStillVideo.h"
#import "../../Prefs.h"
#import <UIKit/UIKit.h>
#import <Photos/Photos.h>
#import <AVFoundation/AVFoundation.h>

@interface SCITTDownload () <NSURLSessionDownloadDelegate>
@property (nonatomic, strong) SCITTMediaItem *item;
@property (nonatomic, strong) NSURLSession *session;

/// Which of `item.candidates` is being fetched, and what the ones already tried
/// turned out to be -- so a give-up message can name every link it rejected rather
/// than only the last.
@property (nonatomic, assign) NSUInteger candidateIndex;
@property (nonatomic, strong) NSMutableArray<NSString *> *rejected;

/// Set by `+cancelAll` and read by every callback that could still arrive: a cancelled transfer must never fetch a next candidate,
/// import a file or put the banner back.
@property (nonatomic, assign) BOOL cancelled;
@end

/// Kept alive by hand while it runs -- an NSURLSession retains its delegate, but
/// nothing retains the object here, so without this it is released the moment +save:
/// returns and the download stops with no error and no callback. Locket's and X's own
/// downloaders keep the same set for the same reason.
static NSMutableSet<SCITTDownload *> *_running = nil;

/// What the last save attempt did, in the words of whatever refused it (a 403, a Photos refusal and a zero-byte 200 all read "couldn't save").
static NSString *sciLastDownloadState = nil;

/// When it happened: a stale record was once read as a fresh one (three releases of misdiagnosis on a line that had not changed).
static NSDate *sciLastDownloadAt = nil;

void SCITTRecordDownload(NSString *state) {
    sciLastDownloadState = state;
    sciLastDownloadAt = [NSDate date];
    SCILogV(@"download: %@", state);
}

NSString *SCITTDownloadReport(void) {
    if (!sciLastDownloadState) return @"nothing saved yet this launch";

    NSTimeInterval ago = [[NSDate date] timeIntervalSinceDate:sciLastDownloadAt];
    return [NSString stringWithFormat:@"%@ (%.0fs ago)", sciLastDownloadState, ago];
}

/// Cancelling: one banner, so one thing to cancel. Each operation notes the epoch when it begins; cancelling bumps it, and every stage after a
/// wait asks whether its epoch is still current, so "cancelled" is real rather than a banner over a transfer that saves anyway. Requests on a
/// shared session are registered in a weak table and cancelled (which wakes a waiting semaphore); video transfers own their session.
static NSUInteger sciCancelEpoch = 0;
static NSHashTable<NSURLSessionTask *> *sciTrackedTasks = nil;

static NSUInteger SCITTEpoch(void) {
    @synchronized ([SCITTDownload class]) { return sciCancelEpoch; }
}

static BOOL SCITTCancelledSince(NSUInteger epoch) {
    return SCITTEpoch() != epoch;
}

static void SCITTTrack(NSURLSessionTask *task) {
    @synchronized ([SCITTDownload class]) {
        if (!sciTrackedTasks) sciTrackedTasks = [NSHashTable weakObjectsHashTable];
        [sciTrackedTasks addObject:task];
    }
}

@implementation SCITTDownload

/// Stops everything that is running, and tells the banner. Called from the banner's cancel button, on the main thread.
+ (void)cancelAll {
    NSArray<NSURLSessionTask *> *tasks = nil;
    NSArray<SCITTDownload *> *running = nil;

    @synchronized ([SCITTDownload class]) {
        sciCancelEpoch++;
        tasks = sciTrackedTasks.allObjects;
        [sciTrackedTasks removeAllObjects];
    }
    if (_running) {
        @synchronized (_running) {
            running = [_running allObjects];
            [_running removeAllObjects];
        }
    }

    for (SCITTDownload *download in running) {
        download.cancelled = YES;
        [download.session invalidateAndCancel];
    }
    for (NSURLSessionTask *task in tasks) [task cancel];

    SCITTRecordDownload([NSString stringWithFormat:@"cancelled by the person (%lu transfer(s), %lu request(s) stopped)",
                         (unsigned long)running.count, (unsigned long)tasks.count]);
    [SCITTToast finishCancelledWithText:SCILocalized(@"save_cancelled")];
}

/// Saves every picture of a photo post, in order, on a background queue (+dataWithContentsOfURL: blocks per picture). Each picture is
/// imported in its own change block so one failure does not discard the post; the counter reports both numbers ("saved 6 of 8").

+ (void)askThenSavePhotos:(SCITTMediaItem *)item {
    NSArray<NSArray<NSURL *> *> *all = item.photoVariants;
    if (!all.count) return;

    NSUInteger index = (item.photoIndex < all.count) ? item.photoIndex : 0;
    NSArray<NSURL *> *current = all[index];

    // **One picture is still a question now, and that is the change.** It used to save immediately
    // whenever the post had a single image, because the only question then was "this one or all of
    // them" and there was nothing to choose between. There is now: the post's sound can be laid
    // over the picture and saved as a clip, which is a real choice about a one-picture post too.
    if (all.count < 2) {
        [self offerAudioForPicture:current item:item];
        return;
    }

    if (![SCITTSheet canPresent]) {
        // Nowhere to ask. Saving the one on screen is the conservative answer: a post of sixteen
        // arriving whole in Photos unasked is the complaint this exists to answer, and one more tap
        // gets the rest.
        [self savePhotos:@[current]];
        return;
    }

    NSString *allTitle = [NSString stringWithFormat:SCILocalized(@"photos_save_all"),
                          (unsigned long)all.count];

    [SCITTSheet showTitle:SCILocalized(@"photos_ask_title")
                  message:[NSString stringWithFormat:SCILocalized(@"photos_ask_message"),
                              (unsigned long)(index + 1), (unsigned long)all.count]
                   symbol:@"photo.stack"
                  actions:@[
        [SCITTSheetAction title:SCILocalized(@"photos_save_this")
                         symbol:@"photo"
                        primary:YES
                        handler:^{ [self offerAudioForPicture:current item:item]; }],
        [SCITTSheetAction title:allTitle
                         symbol:@"square.stack.3d.down.right"
                        primary:NO
                        handler:^{ [self savePhotos:all]; }],
    ]
                   cancel:SCILocalized(@"photos_cancel")];
}

/// Offers the post's sound over one picture, and saves the picture plainly if the answer is no. The offer is only made when there is a sound.
/// (A format string is a callee: `%.0f` with an `int` literal read every clip as "0 seconds".)
+ (void)offerAudioForPicture:(NSArray<NSURL *> *)picture item:(SCITTMediaItem *)item {
    if (!item.audioURL || !SCIPrefEnabled(SCIPrefPhotoAudio) || ![SCITTSheet canPresent]) {
        [self savePhotos:@[picture]];
        return;
    }

    [SCITTSheet showTitle:SCILocalized(@"audio_ask_title")
                  message:SCILocalized(@"audio_ask_message")
                   symbol:@"music.note"
                  actions:@[
        [SCITTSheetAction title:[NSString stringWithFormat:SCILocalized(@"audio_seconds"), (double)10]
                         symbol:nil primary:NO
                        handler:^{ [self saveClipFromPicture:picture item:item seconds:10]; }],
        [SCITTSheetAction title:[NSString stringWithFormat:SCILocalized(@"audio_seconds"), (double)30]
                         symbol:nil primary:YES
                        handler:^{ [self saveClipFromPicture:picture item:item seconds:30]; }],
        [SCITTSheetAction title:SCILocalized(@"audio_minute")
                         symbol:nil primary:NO
                        handler:^{ [self saveClipFromPicture:picture item:item seconds:60]; }],
        [SCITTSheetAction title:SCILocalized(@"audio_picture_only")
                         symbol:@"photo" primary:NO
                        handler:^{ [self savePhotos:@[picture]]; }],
    ]
                   cancel:SCILocalized(@"photos_cancel")];
}

/// The measured byte length of a link, or 0 if it will not say. A name is a claim about a file; `Content-Length` is the file.
static void SCITTArmCancel(void) {
    [SCITTToast setCancelHandler:^{ [SCITTDownload cancelAll]; }];
}

/// Headers a plain `NSURLSession` request does not send: the external HD service declined a request that does not look like a browser's;
/// TikTok's own CDN does not mind, so every measurement carries them.
static void SCITTAddBrowserHeaders(NSMutableURLRequest *request) {
    [request setValue:@"Mozilla/5.0 (iPhone; CPU iPhone OS 16_1 like Mac OS X) AppleWebKit/605.1.15"
                       " (KHTML, like Gecko) Version/16.1 Mobile/15E148 Safari/604.1"
   forHTTPHeaderField:@"User-Agent"];
    [request setValue:@"*/*" forHTTPHeaderField:@"Accept"];
}

/// Asks the external service for its HD link, or nil. The service is an API, not an endpoint: one JSON request names the links, and the
/// `…/hdplay/<id>.mp4` shortcut only works afterwards. On the one video measured, `hd_size` was byte for byte the file already downloaded
/// internally, so the route is not always better, and it tells a third party what is being watched: off by default.
static NSURL *SCITTExternalHDLink(NSString *identifier) {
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
                // `hdplay` first, then the plain copy: both are watermark-free there, and the
                // second is still better than nothing when a post has no HD variant at all.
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

static long long SCITTMeasure(NSURL *url, NSString **outKind) {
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

            // **The type was in the response all along and 0.14.0 threw it away.** Measuring
            // by size alone chose a 0.9 MB `audio/mpeg` over an .mp4 whose HEAD was refused --
            // saving the music, which this project has already recorded as worse than saving
            // nothing. Size only ever settles a tie *between videos*.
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

/// The same question asked a second way, for servers that refuse HEAD: a one-byte range GET answers, and `Content-Range: bytes 0-0/12345`
/// gives the total (a refused HEAD was scoring zero and sinking the external HD link the user had switched on).
static long long SCITTMeasureByRange(NSURL *url, NSString **outKind) {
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

/// Reorders an item's candidate links so the largest file is tried first (off the main thread, skipped for a single link). TikTok populates the
/// ladder only with the gears it is streaming (five gears up to 720 on one video, a single `comet_lowest_540_1` on the next), so neither the
/// ladder nor `downloadNoWatermarkURL` is reliably better; the byte count is.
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

        // A clean video outranks a watermarked one whatever the sizes say; among equals, size decides. The index is the loop's own, never
        // `-indexOfObject:` (it mislabelled every link once the external address was inserted at the front): a parallel array is walked in lockstep.
        NSUInteger index = [links indexOfObjectIdenticalTo:url];
        NSString *origin = index < origins.count ? origins[index] : nil;
        if (rank == 2 && SCITTOriginIsDemoted(origin)) rank = 1;

        // Switching the external HD source on is a request for *that source*, not a hint to be
        // outvoted by an internal link that happens to measure larger. It ranks above them all
        // when it answers at all — and when it does not answer, it keeps its ordinary rank and
        // loses on the merits, so a service that is down costs the download nothing.
        if ([origin isEqualToString:@"tikwm HD"] && size > 0) rank = 3;

        sizes[url] = @(size);
        ranks[url] = @(rank);
        [measured addObject:url];
        [report addObject:[NSString stringWithFormat:@"%@ %.1f MB %@",
                           url.path.lastPathComponent ?: @"?", size / 1048576.0,
                           origin ?: (kind ?: @"?")]];
    }

    // Kind first, size second. A bigger audio file is still the wrong file, and a bigger
    // watermarked file is still a watermarked file.
    [measured sortUsingComparator:^NSComparisonResult(NSURL *a, NSURL *b) {
        if (![ranks[a] isEqual:ranks[b]]) return [ranks[b] compare:ranks[a]];
        return [sizes[b] compare:sizes[a]];
    }];

    // A link that would not answer scores 0 and sinks to the bottom rather than being dropped:
    // a server that refuses HEAD still serves GET, and losing a working link to a measurement
    // that failed would be the same class of mistake as hiding the button when a lookup
    // returned nil.
    sciMeasured = [NSString stringWithFormat:@"%@ — took %@",
                   [report componentsJoinedByString:@", "],
                   measured.firstObject.path.lastPathComponent ?: @"?"];

    return measured;
}

+ (UIViewController *)topViewController {
    UIView *host = [self host];
    UIViewController *controller = host.window.rootViewController;
    while (controller.presentedViewController) controller = controller.presentedViewController;
    return controller;
}

/// One change request, run and waited on (Photos serialises them anyway, and eight fired at once complete in a random order).
static BOOL SCITTPerformPhotoChange(void (^changes)(void), NSString **outError) {
    __block BOOL ok = NO;
    __block NSString *failure = nil;

    dispatch_semaphore_t wait = dispatch_semaphore_create(0);

    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:changes
                                      completionHandler:^(BOOL success, NSError *error) {
        ok = success;
        if (!success) failure = error.localizedDescription;
        dispatch_semaphore_signal(wait);
    }];

    dispatch_semaphore_wait(wait, dispatch_time(DISPATCH_TIME_NOW, 30ull * NSEC_PER_SEC));

    if (outError) *outError = failure;
    return ok;
}

/// What a blob of bytes is, from its own signature. The two non-image answers matter as much as the image ones: a CDN that refuses a request
/// answers HTML or JSON, which arrives as a successful download of something that is not a picture.
static NSString *SCITTSniffImageKind(NSData *data) {
    if (data.length < 12) return @"empty or truncated";

    const unsigned char *b = (const unsigned char *)data.bytes;

    if (b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) return @"JPEG";
    if (b[0] == 0x89 && b[1] == 'P' && b[2] == 'N' && b[3] == 'G') return @"PNG";
    if (!memcmp(b, "GIF8", 4)) return @"GIF";
    if (!memcmp(b, "RIFF", 4) && !memcmp(b + 8, "WEBP", 4)) return @"WebP";
    // HEIC and its relatives: an ISO base-media file whose brand sits after the box length.
    if (!memcmp(b + 4, "ftyp", 4)) {
        if (!memcmp(b + 8, "heic", 4) || !memcmp(b + 8, "heix", 4) ||
            !memcmp(b + 8, "mif1", 4) || !memcmp(b + 8, "msf1", 4)) return @"HEIC";
        return [NSString stringWithFormat:@"ISO media (%.4s)", (const char *)(b + 8)];
    }
    if (b[0] == '<') return @"HTML or XML — not an image";
    if (b[0] == '{' || b[0] == '[') return @"JSON — not an image";

    return [NSString stringWithFormat:@"unknown (%02x %02x %02x %02x)", b[0], b[1], b[2], b[3]];
}

/// The picture these bytes hold, or nil when nothing on this phone can read them. `UIImage` and `ImageIO` are two different answers: `UIImage`
/// declines formats the system can decode. When both refuse (a VVC still), the caller's business is the next link, not an error message.
static UIImage *SCITTDecodePicture(NSData *data) {
    if (!data.length) return nil;

    UIImage *image = [UIImage imageWithData:data];
    if (image) return image;

    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (!source) return nil;

    CGImageRef decoded = CGImageSourceCreateImageAtIndex(source, 0, NULL);
    if (decoded) {
        image = [UIImage imageWithCGImage:decoded];
        CGImageRelease(decoded);
    }
    CFRelease(source);
    return image;
}

/// The file extension Photos needs to infer the type, or nil when the bytes are not a picture.
static NSString *SCITTExtensionForImageKind(NSString *kind) {
    if ([kind isEqualToString:@"JPEG"]) return @"jpg";
    if ([kind isEqualToString:@"PNG"]) return @"png";
    if ([kind isEqualToString:@"GIF"]) return @"gif";
    if ([kind isEqualToString:@"WebP"]) return @"webp";
    if ([kind isEqualToString:@"HEIC"]) return @"heic";
    return nil;
}

/// Downloads one picture and says what happened when it does not arrive. `+dataWithContentsOfURL:` cannot report an HTTP status (a 403 page
/// and a photograph are both "some bytes") and sends no useful headers.
static NSData *SCITTFetchPhoto(NSURL *url, NSString **outNote) {
    NSMutableURLRequest *request = [NSMutableURLRequest requestWithURL:url];
    request.timeoutInterval = 20;
    SCITTAddBrowserHeaders(request);

    __block NSData *body = nil;
    __block NSString *note = nil;

    dispatch_semaphore_t wait = dispatch_semaphore_create(0);
    NSURLSessionDataTask *task = [[NSURLSession sharedSession]
        dataTaskWithRequest:request
          completionHandler:^(NSData *data, NSURLResponse *response, NSError *error) {
        NSHTTPURLResponse *http = [response isKindOfClass:[NSHTTPURLResponse class]]
            ? (NSHTTPURLResponse *)response : nil;

        if (error) {
            note = error.localizedDescription;
        } else if (http && (http.statusCode < 200 || http.statusCode > 299)) {
            note = [NSString stringWithFormat:@"HTTP %ld (%@)",
                    (long)http.statusCode, http.MIMEType ?: @"no type"];
        } else if (!data.length) {
            note = @"empty response";
        } else {
            body = data;
            note = [NSString stringWithFormat:@"HTTP %ld, %@",
                    (long)(http ? http.statusCode : 200), http.MIMEType ?: @"no type"];
        }
        dispatch_semaphore_signal(wait);
    }];

    SCITTTrack(task);
    [task resume];
    dispatch_semaphore_wait(wait, dispatch_time(DISPATCH_TIME_NOW, 25ull * NSEC_PER_SEC));

    if (outNote) *outNote = note ?: @"timed out";
    return body;
}

/// The post's sound on disk with an extension `AVURLAsset` can act on: TikTok's music links carry no extension, and AVFoundation picks its
/// parser by it, so the first bytes name the container.
static NSURL *SCITTStageAudio(NSURL *remote) {
    if (!remote) return nil;

    NSString *note = nil;
    NSData *data = SCITTFetchPhoto(remote, &note);
    if (!data.length) {
        SCILogV(@"clip audio: %@", note ?: @"nothing arrived");
        return nil;
    }

    NSString *extension = @"mp3";
    const unsigned char *b = (const unsigned char *)data.bytes;
    if (data.length > 12) {
        if (!memcmp(b + 4, "ftyp", 4)) extension = @"m4a";
        else if (!memcmp(b, "ID3", 3) || (b[0] == 0xFF && (b[1] & 0xE0) == 0xE0)) extension = @"mp3";
        else if (!memcmp(b, "OggS", 4)) extension = @"ogg";
        else if (!memcmp(b, "RIFF", 4)) extension = @"wav";
    }

    NSURL *file = [NSURL fileURLWithPath:
        [NSTemporaryDirectory() stringByAppendingPathComponent:
            [NSString stringWithFormat:@"albrhi-sound-%@.%@", [[NSUUID UUID] UUIDString], extension]]];

    return [data writeToURL:file atomically:YES] ? file : nil;
}

/// An animated WebP as an animated GIF, or nil when the bytes are one picture or unreadable. Photos stores neither an animated WebP nor a
/// moving one from a re-encode (a two-second sticker arrived as frame 0); ImageIO reads every frame (iOS 14+) and writes a GIF. A GIF has 256
/// colours, a real loss the report names.
// host-test:begin animatedgif
static NSData *SCITTAnimatedGIFFromWebP(NSData *data) {
    CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
    if (!source) return nil;

    size_t frames = CGImageSourceGetCount(source);
    if (frames < 2) {
        CFRelease(source);
        return nil;
    }

    NSMutableData *out = [NSMutableData data];
    CGImageDestinationRef destination = CGImageDestinationCreateWithData((__bridge CFMutableDataRef)out,
                                                                          CFSTR("com.compuserve.gif"), frames, NULL);
    if (!destination) {
        CFRelease(source);
        return nil;
    }

    CGImageDestinationSetProperties(destination, (__bridge CFDictionaryRef)@{
        (__bridge NSString *)kCGImagePropertyGIFDictionary: @{ (__bridge NSString *)kCGImagePropertyGIFLoopCount: @0 },
    });

    BOOL any = NO;
    for (size_t i = 0; i < frames; i++) {
        CGImageRef frame = CGImageSourceCreateImageAtIndex(source, i, NULL);
        if (!frame) continue;

        double delay = 0.1;
        NSDictionary *properties = CFBridgingRelease(CGImageSourceCopyPropertiesAtIndex(source, i, NULL));
        NSDictionary *webp = properties[(__bridge NSString *)kCGImagePropertyWebPDictionary];
        NSNumber *given = webp[(__bridge NSString *)kCGImagePropertyWebPUnclampedDelayTime] ?: webp[(__bridge NSString *)kCGImagePropertyWebPDelayTime];
        // A browser treats a delay under 20 ms as 100 ms, and so does every GIF player: a frame at 0 would be skipped or race.
        if ([given isKindOfClass:[NSNumber class]] && given.doubleValue >= 0.02) delay = given.doubleValue;

        CGImageDestinationAddImage(destination, frame, (__bridge CFDictionaryRef)@{
            (__bridge NSString *)kCGImagePropertyGIFDictionary: @{ (__bridge NSString *)kCGImagePropertyGIFDelayTime: @(delay) },
        });
        CGImageRelease(frame);
        any = YES;
    }

    BOOL finished = any && CGImageDestinationFinalize(destination);
    CFRelease(destination);
    CFRelease(source);
    return finished && out.length ? out : nil;
}
// host-test:end animatedgif

/// Saves one downloaded picture, trying three ways and naming the one that worked. `PHPhotosErrorDomain 3302` is Photos refusing the format,
/// not the bytes (a data resource has no file name, so the library guesses the type, and WebP it will not take). So: the original bytes with
/// their own file name (saved exactly as posted), then a JPEG re-encode of the decoded image, then the plain image request.
static BOOL SCITTSavePhotoData(NSData *data, UIImage *image, NSURL *source,
                               NSString **outHow, NSString **outError) {
    // The file name is built from what the bytes are, not from the URL (an opaque id, or a misleading extension): a WebP announced as a JPEG
    // was refused with `PHPhotosErrorDomain 3302`.
    NSString *kind = SCITTSniffImageKind(data);
    NSString *extension = SCITTExtensionForImageKind(kind);

    PHAssetResourceCreationOptions *options = [[PHAssetResourceCreationOptions alloc] init];
    options.originalFilename = extension
        ? [@"photo" stringByAppendingPathExtension:extension]
        : (source.lastPathComponent.length ? source.lastPathComponent : @"photo");

    NSString *error = nil;

    // An animated WebP is kept moving: as a GIF, because Photos takes neither the WebP itself nor a re-encode that keeps more than frame 0.
    if ([kind isEqualToString:@"WebP"]) {
        NSData *gif = SCITTAnimatedGIFFromWebP(data);
        if (gif.length) {
            PHAssetResourceCreationOptions *asGIF = [[PHAssetResourceCreationOptions alloc] init];
            asGIF.originalFilename = @"sticker.gif";

            if (SCITTPerformPhotoChange(^{
                PHAssetCreationRequest *request = [PHAssetCreationRequest creationRequestForAsset];
                [request addResourceWithType:PHAssetResourceTypePhoto data:gif options:asGIF];
            }, &error)) {
                if (outHow) *outHow = @"animated, converted to GIF";
                return YES;
            }
        }
    }

    if (SCITTPerformPhotoChange(^{
        PHAssetCreationRequest *request = [PHAssetCreationRequest creationRequestForAsset];
        [request addResourceWithType:PHAssetResourceTypePhoto data:data options:options];
    }, &error)) {
        if (outHow) *outHow = @"as posted";
        return YES;
    }

    // Decoded through ImageIO as well as UIImage: `UIImage` declines some of what TikTok serves, which made the JPEG fallback unreachable
    // exactly when it was needed.
    if (!image) {
        CGImageSourceRef source = CGImageSourceCreateWithData((__bridge CFDataRef)data, NULL);
        if (source) {
            CGImageRef decoded = CGImageSourceCreateImageAtIndex(source, 0, NULL);
            if (decoded) {
                image = [UIImage imageWithCGImage:decoded];
                CGImageRelease(decoded);
            }
            CFRelease(source);
        }
    }

    if (image) {
        NSData *jpeg = UIImageJPEGRepresentation(image, 0.95);
        if (jpeg.length) {
            PHAssetResourceCreationOptions *asJPEG = [[PHAssetResourceCreationOptions alloc] init];
            asJPEG.originalFilename = @"photo.jpg";

            if (SCITTPerformPhotoChange(^{
                PHAssetCreationRequest *request = [PHAssetCreationRequest creationRequestForAsset];
                [request addResourceWithType:PHAssetResourceTypePhoto data:jpeg options:asJPEG];
            }, &error)) {
                if (outHow) *outHow = @"re-encoded as JPEG";
                return YES;
            }
        }

        if (SCITTPerformPhotoChange(^{
            [PHAssetChangeRequest creationRequestForAssetFromImage:image];
        }, &error)) {
            if (outHow) *outHow = @"via UIImage";
            return YES;
        }
    }

    if (outError) {
        // What the bytes are, named: a refusal has two causes with one sentence (a real picture in a format Photos will not take, or an HTML/JSON
        // refusal from the CDN), and one is a format problem and the other a download problem.
        *outError = [NSString stringWithFormat:@"%@ [%@, %lu bytes, named %@; tried: as posted%@]",
                     error ?: @"refused", kind, (unsigned long)data.length,
                     options.originalFilename,
                     image ? @", JPEG, UIImage" : @" only — nothing could decode it"];
    }
    return NO;
}

/// One picture plus the post's sound, saved as a video. Both are fetched through the photo helper (browser headers, HTTP status). The sound
/// not arriving does not fail the clip: the picture is written regardless.
+ (void)saveClipFromPicture:(NSArray<NSURL *> *)picture
                       item:(SCITTMediaItem *)item
                    seconds:(NSTimeInterval)seconds {
    SCITTArmCancel();
    NSUInteger epoch = SCITTEpoch();
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly
                                               handler:^(PHAuthorizationStatus status) {
        if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
            SCITTRecordDownload(@"Photos access refused");
            [self report:SCILocalized(@"save_no_permission") ok:NO since:epoch];
            return;
        }

        if (SCITTCancelledSince(epoch)) return;

        // Indeterminate rather than a percentage: the work here is a download, a render and an
        // export, and a bar that only knows about the first of the three tells the user the save is
        // finished when it is a third done.
        [SCITTToast showText:SCILocalized(@"audio_working") symbol:@"music.note" progress:-1];

        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            // The same walk the photo save does: a variant iOS cannot decode is the next link's
            // turn, not the end of the attempt.
            NSString *note = nil;
            UIImage *still = nil;
            NSMutableArray<NSString *> *tried = [NSMutableArray array];

            for (NSURL *candidate in picture) {
                if (SCITTCancelledSince(epoch)) return;
                NSData *stillData = SCITTFetchPhoto(candidate, &note);
                if (!stillData.length) {
                    [tried addObject:note ?: @"nothing arrived"];
                    continue;
                }

                still = SCITTDecodePicture(stillData);
                if (still) break;
                [tried addObject:[NSString stringWithFormat:@"%@ (no decoder)",
                    SCITTSniffImageKind(stillData)]];
            }

            if (!still) {
                SCITTRecordDownload([NSString stringWithFormat:@"clip — no readable picture (%@)",
                    [tried componentsJoinedByString:@", "]]);
                [self report:SCILocalized(@"save_failed") ok:NO since:epoch];
                return;
            }

            if (SCITTCancelledSince(epoch)) return;
            NSURL *audioFile = SCITTStageAudio(item.audioURL);
            if (SCITTCancelledSince(epoch)) {
                if (audioFile) [[NSFileManager defaultManager] removeItemAtURL:audioFile error:NULL];
                return;
            }

            [SCITTStillVideo renderImage:still
                                audioURL:audioFile
                                 seconds:seconds
                              completion:^(NSURL *file, NSString *failure) {
                if (audioFile) [[NSFileManager defaultManager] removeItemAtURL:audioFile error:NULL];

                if (!file) {
                    SCITTRecordDownload([NSString stringWithFormat:@"clip — %@",
                        failure ?: @"not written"]);
                    [self report:SCILocalized(@"save_failed") ok:NO since:epoch];
                    return;
                }

                if (SCITTCancelledSince(epoch)) {
                    [[NSFileManager defaultManager] removeItemAtURL:file error:NULL];
                    return;
                }

                [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
                    [PHAssetCreationRequest creationRequestForAssetFromVideoAtFileURL:file];
                } completionHandler:^(BOOL success, NSError *error) {
                    [[NSFileManager defaultManager] removeItemAtURL:file error:NULL];

                    SCITTRecordDownload(success
                        ? [NSString stringWithFormat:@"clip saved — %.0fs, %@ sound",
                            seconds, audioFile ? @"with" : @"without"]
                        : [NSString stringWithFormat:@"clip refused by Photos: %@",
                            error.localizedDescription ?: @"no reason given"]);

                    [self report:SCILocalized(success ? @"audio_done" : @"save_failed") ok:success since:epoch];
                }];
            }];
        });
    }];
}

/// A picture is a list of links, and the save takes the first whose bytes actually read: a variant can be unreadable on this phone (a VVC
/// still, which iOS cannot decode, was refused by Photos with 3302) while the model offers others. Not a failure to stop on: a reason to try
/// the next link.
+ (void)savePhotos:(NSArray<NSArray<NSURL *> *> *)groups {
    SCITTArmCancel();
    NSUInteger epoch = SCITTEpoch();
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly
                                               handler:^(PHAuthorizationStatus status) {
        if (status != PHAuthorizationStatusAuthorized &&
            status != PHAuthorizationStatusLimited) {
            SCITTRecordDownload(@"Photos access refused");
            dispatch_async(dispatch_get_main_queue(), ^{
                [self report:SCILocalized(@"save_no_permission") ok:NO since:epoch];
            });
            return;
        }

        if (SCITTCancelledSince(epoch)) return;
        [SCITTToast showText:SCILocalized(@"save_working") symbol:@"photo" progress:0];

        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSUInteger saved = 0, noData = 0, refused = 0;
            NSString *firstError = nil;
            NSMutableSet<NSString *> *ways = [NSMutableSet set];

            for (NSArray<NSURL *> *group in groups) {
                if (SCITTCancelledSince(epoch)) break;
                // For one picture, the largest readable variant, measured with one HEAD per link ("first" is a position in a list, not a size). Only
                // for a single picture: an album of twenty-one at ten links each would be two hundred round trips before anything is saved.
                NSArray<NSURL *> *ordered = group;
                if (groups.count == 1 && group.count > 1) {
                    // Clean before watermarked, and size only decides inside each kind: a watermarked copy is the same picture with something painted
                    // on it and usually the larger file, so sorting by bytes alone saved the watermark back.
                    NSMutableArray<NSURL *> *clean = [NSMutableArray array];
                    NSMutableArray<NSURL *> *stamped = [NSMutableArray array];
                    NSMutableDictionary<NSString *, NSNumber *> *sizes = [NSMutableDictionary dictionary];

                    for (NSURL *candidate in group) {
                        if (SCITTCancelledSince(epoch)) break;
                        long long bytes = SCITTMeasure(candidate, NULL);
                        if (bytes <= 0) bytes = SCITTMeasureByRange(candidate, NULL);
                        // A link that will not answer keeps its place rather than sinking: refusing
                        // to be measured is not evidence of being small, and this project has
                        // already disabled a working feature by treating it as such.
                        sizes[candidate.absoluteString] = @(bytes > 0 ? bytes : LLONG_MAX / 2);

                        NSString *origin = [SCITTMedia photoOriginFor:candidate] ?: @"";
                        // Only the accessor's name knows this. Nothing measurable about the bytes
                        // says whether a watermark is painted into them.
                        BOOL watermarked = [origin rangeOfString:@"watermark"
                                                         options:NSCaseInsensitiveSearch].location != NSNotFound;
                        [(watermarked ? stamped : clean) addObject:candidate];
                    }

                    NSComparator biggestFirst = ^NSComparisonResult(NSURL *a, NSURL *b) {
                        return [sizes[b.absoluteString] compare:sizes[a.absoluteString]];
                    };
                    [clean sortUsingComparator:biggestFirst];
                    [stamped sortUsingComparator:biggestFirst];

                    ordered = [clean arrayByAddingObjectsFromArray:stamped];
                }

                BOOL done = NO;
                NSMutableArray<NSString *> *tried = [NSMutableArray array];
                NSString *lastError = nil;

                for (NSURL *url in ordered) {
                    if (SCITTCancelledSince(epoch)) break;
                    NSString *fetchNote = nil;
                    NSData *data = SCITTFetchPhoto(url, &fetchNote);
                    if (!data.length) {
                        [tried addObject:[NSString stringWithFormat:@"%@ (%@)",
                            url.lastPathComponent.pathExtension.length
                                ? url.lastPathComponent.pathExtension : @"link",
                            fetchNote ?: @"nothing arrived"]];
                        lastError = fetchNote;
                        continue;
                    }

                    // Read here, before Photos is asked: a format the phone has no decoder for is
                    // the next link's turn, not an error to stop on.
                    NSString *kind = SCITTSniffImageKind(data);
                    UIImage *image = SCITTDecodePicture(data);
                    if (!image) {
                        [tried addObject:[NSString stringWithFormat:@"%@ (no decoder)", kind]];
                        continue;
                    }

                    NSString *how = nil, *error = nil;
                    if (SCITTSavePhotoData(data, image, url, &how, &error)) {
                        saved++;
                        // The variant, not just the method: "saved (as posted)" was true of a watermarked copy too. The pixels are what a person asks about.
                        NSString *origin = [SCITTMedia photoOriginFor:url];
                        NSString *pixels = [NSString stringWithFormat:@"%.0f×%.0f",
                            image.size.width * image.scale, image.size.height * image.scale];
                        [ways addObject:origin.length
                            ? [NSString stringWithFormat:@"%@ %@ · %@", origin, pixels, how ?: @"saved"]
                            : [NSString stringWithFormat:@"%@ · %@", pixels, how ?: @"saved"]];
                        done = YES;
                        break;
                    }

                    [tried addObject:[NSString stringWithFormat:@"%@ (%@)", kind,
                        error ?: @"refused"]];
                    lastError = error;
                }

                if (SCITTCancelledSince(epoch)) break;

                if (!done) {
                    // Counted by what actually happened: nothing readable is a different problem
                    // from nothing arriving, and both used to land in one number.
                    if (lastError.length && !tried.count) noData++;
                    else refused++;
                    if (!firstError) {
                        firstError = [NSString stringWithFormat:@"%lu link(s) tried: %@",
                            (unsigned long)group.count,
                            [tried componentsJoinedByString:@", "]];
                    }
                }

                NSUInteger finished = saved + noData + refused;
                [SCITTToast showText:SCILocalized(@"save_working")
                              symbol:@"photo"
                            progress:(CGFloat)finished / (CGFloat)groups.count];
            }

            if (SCITTCancelledSince(epoch)) {
                SCITTRecordDownload([NSString stringWithFormat:@"photo post — cancelled after %lu of %lu saved",
                                     (unsigned long)saved, (unsigned long)groups.count]);
                return;
            }

            // Counted apart, because a download that never arrived and a library that refused
            // the file need different fixes and one number said only that nothing happened.
            NSMutableString *note = [NSMutableString stringWithFormat:@"photo post — saved %lu of %lu",
                (unsigned long)saved, (unsigned long)groups.count];
            if (ways.count) {
                [note appendFormat:@" (%@)",
                    [[ways allObjects] componentsJoinedByString:@", "]];
            }
            if (noData) [note appendFormat:@"; %lu never downloaded", (unsigned long)noData];
            if (refused) [note appendFormat:@"; %lu refused by Photos", (unsigned long)refused];
            if (firstError) [note appendFormat:@" (%@)", firstError];

            SCITTRecordDownload(note);

            NSUInteger finalSaved = saved;
            dispatch_async(dispatch_get_main_queue(), ^{
                NSString *message = groups.count > 1
                    ? [NSString stringWithFormat:SCILocalized(@"photos_saved_count"),
                       (unsigned long)finalSaved, (unsigned long)groups.count]
                    : SCILocalized(finalSaved ? @"save_done" : @"save_failed");
                [self report:message ok:(finalSaved == groups.count) since:epoch];
            });
        });
    }];
}



+ (void)save:(SCITTMediaItem *)item {
    if (!item.url) return;

    // A photo post takes its own path (several images saved as images): handing the video importer a JPEG produced a Photos refusal.
    if (item.photoURLs.count) {
        [self askThenSavePhotos:item];
        return;
    }

    // **Shown on the tap, before anything slow.** The gap the owner reported was not a stall in
    // the download -- it was the Photos permission callback plus a `HEAD` for every candidate
    // link, up to ten seconds each, all of it ahead of the first pixel of feedback. The work was
    // running; nothing said so. **A button must answer the finger, not the network.**
    SCITTArmCancel();
    NSUInteger epoch = SCITTEpoch();
    [SCITTToast showText:SCILocalized(@"save_working") symbol:@"arrow.down.circle" progress:-1];

    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly
                                                handler:^(PHAuthorizationStatus status) {
        if (status != PHAuthorizationStatusAuthorized &&
            status != PHAuthorizationStatusLimited) {
            dispatch_async(dispatch_get_main_queue(), ^{
                [self report:SCILocalized(@"save_no_permission") ok:NO since:epoch];
            });
            return;
        }
        if (SCITTCancelledSince(epoch)) return;

        // Measured off the main thread: it is one HEAD per link and the feed keeps scrolling.
        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
            NSMutableArray<NSURL *> *links = [item.candidates mutableCopy] ?: [NSMutableArray array];

            // Grown and shrunk together with `links`, because a parallel array that is only
            // sometimes updated is worse than none: the labels stay plausible while naming the
            // wrong thing, which is exactly what a device report showed.
            NSMutableArray<NSString *> *origins =
                [item.candidateOrigins mutableCopy] ?: [NSMutableArray array];
            while (origins.count < links.count) [origins addObject:@"?"];

            // The one link in this tweak that leaves TikTok, and only on request: it asks tikwm.com, keyed by the post id, so it tells a third party
            // which video is being watched. Off unless switched on, and its own row says so.
            if (SCIPrefEnabled(SCIPrefExternalHD) && item.itemID.length) {
                NSURL *external = SCITTExternalHDLink(item.itemID);
                if (external) {
                    [links insertObject:external atIndex:0];
                    [origins insertObject:@"tikwm HD" atIndex:0];
                }
            }

            if (SCITTCancelledSince(epoch)) return;
            NSArray<NSURL *> *ordered = [self orderByMeasuredSize:links origins:origins];
            if (SCITTCancelledSince(epoch)) return;
            if (ordered.count) {
                item.candidates = ordered;
                item.url = ordered.firstObject;
            }

            dispatch_async(dispatch_get_main_queue(), ^{
                [self start:item epoch:epoch];
            });
        });
    }];
}

+ (void)start:(SCITTMediaItem *)item epoch:(NSUInteger)epoch {
    if (SCITTCancelledSince(epoch)) return;

    static dispatch_once_t once;
    dispatch_once(&once, ^{ _running = [NSMutableSet set]; });

    SCITTDownload *download = [[SCITTDownload alloc] init];
    download.item = item;
    download.candidateIndex = 0;
    download.rejected = [NSMutableArray array];

    // The banner is already on screen from the tap; this only gives it a real fraction to show
    // now that a transfer exists to measure.
    [SCITTToast showText:SCILocalized(@"save_working") symbol:@"arrow.down.circle" progress:0];

    NSURLSessionConfiguration *configuration = [NSURLSessionConfiguration defaultSessionConfiguration];
    download.session = [NSURLSession sessionWithConfiguration:configuration
                                                     delegate:download
                                                delegateQueue:nil];

    @synchronized (_running) { [_running addObject:download]; }

    // Cancelled in the moment between the check above and the line above: the sweep may have missed this one, so it is stopped here.
    if (SCITTCancelledSince(epoch)) {
        download.cancelled = YES;
        [download.session invalidateAndCancel];
        @synchronized (_running) { [_running removeObject:download]; }
        return;
    }

    [download fetchCurrentCandidate];
}

/// The candidate list, or the single URL for an item that predates it.
- (NSArray<NSURL *> *)links {
    if (self.item.candidates.count) return self.item.candidates;
    return self.item.url ? @[self.item.url] : @[];
}

- (void)fetchCurrentCandidate {
    if (self.cancelled) return;
    NSArray<NSURL *> *links = [self links];
    if (self.candidateIndex >= links.count) {
        // Every candidate fetched and every one of them turned out to be something
        // other than a video. Naming all of them is the point: one rejected link says
        // nothing, the whole list says which chain family to stop trusting.
        SCITTRecordDownload([NSString stringWithFormat:@"no candidate was a video — %@",
            [self.rejected componentsJoinedByString:@"; "]]);
        [self finish:NO message:SCILocalized(@"save_failed")];
        return;
    }

    NSURL *url = links[self.candidateIndex];
    [[self.session downloadTaskWithURL:url] resume];
    SCILogV(@"downloading candidate %lu/%lu: %@",
        (unsigned long)(self.candidateIndex + 1), (unsigned long)links.count, url);
}

/// Records why this candidate was not it, then fetches the next one.
- (void)rejectCandidate:(NSString *)reason {
    if (self.cancelled) return;
    NSArray<NSURL *> *links = [self links];
    NSURL *url = self.candidateIndex < links.count ? links[self.candidateIndex] : nil;

    [self.rejected addObject:[NSString stringWithFormat:@"%@ (%@)",
        reason, url.lastPathComponent ?: @"?"]];

    self.candidateIndex++;
    [self fetchCurrentCandidate];
}

+ (UIView *)host {
    for (UIScene *scene in [UIApplication sharedApplication].connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) continue;
        for (UIWindow *window in ((UIWindowScene *)scene).windows) {
            if (window.isKeyWindow) return window;
        }
    }
    return nil;
}

#pragma mark - Session

- (void)URLSession:(NSURLSession *)session
                       downloadTask:(NSURLSessionDownloadTask *)task
                       didWriteData:(int64_t)wrote
                  totalBytesWritten:(int64_t)written
          totalBytesExpectedToWrite:(int64_t)expected {
    if (expected <= 0 || self.cancelled) return;
    double fraction = (double)written / (double)expected;
    dispatch_async(dispatch_get_main_queue(), ^{
        [SCITTToast showText:SCILocalized(@"save_working")
                      symbol:@"arrow.down.circle"
                    progress:(CGFloat)fraction];
    });
}

- (void)URLSession:(NSURLSession *)session
      downloadTask:(NSURLSessionDownloadTask *)task
didFinishDownloadingToURL:(NSURL *)location {
    // Cancelled while the last bytes were landing: the file is dropped, not imported.
    if (self.cancelled) {
        [[NSFileManager defaultManager] removeItemAtURL:location error:NULL];
        return;
    }

    // An HTTP error answers with a body like any other response, and NSURLSession
    // hands that body over as a perfectly successful download -- so a 403 on the
    // resolved link arrives here as an error page saved with a .mp4 name, which
    // Photos then refuses for reasons that say nothing about the real cause.
    if ([task.response isKindOfClass:[NSHTTPURLResponse class]]) {
        NSInteger status = ((NSHTTPURLResponse *)task.response).statusCode;
        if (status < 200 || status >= 300) {
            [[NSFileManager defaultManager] removeItemAtURL:location error:NULL];
            [self rejectCandidate:[NSString stringWithFormat:@"HTTP %ld", (long)status]];
            return;
        }
    }

    NSString *mime = task.response.MIMEType.lowercaseString ?: @"";
    unsigned long long bytes =
        [[[NSFileManager defaultManager] attributesOfItemAtPath:location.path error:NULL] fileSize];

    // Asked of the file, not of its name: a URL's extension and a response's MIME type were each wrong on a real device (a genuine video saved
    // as "sound saved"). The downloaded file's own track list is the measurement.
    NSURL *staged = [NSURL fileURLWithPath:
        [NSTemporaryDirectory() stringByAppendingPathComponent:
            [NSString stringWithFormat:@"tiktok-%@.mp4", [[NSUUID UUID] UUIDString]]]];

    [[NSFileManager defaultManager] removeItemAtURL:staged error:NULL];

    NSError *move = nil;
    if (![[NSFileManager defaultManager] moveItemAtURL:location toURL:staged error:&move]) {
        SCITTRecordDownload([NSString stringWithFormat:@"could not stage the file: %@",
            move.localizedDescription ?: @"no reason given"]);
        [self finish:NO message:SCILocalized(@"save_failed")];
        return;
    }

    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:staged options:nil];
    NSUInteger videoTracks = [asset tracksWithMediaType:AVMediaTypeVideo].count;
    NSUInteger audioTracks = [asset tracksWithMediaType:AVMediaTypeAudio].count;
    BOOL audioOnly = (videoTracks == 0 && audioTracks > 0);

    // Neither kind of track at all is a file that is not media -- an error page, a
    // truncated transfer, an HTML redirect that answered 200. Saying so is worth far
    // more than handing it to Photos and reporting whatever Photos makes of it.
    if (videoTracks == 0 && audioTracks == 0) {
        [[NSFileManager defaultManager] removeItemAtURL:staged error:NULL];
        [self rejectCandidate:[NSString stringWithFormat:@"not media, %llu bytes, %@",
            bytes, mime.length ? mime : @"no mime"]];
        return;
    }

    // Audio is a rejected candidate, not an outcome: `originURLList` can answer with the sound's link, so an audio-only file means "wrong
    // candidate, try the next". Only when every candidate lacked a video track is audio accepted (see -fetchCurrentCandidate's exhausted branch).
    if (audioOnly) {
        [[NSFileManager defaultManager] removeItemAtURL:staged error:NULL];
        [self rejectCandidate:[NSString stringWithFormat:@"audio only, %llu bytes, %@",
            bytes, mime.length ? mime : @"no mime"]];
        return;
    }

    [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
        [PHAssetCreationRequest creationRequestForAssetFromVideoAtFileURL:staged];
    } completionHandler:^(BOOL success, NSError *error) {
        [[NSFileManager defaultManager] removeItemAtURL:staged error:NULL];
        if (success) {
            SCITTRecordDownload([NSString stringWithFormat:
                @"saved to Photos — %lu video / %lu audio track(s), %llu bytes",
                (unsigned long)videoTracks, (unsigned long)audioTracks, bytes]);
            [self finish:YES message:SCILocalized(@"save_done")];
            return;
        }
        // Named, not just "couldn't save it". Photos refuses a video for reasons that
        // need opposite fixes -- a file it will not decode, a permission narrower than
        // it appeared, a zero-length download that answered 200 -- and the message
        // shown so far could not tell any of them apart.
        SCITTRecordDownload([NSString stringWithFormat:@"Photos refused: %@",
            error.localizedDescription ?: @"no reason given"]);
        [self finish:NO message:SCILocalized(@"save_failed")];
    }];
}

- (void)URLSession:(NSURLSession *)session
                    task:(NSURLSessionTask *)task
    didCompleteWithError:(NSError *)error {
    if (!error || self.cancelled) return;
    // A transfer that failed outright is a rejected candidate like any other -- the
    // next link in the list may well be reachable when this one was not.
    [self rejectCandidate:[NSString stringWithFormat:@"transfer failed: %@",
        error.localizedDescription ?: @"no reason given"]];
}

- (void)finish:(BOOL)success message:(NSString *)message {
    if (self.cancelled) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.cancelled) return;
        // Left to `+report:` below, which turns the banner into its finished state rather than
        // taking it away and putting a second one back.


        [SCITTDownload report:message ok:success];

        [self.session invalidateAndCancel];
        @synchronized (_running) { [_running removeObject:self]; }
    });
}

+ (void)report:(NSString *)message ok:(BOOL)ok {
    [SCITTToast finishWithText:message ok:ok];
}

/// The same, unless the person cancelled after the operation began: a result that arrives late must not replace the "cancelled" banner.
+ (void)report:(NSString *)message ok:(BOOL)ok since:(NSUInteger)epoch {
    if (SCITTCancelledSince(epoch)) return;
    [SCITTToast finishWithText:message ok:ok];
}

@end
