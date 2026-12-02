//
//  SCITTWelcome.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// The first screen after installing (a welcome) and the one after an update (what is new), each shown once.
@interface SCITTWelcome : NSObject

/// Shows the right one if this edition has not been seen, and records that it was when it is actually drawn.
+ (void)showIfNeeded;

/// Shows "what is new" regardless, for the row in Settings that offers it again.
+ (void)show;

@end
