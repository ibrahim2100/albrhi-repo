#import "SCIAudioExport.h"
#import <AVFoundation/AVFoundation.h>
#import "../Utils.h"
#import "../UI/SCIBanner.h"
#import "../Localization/SCILocalize.h"

@implementation SCIAudioExport

+ (void)fail:(NSString *)reason {
    SCIBannerShow(SCILocalized(@"download_failed"), reason, @"xmark", [UIColor systemRedColor], 3.0);
}

+ (NSURL *)temporaryFile:(NSString *)extension {
    NSString *name = [NSString stringWithFormat:@"%@.%@", NSUUID.UUID.UUIDString, extension];
    return [NSURL fileURLWithPath:[NSTemporaryDirectory() stringByAppendingPathComponent:name]];
}

+ (void)share:(NSURL *)file {
    dispatch_async(dispatch_get_main_queue(), ^{
        SCIBannerHide();
        [SCIUtils showShareVC:file];
    });
}

+ (void)takeTrackFrom:(NSURL *)videoFile {
    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:videoFile options:nil];
    if (![asset tracksWithMediaType:AVMediaTypeAudio].count) {
        [self fail:SCILocalized(@"dm_no_audio")];
        return;
    }

    NSURL *out = [self temporaryFile:@"m4a"];
    AVAssetExportSession *export = [[AVAssetExportSession alloc] initWithAsset:asset presetName:AVAssetExportPresetAppleM4A];
    export.outputURL = out;
    export.outputFileType = AVFileTypeAppleM4A;
    [export exportAsynchronouslyWithCompletionHandler:^{
        [[NSFileManager defaultManager] removeItemAtURL:videoFile error:nil];
        if (export.status == AVAssetExportSessionStatusCompleted) [self share:out];
        else [self fail:export.error.localizedDescription];
    }];
}

+ (void)exportAudio:(NSURL *)audio orFromVideo:(NSURL *)video {
    NSURL *source = audio ?: video;
    if (!source) {
        [self fail:SCILocalized(@"dm_no_audio")];
        return;
    }

    SCIBannerProgress(SCILocalized(@"dl_downloading"), -1, nil);

    NSURLSessionDownloadTask *task = [[NSURLSession sharedSession] downloadTaskWithURL:source
                                                                    completionHandler:^(NSURL *location, NSURLResponse *response, NSError *error) {
        NSInteger status = [response isKindOfClass:[NSHTTPURLResponse class]] ? ((NSHTTPURLResponse *)response).statusCode : 200;
        if (!location || status >= 400) {
            [self fail:error.localizedDescription ?: [NSString stringWithFormat:@"HTTP %ld", (long)status]];
            return;
        }
        // The system's file goes away when this returns. Both kinds are MPEG-4 inside.
        NSURL *kept = [self temporaryFile:(audio ? @"m4a" : @"mp4")];
        if (![[NSFileManager defaultManager] moveItemAtURL:location toURL:kept error:&error]) {
            [self fail:error.localizedDescription];
            return;
        }
        if (audio) [self share:kept];
        else [self takeTrackFrom:kept];
    }];
    [task resume];
}

@end
