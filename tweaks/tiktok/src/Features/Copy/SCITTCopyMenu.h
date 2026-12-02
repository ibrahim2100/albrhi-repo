//
//  SCITTCopyMenu.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

NS_ASSUME_NONNULL_BEGIN

/// A dropdown that opens beside the download button and lets the person copy one thing about the video at a time: the video's link, its caption.
void SCITTShowCopyMenu(id _Nullable awemeModel, UIView *_Nullable anchor);

/// Whether the dropdown is on screen now.
BOOL SCITTCopyMenuIsOpen(void);

/// How many menus were asked for, how many had anything to offer, how many rows were copied, and where the last links came from.
NSString *SCITTCopyReport(void);

NS_ASSUME_NONNULL_END
