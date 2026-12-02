//
//  TikTokHeaders.h
//  Albrhi for TikTok
//
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

/// The feed/detail model for one video.
@interface AWEAwemeModel : NSObject
@property (nonatomic, readonly) BOOL isAds;
@property (nonatomic, readonly) BOOL isAd;
@property (nonatomic, readonly) BOOL isAdItem;
@property (nonatomic, readonly) BOOL isAdsOrPseudoAds;
- (instancetype)initWithDictionary:(NSDictionary *)dictionary error:(NSError **)error;
@end

/// The URL container `AWEAwemeModel.videoModel.playAddr` resolves to.
@interface AWEURLModel : NSObject
- (nullable id)bestURLtoDownload;
@end
