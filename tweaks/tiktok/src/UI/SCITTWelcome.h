//
//  SCITTWelcome.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// The update screen: what this release changed, said lightly, once.
@interface SCITTWelcome : NSObject

/// Shows it if this edition has not been seen, and records that it was when it is actually drawn.
+ (void)showIfNeeded;

/// Shows it regardless, for the row in Settings that offers it again.
+ (void)show;

@end
