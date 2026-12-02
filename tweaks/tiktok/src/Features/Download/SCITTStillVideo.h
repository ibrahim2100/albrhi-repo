//
//  SCITTStillVideo.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// One picture plus the post's sound, written as a video.
@interface SCITTStillVideo : NSObject

/// Writes `image` for `seconds` with the audio at `audioURL` over it, then hands back a file URL.
+ (void)renderImage:(UIImage *)image
           audioURL:(NSURL *)audioURL
            seconds:(NSTimeInterval)seconds
         completion:(void (^)(NSURL *file, NSString *failure))completion;

@end
