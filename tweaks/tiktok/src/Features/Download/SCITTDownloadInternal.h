//
//  SCITTDownloadInternal.h
//  Albrhi for TikTok
//
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import "SCITTDownload.h"

// MARK: - Cancel (SCITTDownload.m)

NSUInteger SCITTEpoch(void);
BOOL SCITTCancelledSince(NSUInteger epoch);
void SCITTTrack(NSURLSessionTask *task);
void SCITTArmCancel(void);

@interface SCITTDownload (Shared)
+ (UIViewController *)topViewController;
+ (void)report:(NSString *)message ok:(BOOL)ok;
+ (void)report:(NSString *)message ok:(BOOL)ok since:(NSUInteger)epoch;
@end

// MARK: - Ranking (SCITTDownloadRanking.m)

void SCITTAddBrowserHeaders(NSMutableURLRequest *request);
NSURL *SCITTExternalHDLink(NSString *identifier);
long long SCITTMeasure(NSURL *url, NSString **outKind);
long long SCITTMeasureByRange(NSURL *url, NSString **outKind);

@interface SCITTDownload (Ranking)
+ (NSArray<NSURL *> *)orderByMeasuredSize:(NSArray<NSURL *> *)links origins:(NSArray<NSString *> *)origins;
@end

// MARK: - Pictures (SCITTPhotoFile.m)

BOOL SCITTPerformPhotoChange(void (^changes)(void), NSString **outError);
NSString *SCITTSniffImageKind(NSData *data);
UIImage *SCITTDecodePicture(NSData *data);
NSString *SCITTExtensionForImageKind(NSString *kind);
NSData *SCITTFetchPhoto(NSURL *url, NSString **outNote);
NSURL *SCITTStageAudio(NSURL *remote);
NSData *SCITTAnimatedGIFFromWebP(NSData *data);
BOOL SCITTSavePhotoData(NSData *data, UIImage *image, NSURL *source,
                               NSString **outHow, NSString **outError);

// MARK: - Photo posts (SCITTDownloadPhotos.m)

@interface SCITTDownload (PhotoPostsInternal)
+ (void)askThenSavePhotos:(SCITTMediaItem *)item;
+ (void)saveGroups:(NSArray<NSArray<NSURL *> *> *)groups epoch:(NSUInteger)epoch;
@end
