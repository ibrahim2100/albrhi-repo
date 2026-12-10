#import "Download.h"
#import "../UI/SCIBanner.h"
#import "../SCILog.h"

@implementation SCIDownloadDelegate

- (instancetype)initWithAction:(DownloadAction)action showProgress:(BOOL)showProgress {
    self = [super init];
    
    if (self) {
        // Read-only properties
        _action = action;
        _showProgress = showProgress;

        // Properties
        self.downloadManager = [[SCIDownloadManager alloc] initWithDelegate:self];
    }

    return self;
}
- (void)downloadFileWithURL:(NSURL *)url fileExtension:(NSString *)fileExtension hudLabel:(NSString *)hudLabel {
    self.label = hudLabel.length ? hudLabel : SCILocalized(@"dl_downloading");
    [self showProgress:self.showProgress ? 0 : -1];

    SCILogV(@"[SCInsta] Download: Will start download for url \"%@\" with file extension: \".%@\"", url, fileExtension);

    // Start download using manager
    [self.downloadManager downloadFileWithURL:url fileExtension:fileExtension];
}

// Delegate methods
- (void)downloadDidStart {
    SCILogV(@"[SCInsta] Download: Download started");
}
// A video's progress fills the bar and can be cancelled; a picture just spins, it is done in a moment.
- (void)showProgress:(float)fraction {
    __weak typeof(self) weakSelf = self;
    SCIBannerProgress(self.label, fraction, self.showProgress ? ^{ [weakSelf.downloadManager cancelDownload]; } : nil);
}

- (void)downloadDidCancel {
    SCIBannerHide();
    SCILogV(@"[SCInsta] Download: Download cancelled");
}
- (void)downloadDidProgress:(float)progress {
    if (!self.showProgress) return;
    dispatch_async(dispatch_get_main_queue(), ^{
        [self showProgress:progress];
    });
}
- (void)downloadDidFinishWithError:(NSError *)error {
    // Check if it actually errored (not cancelled)
    if (error && error.code != NSURLErrorCancelled) {
        SCILogV(@"[SCInsta] Download: Download failed with error: \"%@\"", error);
        SCIBannerShow(SCILocalized(@"download_failed"), error.localizedDescription, @"xmark", [UIColor systemRedColor], 3.0);
    }
}
- (void)downloadDidFinishWithFileURL:(NSURL *)fileURL {
    // If silent-video is enabled and this is a video, strip the audio track first.
    NSString *ext = [[fileURL pathExtension] lowercaseString];
    BOOL isVideo = [ext isEqualToString:@"mp4"] || [ext isEqualToString:@"mov"] || [ext isEqualToString:@"m4v"];
    BOOL silent = [[NSUserDefaults standardUserDefaults] boolForKey:@"dw_silent_video"];

    if (isVideo && silent) {
        [self stripAudioFromVideo:fileURL completion:^(NSURL *outURL) {
            [self proceedWithFinalURL:(outURL ?: fileURL)];
        }];
        return;
    }

    [self proceedWithFinalURL:fileURL];
}

- (void)proceedWithFinalURL:(NSURL *)fileURL {
    dispatch_async(dispatch_get_main_queue(), ^{
        SCIBannerHide();

        SCILogV(@"[Albrhi] Download finished: \"%@\" action %d", [fileURL absoluteString], (int)self.action);

        switch (self.action) {
            case share:
                [SCIUtils showShareVC:fileURL];
                break;
            
            case quickLook:
                [SCIUtils showQuickLookVC:@[fileURL]];
                break;

            case saveToPhotos:
                [self saveFileToPhotos:fileURL];
                break;
        }
    });
}

// Export a copy of the video with no audio track.
- (void)stripAudioFromVideo:(NSURL *)inputURL completion:(void (^)(NSURL *))completion {
    AVAsset *asset = [AVAsset assetWithURL:inputURL];
    AVMutableComposition *composition = [AVMutableComposition composition];

    AVAssetTrack *videoTrack = [[asset tracksWithMediaType:AVMediaTypeVideo] firstObject];
    if (!videoTrack) { completion(nil); return; }

    AVMutableCompositionTrack *compVideoTrack = [composition addMutableTrackWithMediaType:AVMediaTypeVideo
                                                                        preferredTrackID:kCMPersistentTrackID_Invalid];
    NSError *err = nil;
    [compVideoTrack insertTimeRange:CMTimeRangeMake(kCMTimeZero, asset.duration)
                            ofTrack:videoTrack
                             atTime:kCMTimeZero
                              error:&err];
    compVideoTrack.preferredTransform = videoTrack.preferredTransform; // keep orientation

    if (err) { completion(nil); return; }

    NSString *outPath = [NSTemporaryDirectory() stringByAppendingPathComponent:
                         [NSString stringWithFormat:@"%@_silent.mp4", NSUUID.UUID.UUIDString]];
    NSURL *outURL = [NSURL fileURLWithPath:outPath];

    AVAssetExportSession *export = [[AVAssetExportSession alloc] initWithAsset:composition
                                                                   presetName:AVAssetExportPresetHighestQuality];
    export.outputURL = outURL;
    export.outputFileType = AVFileTypeMPEG4;
    [export exportAsynchronouslyWithCompletionHandler:^{
        if (export.status == AVAssetExportSessionStatusCompleted) {
            completion(outURL);
        } else {
            SCILogV(@"[Albrhi] Silent export failed: %@", export.error);
            completion(nil);
        }
    }];
}

- (void)saveFileToPhotos:(NSURL *)fileURL {
    [SCIDownloadDelegate saveLocalFileToPhotos:fileURL];
}

// Save the downloaded media directly to the user's photo library (into an "Albrhi" album).
+ (void)saveLocalFileToPhotos:(NSURL *)fileURL {
    NSString *ext = [[fileURL pathExtension] lowercaseString];
    BOOL isVideo = [ext isEqualToString:@"mp4"] || [ext isEqualToString:@"mov"] || [ext isEqualToString:@"m4v"];

    void (^onDone)(BOOL, NSError *) = ^(BOOL success, NSError *error) {
        dispatch_async(dispatch_get_main_queue(), ^{
            if (success) {
                SCIBannerShow(SCILocalized(@"download_saved"), nil, @"checkmark", [UIColor systemGreenColor], 1.6);
                [[[UINotificationFeedbackGenerator alloc] init] notificationOccurred:UINotificationFeedbackTypeSuccess];
            } else {
                SCILogV(@"[Albrhi] Save to Photos failed: %@", error);
                SCIBannerShow(SCILocalized(@"download_failed"), error.localizedDescription, @"xmark", [UIColor systemRedColor], 3.0);
            }
        });
    };

    BOOL useAlbum = [[NSUserDefaults standardUserDefaults] boolForKey:@"custom_album"];
    [self saveAsset:fileURL isVideo:isVideo toAlbum:(useAlbum ? @"Albrhi" : nil) completion:onDone];
}

// Save an asset and add it to a named album (creating the album if needed).
+ (void)saveAsset:(NSURL *)fileURL isVideo:(BOOL)isVideo toAlbum:(NSString *)albumName completion:(void (^)(BOOL, NSError *))completion {
    // Find or create the album collection.
    PHFetchOptions *opts = [[PHFetchOptions alloc] init];
    opts.predicate = [NSPredicate predicateWithFormat:@"title = %@", albumName];
    PHAssetCollection *album = [[PHAssetCollection fetchAssetCollectionsWithType:PHAssetCollectionTypeAlbum
                                                                        subtype:PHAssetCollectionSubtypeAny
                                                                        options:opts] firstObject];

    void (^saveInto)(PHAssetCollection *) = ^(PHAssetCollection *targetAlbum) {
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            PHAssetChangeRequest *assetReq = isVideo
                ? [PHAssetChangeRequest creationRequestForAssetFromVideoAtFileURL:fileURL]
                : [PHAssetChangeRequest creationRequestForAssetFromImageAtFileURL:fileURL];

            if (targetAlbum) {
                PHAssetCollectionChangeRequest *albumReq = [PHAssetCollectionChangeRequest changeRequestForAssetCollection:targetAlbum];
                [albumReq addAssets:@[assetReq.placeholderForCreatedAsset]];
            }
        } completionHandler:completion];
    };

    if (album) {
        saveInto(album);
    } else {
        __block PHObjectPlaceholder *placeholder = nil;
        [[PHPhotoLibrary sharedPhotoLibrary] performChanges:^{
            PHAssetCollectionChangeRequest *createReq = [PHAssetCollectionChangeRequest creationRequestForAssetCollectionWithTitle:albumName];
            placeholder = createReq.placeholderForCreatedAssetCollection;
        } completionHandler:^(BOOL success, NSError *error) {
            if (!success || !placeholder) {
                // Fall back to saving without an album.
                saveInto(nil);
                return;
            }
            PHAssetCollection *created = [[PHAssetCollection fetchAssetCollectionsWithLocalIdentifiers:@[placeholder.localIdentifier] options:nil] firstObject];
            saveInto(created ?: nil);
        }];
    }
}

@end