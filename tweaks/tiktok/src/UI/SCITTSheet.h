//
//  SCITTSheet.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// One choice on a sheet.
@interface SCITTSheetAction : NSObject

@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *symbol;
/// The accent-filled row.
@property (nonatomic, assign) BOOL primary;
@property (nonatomic, copy) void (^handler)(void);

+ (instancetype)title:(NSString *)title
               symbol:(NSString *)symbol
              primary:(BOOL)primary
              handler:(void (^)(void))handler;

@end

/// The tweak's own dialog, in the tweak's own material.
@interface SCITTSheet : NSObject

/// Shows the sheet.
+ (void)showTitle:(NSString *)title
          message:(NSString *)message
           symbol:(NSString *)symbol
          actions:(NSArray<SCITTSheetAction *> *)actions
           cancel:(NSString *)cancel;

/// Whether there is a window to draw in.
+ (BOOL)canPresent;

@end
