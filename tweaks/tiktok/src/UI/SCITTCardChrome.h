//
//  SCITTCardChrome.h
//  Albrhi for TikTok
//
//  The dimmed backdrop and the blurred card the welcome screen and the question sheet are both drawn on.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// A full-window dim view, added to `window`, starting transparent.
UIView *SCITTAddBackdrop(UIWindow *window, CGFloat dim);

/// A dark blurred card added to `backdrop`, tagged 1, not yet positioned.
UIVisualEffectView *SCITTAddBlurCard(UIView *backdrop, CGFloat cornerRadius);

/// Fades the backdrop in while the card springs up from `scale`.
void SCITTPopIn(UIView *backdrop, UIView *card, CGFloat scale, NSTimeInterval duration, CGFloat damping);
