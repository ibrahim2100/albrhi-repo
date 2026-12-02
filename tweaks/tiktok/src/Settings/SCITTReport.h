//
//  SCITTReport.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// The diagnostics, on a screen of their own.
@interface SCITTReport : UITableViewController

/// Everything on this screen as plain text -- what the Copy button puts on the pasteboard.
+ (NSString *)reportText;

/// The same, plus the class dumps the ordinary report leaves out.
+ (NSString *)fullReportText;

@end
