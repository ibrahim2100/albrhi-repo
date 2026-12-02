//
//  SCITTDownload.m
//  Albrhi for TikTok
//
//  Saving a video: candidate links, the transfer, the banner and cancelling.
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
#import "SCITTStillVideo.h"

@interface SCITTDownload () <NSURLSessionDownloadDelegate>
@property (nonatomic, strong) SCITTMediaItem *item;
@property (nonatomic, strong) NSURLSession *session;

/// Which of `item.candidates` is being fetched, and what the ones already tried turned out to be -- so a give-up message can name every link it rejected.
@property (nonatomic, assign) NSUInteger candidateIndex;
@property (nonatomic, strong) NSMutableArray<NSString *> *rejected;

/// Set by `+cancelAll` and read by every callback that could still arrive: a cancelled transfer must never fetch a next candidate.
@property (nonatomic, assign) BOOL cancelled;
@end


/// Kept alive by hand while it runs -- an NSURLSession retains its delegate, but nothing retains the object here.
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

/// Cancelling: one banner, so one thing to cancel.
static NSUInteger sciCancelEpoch = 0;
static NSHashTable<NSURLSessionTask *> *sciTrackedTasks = nil;

NSUInteger SCITTEpoch(void) {
    @synchronized ([SCITTDownload class]) { return sciCancelEpoch; }
}

BOOL SCITTCancelledSince(NSUInteger epoch) {
    return SCITTEpoch() != epoch;
}

void SCITTTrack(NSURLSessionTask *task) {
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


+ (UIViewController *)topViewController {
    UIView *host = [self host];
    UIViewController *controller = host.window.rootViewController;
    while (controller.presentedViewController) controller = controller.presentedViewController;
    return controller;
}


+ (void)save:(SCITTMediaItem *)item {
    if (!item.url) return;

    // A photo post takes its own path (several images saved as images): handing the video importer a JPEG produced a Photos refusal.
    if (item.photoURLs.count) {
        [self askThenSavePhotos:item];
        return;
    }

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

            NSMutableArray<NSString *> *origins =
                [item.candidateOrigins mutableCopy] ?: [NSMutableArray array];
            while (origins.count < links.count) [origins addObject:@"?"];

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

    if (videoTracks == 0 && audioTracks == 0) {
        [[NSFileManager defaultManager] removeItemAtURL:staged error:NULL];
        [self rejectCandidate:[NSString stringWithFormat:@"not media, %llu bytes, %@",
            bytes, mime.length ? mime : @"no mime"]];
        return;
    }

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
        SCITTRecordDownload([NSString stringWithFormat:@"Photos refused: %@",
            error.localizedDescription ?: @"no reason given"]);
        [self finish:NO message:SCILocalized(@"save_failed")];
    }];
}

- (void)URLSession:(NSURLSession *)session
                    task:(NSURLSessionTask *)task
    didCompleteWithError:(NSError *)error {
    if (!error || self.cancelled) return;
    [self rejectCandidate:[NSString stringWithFormat:@"transfer failed: %@",
        error.localizedDescription ?: @"no reason given"]];
}

- (void)finish:(BOOL)success message:(NSString *)message {
    if (self.cancelled) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        if (self.cancelled) return;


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

/// The measured byte length of a link, or 0 if it will not say. A name is a claim about a file; `Content-Length` is the file.
void SCITTArmCancel(void) {
    [SCITTToast setCancelHandler:^{ [SCITTDownload cancelAll]; }];
}

