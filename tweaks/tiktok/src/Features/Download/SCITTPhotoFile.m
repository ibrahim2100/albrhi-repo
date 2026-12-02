//
//  SCITTPhotoFile.m
//  Albrhi for TikTok
//
//  Bytes to pictures, and pictures to Photos.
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

/// One change request, run and waited on (Photos serialises them anyway, and eight fired at once complete in a random order).
BOOL SCITTPerformPhotoChange(void (^changes)(void), NSString **outError) {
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

/// What a blob of bytes is, from its own signature.
NSString *SCITTSniffImageKind(NSData *data) {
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

/// The picture these bytes hold, or nil when nothing on this phone can read them.
UIImage *SCITTDecodePicture(NSData *data) {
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
NSString *SCITTExtensionForImageKind(NSString *kind) {
    if ([kind isEqualToString:@"JPEG"]) return @"jpg";
    if ([kind isEqualToString:@"PNG"]) return @"png";
    if ([kind isEqualToString:@"GIF"]) return @"gif";
    if ([kind isEqualToString:@"WebP"]) return @"webp";
    if ([kind isEqualToString:@"HEIC"]) return @"heic";
    return nil;
}

/// Downloads one picture and says what happened when it does not arrive.
NSData *SCITTFetchPhoto(NSURL *url, NSString **outNote) {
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

/// The post's sound on disk with an extension `AVURLAsset` can act on: TikTok's music links carry no extension, and AVFoundation picks its parser by it.
NSURL *SCITTStageAudio(NSURL *remote) {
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
NSData *SCITTAnimatedGIFFromWebP(NSData *data) {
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

/// Saves one downloaded picture, trying three ways and naming the one that worked.
BOOL SCITTSavePhotoData(NSData *data, UIImage *image, NSURL *source,
                               NSString **outHow, NSString **outError) {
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
        *outError = [NSString stringWithFormat:@"%@ [%@, %lu bytes, named %@; tried: as posted%@]",
                     error ?: @"refused", kind, (unsigned long)data.length,
                     options.originalFilename,
                     image ? @", JPEG, UIImage" : @" only — nothing could decode it"];
    }
    return NO;
}

