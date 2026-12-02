//
//  SCITTButton.h
//  Albrhi for TikTok
//
//  The download button in the feed, the publish date beside the account name, and the hold that opens the copy menu.
//  The public face of Features/Button; the modules share `SCITTButtonInternal.h`.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// Installs every hook of this feature. Safe to call unconditionally: a class or selector the build lacks is skipped and named in the report.
void SCITTInstallButton(void);

/// Whether a hold began on one of our download buttons, and if so opens the copy menu for the video it belongs to. Asked by the window's touch
/// follower (`SCITTHold.x`). NO when the copy menu is off or the view is not ours.
BOOL SCITTCopyHoldOnDownloadButton(UIView *hit);

/// Whether a touch beginning on this view begins on one of our download buttons while the copy menu is on. Asked at touch-down so TikTok's own
/// long-press panel (the same hold) can be kept from opening under the menu.
BOOL SCITTTouchIsOnCopyButton(UIView *hit);

/// For the Status screen: which rail attached, what was placed where, and the button's current design.
NSString *SCITTButtonReport(void);

/// For the Status screen: how far the publish date got, stage by stage.
NSString *SCITTDateReport(void);
