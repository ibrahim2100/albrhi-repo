#import <Foundation/Foundation.h>

/// A post's sound as a file in the share sheet (Photos cannot hold audio): its own audio asset
/// when it has one, otherwise the track taken out of its video.
@interface SCIAudioExport : NSObject
+ (void)exportAudio:(nullable NSURL *)audio orFromVideo:(nullable NSURL *)video;
@end
