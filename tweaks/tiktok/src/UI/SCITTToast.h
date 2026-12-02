//
//  SCITTToast.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// A banner at the top of the screen that never takes a touch.
@interface SCITTToast : NSObject

/// Shows the banner, or updates the one already on screen.
+ (void)showText:(NSString *)text symbol:(NSString *)symbol progress:(CGFloat)progress;

/// What the cancel button on a progress banner does.
+ (void)setCancelHandler:(nullable void (^)(void))handler;

/// The final state of a download the person cancelled: neutral, no bar and no button, so it reads as "done as asked" and not as a failure or a success.
+ (void)finishCancelledWithText:(NSString *)text;

/// Replaces whatever is showing with a final state and takes it away after a moment.
+ (void)finishWithText:(NSString *)text ok:(BOOL)ok;

/// An information banner: an icon and a line, no progress bar and no green check.
+ (void)noticeWithText:(NSString *)text symbol:(NSString *)symbol;

/// Takes it away now.
+ (void)dismiss;

@end

NS_ASSUME_NONNULL_END
