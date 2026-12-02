//
//  SCITTClean.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

/// Six switches, each refusing one question TikTok's own code asks: the feed surveys, Tako (TikTok's AI assistant) in the feed.
void SCITTInstallClean(void);

/// What installed, what stood down and why, and how many times each switch refused.
NSString *SCITTCleanReport(void);
