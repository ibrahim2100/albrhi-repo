//
//  SCITTDownload.h
//  Albrhi for TikTok
//
//  One way to save a video, and the only one.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import "../Media/SCITTMedia.h"

NS_ASSUME_NONNULL_BEGIN

@interface SCITTDownload : NSObject

/// Fetches the video and puts it in Photos, showing progress over whatever is on screen.
+ (void)save:(SCITTMediaItem *)item;

@end

@interface SCITTDownload (PhotoPosts)
/// Saves one picture per group, taking the first link in each group whose bytes decode.
+ (void)savePhotos:(NSArray<NSArray<NSURL *> *> *)groups;
@end

/// What the candidate links measured, and which one was taken.
NSString *SCITTMeasuredReport(void);

/// What the last save attempt actually did, in the words of whatever refused it -- an HTTP status, Photos' own reason.
NSString *SCITTDownloadReport(void);

/// Records that state.
void SCITTRecordDownload(NSString *state);

NS_ASSUME_NONNULL_END
