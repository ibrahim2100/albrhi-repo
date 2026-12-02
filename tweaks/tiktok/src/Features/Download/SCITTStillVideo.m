//
//  SCITTStillVideo.m
//  Albrhi for TikTok
//
//  A picture and a sound written as one video.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTStillVideo.h"
#import "../../SCILog.h"
#import <AVFoundation/AVFoundation.h>

/// 15 frames a second for a picture that never moves.
static const int32_t kSCIStillFPS = 15;

@implementation SCITTStillVideo

/// The image drawn into a pixel buffer once, at even dimensions.
static CVPixelBufferRef SCITTPixelBufferForImage(UIImage *image, CGSize size) {
    NSDictionary *attributes = @{
        (id)kCVPixelBufferCGImageCompatibilityKey: @YES,
        (id)kCVPixelBufferCGBitmapContextCompatibilityKey: @YES,
    };

    CVPixelBufferRef buffer = NULL;
    CVReturn created = CVPixelBufferCreate(kCFAllocatorDefault,
                                           (size_t)size.width, (size_t)size.height,
                                           kCVPixelFormatType_32ARGB,
                                           (__bridge CFDictionaryRef)attributes,
                                           &buffer);
    if (created != kCVReturnSuccess || !buffer) return NULL;

    CVPixelBufferLockBaseAddress(buffer, 0);

    CGColorSpaceRef space = CGColorSpaceCreateDeviceRGB();
    CGContextRef context = CGBitmapContextCreate(CVPixelBufferGetBaseAddress(buffer),
                                                 (size_t)size.width, (size_t)size.height,
                                                 8, CVPixelBufferGetBytesPerRow(buffer),
                                                 space,
                                                 (CGBitmapInfo)kCGImageAlphaNoneSkipFirst);
    if (context) {
        CGContextSetFillColorWithColor(context, [UIColor blackColor].CGColor);
        CGContextFillRect(context, CGRectMake(0, 0, size.width, size.height));
        CGContextDrawImage(context, CGRectMake(0, 0, size.width, size.height), image.CGImage);
        CGContextRelease(context);
    }

    CGColorSpaceRelease(space);
    CVPixelBufferUnlockBaseAddress(buffer, 0);
    return buffer;
}

/// Writes the picture as a silent video, synchronously, and returns its file URL.
static NSURL *SCITTWriteSilentVideo(UIImage *image, NSTimeInterval seconds, NSString **failure) {
    if (!image.CGImage) {
        if (failure) *failure = @"the picture could not be read";
        return nil;
    }

    CGSize size = CGSizeMake(floor(image.size.width * image.scale / 2) * 2,
                             floor(image.size.height * image.scale / 2) * 2);
    if (size.width < 2 || size.height < 2) {
        if (failure) *failure = @"the picture has no usable size";
        return nil;
    }

    NSURL *output = [NSURL fileURLWithPath:
        [NSTemporaryDirectory() stringByAppendingPathComponent:
            [NSString stringWithFormat:@"albrhi-still-%@.mp4", [[NSUUID UUID] UUIDString]]]];

    NSError *error = nil;
    AVAssetWriter *writer = [AVAssetWriter assetWriterWithURL:output
                                                     fileType:AVFileTypeMPEG4
                                                        error:&error];
    if (!writer) {
        if (failure) *failure = error.localizedDescription ?: @"no writer";
        return nil;
    }

    AVAssetWriterInput *input = [AVAssetWriterInput assetWriterInputWithMediaType:AVMediaTypeVideo
                                                                  outputSettings:@{
        AVVideoCodecKey: AVVideoCodecTypeH264,
        AVVideoWidthKey: @(size.width),
        AVVideoHeightKey: @(size.height),
    }];
    input.expectsMediaDataInRealTime = NO;

    AVAssetWriterInputPixelBufferAdaptor *adaptor =
        [AVAssetWriterInputPixelBufferAdaptor assetWriterInputPixelBufferAdaptorWithAssetWriterInput:input
                                                                       sourcePixelBufferAttributes:nil];
    [writer addInput:input];
    [writer startWriting];
    [writer startSessionAtSourceTime:kCMTimeZero];

    CVPixelBufferRef buffer = SCITTPixelBufferForImage(image, size);
    if (!buffer) {
        [writer cancelWriting];
        if (failure) *failure = @"the picture could not be drawn into a frame";
        return nil;
    }

    int32_t frames = (int32_t)ceil(seconds * kSCIStillFPS);
    for (int32_t frame = 0; frame < frames; frame++) {
        int spins = 0;
        while (!input.isReadyForMoreMediaData && spins++ < 2000) {
            [NSThread sleepForTimeInterval:0.005];
        }
        if (!input.isReadyForMoreMediaData) break;

        [adaptor appendPixelBuffer:buffer
              withPresentationTime:CMTimeMake(frame, kSCIStillFPS)];
    }

    CVPixelBufferRelease(buffer);
    [input markAsFinished];
    [writer endSessionAtSourceTime:CMTimeMakeWithSeconds(seconds, kSCIStillFPS)];

    dispatch_semaphore_t wait = dispatch_semaphore_create(0);
    [writer finishWritingWithCompletionHandler:^{
        dispatch_semaphore_signal(wait);
    }];
    dispatch_semaphore_wait(wait, dispatch_time(DISPATCH_TIME_NOW, 60ull * NSEC_PER_SEC));

    if (writer.status != AVAssetWriterStatusCompleted) {
        if (failure) {
            *failure = writer.error.localizedDescription
                ?: [NSString stringWithFormat:@"writer status %ld", (long)writer.status];
        }
        return nil;
    }

    return output;
}

+ (void)renderImage:(UIImage *)image
           audioURL:(NSURL *)audioURL
            seconds:(NSTimeInterval)seconds
         completion:(void (^)(NSURL *, NSString *))completion {
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        NSString *failure = nil;
        NSURL *silent = SCITTWriteSilentVideo(image, seconds, &failure);
        if (!silent) {
            completion(nil, failure ?: @"the still video could not be written");
            return;
        }

        AVURLAsset *video = [AVURLAsset URLAssetWithURL:silent options:nil];
        AVAssetTrack *videoTrack = [video tracksWithMediaType:AVMediaTypeVideo].firstObject;
        if (!videoTrack) {
            completion(nil, @"the still video has no video track");
            return;
        }

        AVMutableComposition *composition = [AVMutableComposition composition];
        AVMutableCompositionTrack *videoSlot =
            [composition addMutableTrackWithMediaType:AVMediaTypeVideo
                                     preferredTrackID:kCMPersistentTrackID_Invalid];

        CMTime length = CMTimeMakeWithSeconds(seconds, 600);
        NSError *error = nil;
        if (![videoSlot insertTimeRange:CMTimeRangeMake(kCMTimeZero, video.duration)
                               ofTrack:videoTrack
                                atTime:kCMTimeZero
                                 error:&error]) {
            completion(nil, error.localizedDescription ?: @"the video track could not be laid down");
            return;
        }

        AVAssetTrack *audioTrack = nil;
        if (audioURL) {
            AVURLAsset *audio = [AVURLAsset URLAssetWithURL:audioURL options:nil];
            audioTrack = [audio tracksWithMediaType:AVMediaTypeAudio].firstObject;

            if (audioTrack) {
                AVMutableCompositionTrack *audioSlot =
                    [composition addMutableTrackWithMediaType:AVMediaTypeAudio
                                             preferredTrackID:kCMPersistentTrackID_Invalid];

                CMTime take = CMTimeMinimum(length, audioTrack.timeRange.duration);
                [audioSlot insertTimeRange:CMTimeRangeMake(kCMTimeZero, take)
                                   ofTrack:audioTrack
                                    atTime:kCMTimeZero
                                     error:NULL];
            }
        }

        NSURL *output = [NSURL fileURLWithPath:
            [NSTemporaryDirectory() stringByAppendingPathComponent:
                [NSString stringWithFormat:@"albrhi-photo-%@.mp4", [[NSUUID UUID] UUIDString]]]];

        AVAssetExportSession *export =
            [[AVAssetExportSession alloc] initWithAsset:composition
                                             presetName:AVAssetExportPresetHighestQuality];
        export.outputURL = output;
        export.outputFileType = AVFileTypeMPEG4;

        dispatch_semaphore_t wait = dispatch_semaphore_create(0);
        [export exportAsynchronouslyWithCompletionHandler:^{
            dispatch_semaphore_signal(wait);
        }];
        dispatch_semaphore_wait(wait, dispatch_time(DISPATCH_TIME_NOW, 120ull * NSEC_PER_SEC));

        [[NSFileManager defaultManager] removeItemAtURL:silent error:NULL];

        if (export.status != AVAssetExportSessionStatusCompleted) {
            completion(nil, export.error.localizedDescription
                ?: [NSString stringWithFormat:@"export status %ld", (long)export.status]);
            return;
        }

        SCILogV(@"still video written: %@ (%@ audio)", output, audioTrack ? @"with" : @"no");
        completion(output, nil);
    });
}

@end
