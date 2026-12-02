//
//  SCITTConfirm.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

/// Installs the confirmation hooks.
void SCITTInstallConfirm(void);

/// What the confirmations have done this launch: asked, allowed, cancelled -- and which hook points attached at all.
NSString *SCITTConfirmReport(void);
