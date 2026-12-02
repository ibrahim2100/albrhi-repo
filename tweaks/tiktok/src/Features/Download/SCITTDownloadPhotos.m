//
//  SCITTDownloadPhotos.m
//  Albrhi for TikTok
//
//  Saving a photo post: every picture, one picture, or one picture with the post's sound.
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

/// What became of one picture: saved (and how), or why not.
@interface SCITTPictureOutcome : NSObject
@property (nonatomic) BOOL saved;
@property (nonatomic) BOOL neverArrived;
@property (nonatomic, copy) NSString *how;
@property (nonatomic, copy) NSString *failure;
@end

@implementation SCITTPictureOutcome
@end

/// For a single picture, its links largest first with clean copies before watermarked ones; an album keeps the model's own order.
static NSArray<NSURL *> *SCITTOrderedVariants(NSArray<NSURL *> *group, NSUInteger epoch) {
    NSMutableArray<NSURL *> *clean = [NSMutableArray array];
    NSMutableArray<NSURL *> *stamped = [NSMutableArray array];
    NSMutableDictionary<NSString *, NSNumber *> *sizes = [NSMutableDictionary dictionary];

    for (NSURL *candidate in group) {
        if (SCITTCancelledSince(epoch)) break;
        long long bytes = SCITTMeasure(candidate, NULL);
        if (bytes <= 0) bytes = SCITTMeasureByRange(candidate, NULL);
        sizes[candidate.absoluteString] = @(bytes > 0 ? bytes : LLONG_MAX / 2);

        NSString *origin = [SCITTMedia photoOriginFor:candidate] ?: @"";
        BOOL watermarked = [origin rangeOfString:@"watermark" options:NSCaseInsensitiveSearch].location != NSNotFound;
        [(watermarked ? stamped : clean) addObject:candidate];
    }

    NSComparator biggestFirst = ^NSComparisonResult(NSURL *a, NSURL *b) {
        return [sizes[b.absoluteString] compare:sizes[a.absoluteString]];
    };
    [clean sortUsingComparator:biggestFirst];
    [stamped sortUsingComparator:biggestFirst];
    return [clean arrayByAddingObjectsFromArray:stamped];
}

/// Fetches the links in order and saves the first whose bytes decode and which Photos accepts.
static SCITTPictureOutcome *SCITTSaveFirstReadable(NSArray<NSURL *> *links, NSUInteger epoch) {
    SCITTPictureOutcome *outcome = [[SCITTPictureOutcome alloc] init];
    NSMutableArray<NSString *> *tried = [NSMutableArray array];
    NSString *lastError = nil;

    for (NSURL *url in links) {
        if (SCITTCancelledSince(epoch)) break;

        NSString *fetchNote = nil;
        NSData *data = SCITTFetchPhoto(url, &fetchNote);
        if (!data.length) {
            NSString *extension = url.lastPathComponent.pathExtension;
            [tried addObject:[NSString stringWithFormat:@"%@ (%@)", extension.length ? extension : @"link", fetchNote ?: @"nothing arrived"]];
            lastError = fetchNote;
            continue;
        }

        NSString *kind = SCITTSniffImageKind(data);
        UIImage *image = SCITTDecodePicture(data);
        if (!image) {
            [tried addObject:[NSString stringWithFormat:@"%@ (no decoder)", kind]];
            continue;
        }

        NSString *how = nil, *error = nil;
        if (SCITTSavePhotoData(data, image, url, &how, &error)) {
            NSString *origin = [SCITTMedia photoOriginFor:url];
            NSString *pixels = [NSString stringWithFormat:@"%.0f×%.0f", image.size.width * image.scale, image.size.height * image.scale];
            outcome.saved = YES;
            outcome.how = origin.length ? [NSString stringWithFormat:@"%@ %@ · %@", origin, pixels, how ?: @"saved"]
                                        : [NSString stringWithFormat:@"%@ · %@", pixels, how ?: @"saved"];
            return outcome;
        }

        [tried addObject:[NSString stringWithFormat:@"%@ (%@)", kind, error ?: @"refused"]];
        lastError = error;
    }

    outcome.neverArrived = lastError.length && !tried.count;
    outcome.failure = [NSString stringWithFormat:@"%lu link(s) tried: %@", (unsigned long)links.count, [tried componentsJoinedByString:@", "]];
    return outcome;
}

@implementation SCITTDownload (PhotoPosts)

+ (void)askThenSavePhotos:(SCITTMediaItem *)item {
    NSArray<NSArray<NSURL *> *> *all = item.photoVariants;
    if (!all.count) return;

    NSUInteger index = (item.photoIndex < all.count) ? item.photoIndex : 0;
    NSArray<NSURL *> *current = all[index];

    if (all.count < 2) {
        [self offerAudioForPicture:current item:item];
        return;
    }

    if (![SCITTSheet canPresent]) {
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

/// Offers the post's sound over one picture, and saves the picture plainly if the answer is no.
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


/// One picture plus the post's sound, saved as a video.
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

        [SCITTToast showText:SCILocalized(@"audio_working") symbol:@"music.note" progress:-1];

        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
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

+ (void)savePhotos:(NSArray<NSArray<NSURL *> *> *)groups {
    SCITTArmCancel();
    NSUInteger epoch = SCITTEpoch();
    [PHPhotoLibrary requestAuthorizationForAccessLevel:PHAccessLevelAddOnly handler:^(PHAuthorizationStatus status) {
        if (status != PHAuthorizationStatusAuthorized && status != PHAuthorizationStatusLimited) {
            SCITTRecordDownload(@"Photos access refused");
            dispatch_async(dispatch_get_main_queue(), ^{ [self report:SCILocalized(@"save_no_permission") ok:NO since:epoch]; });
            return;
        }

        if (SCITTCancelledSince(epoch)) return;
        [SCITTToast showText:SCILocalized(@"save_working") symbol:@"photo" progress:0];

        dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{ [self saveGroups:groups epoch:epoch]; });
    }];
}

+ (void)saveGroups:(NSArray<NSArray<NSURL *> *> *)groups epoch:(NSUInteger)epoch {
    NSUInteger saved = 0, neverArrived = 0, refused = 0;
    NSString *firstError = nil;
    NSMutableSet<NSString *> *ways = [NSMutableSet set];

    for (NSArray<NSURL *> *group in groups) {
        if (SCITTCancelledSince(epoch)) break;

        NSArray<NSURL *> *links = (groups.count == 1 && group.count > 1) ? SCITTOrderedVariants(group, epoch) : group;
        SCITTPictureOutcome *outcome = SCITTSaveFirstReadable(links, epoch);
        if (SCITTCancelledSince(epoch)) break;

        if (outcome.saved) {
            saved++;
            [ways addObject:outcome.how];
        } else {
            if (outcome.neverArrived) neverArrived++; else refused++;
            firstError = firstError ?: outcome.failure;
        }

        CGFloat progress = (CGFloat)(saved + neverArrived + refused) / (CGFloat)groups.count;
        [SCITTToast showText:SCILocalized(@"save_working") symbol:@"photo" progress:progress];
    }

    if (SCITTCancelledSince(epoch)) {
        SCITTRecordDownload([NSString stringWithFormat:@"photo post — cancelled after %lu of %lu saved", (unsigned long)saved, (unsigned long)groups.count]);
        return;
    }

    NSMutableString *note = [NSMutableString stringWithFormat:@"photo post — saved %lu of %lu", (unsigned long)saved, (unsigned long)groups.count];
    if (ways.count) [note appendFormat:@" (%@)", [[ways allObjects] componentsJoinedByString:@", "]];
    if (neverArrived) [note appendFormat:@"; %lu never downloaded", (unsigned long)neverArrived];
    if (refused) [note appendFormat:@"; %lu refused by Photos", (unsigned long)refused];
    if (firstError) [note appendFormat:@" (%@)", firstError];
    SCITTRecordDownload(note);

    dispatch_async(dispatch_get_main_queue(), ^{
        NSString *message = groups.count > 1
            ? [NSString stringWithFormat:SCILocalized(@"photos_saved_count"), (unsigned long)saved, (unsigned long)groups.count]
            : SCILocalized(saved ? @"save_done" : @"save_failed");
        [self report:message ok:(saved == groups.count) since:epoch];
    });
}

@end
