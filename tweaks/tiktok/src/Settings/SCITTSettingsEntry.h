//
//  SCITTSettingsEntry.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

/// A row at the top of TikTok's own Settings screen that opens Albrhi's. The two-finger hold stays.
void SCITTInstallSettingsEntry(void);

NSString *SCITTSettingsEntryReport(void);

/// YES once the row hook is attached.
BOOL SCITTSettingsEntryInstalled(void);
