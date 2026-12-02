//
//  SCITTLinks.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

/// Opens an address TikTok does not own in Safari instead of TikTok's own browser, at every door the app is known to use for one: its router.
void SCITTInstallLinks(void);

/// Which door answered how often, the host of the last address handed over.
NSString *SCITTLinksReport(void);
