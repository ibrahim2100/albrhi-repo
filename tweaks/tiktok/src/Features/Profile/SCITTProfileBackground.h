//
//  SCITTProfileBackground.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

/// Opens TikTok's own profile-background editor, which is in the binary and shipped switched off.
void SCITTInstallProfileBackground(void);

/// What installed, what stood down and why, and how many times each of the two answered.
NSString *SCITTProfileBackgroundReport(void);
