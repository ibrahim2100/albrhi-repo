//
//  SCITTRowIcon.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// The icon every row on the settings and report screens shares: one weight, one size, and the outline variant of a symbol where there is one.
static inline UIImage *SCITTRowIcon(NSString *name) {
    UIImageSymbolConfiguration *config =
        [UIImageSymbolConfiguration configurationWithPointSize:19 weight:UIImageSymbolWeightRegular];
    NSString *base = name.length ? name : @"circle";
    NSString *outline = [base hasSuffix:@".fill"] ? [base substringToIndex:base.length - 5] : nil;
    return (outline ? [UIImage systemImageNamed:outline withConfiguration:config] : nil)
        ?: [UIImage systemImageNamed:base withConfiguration:config];
}

/// A coloured rounded tile with the symbol in white, as Settings draws its own rows: tells the sections and their rows apart at a glance.
static inline UIImage *SCITTTileIcon(NSString *name, UIColor *color) {
    const CGFloat side = 30;
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:format];
    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:16 weight:UIImageSymbolWeightSemibold];
    UIImage *glyph = [[UIImage systemImageNamed:name.length ? name : @"circle" withConfiguration:config]
        imageWithTintColor:[UIColor whiteColor] renderingMode:UIImageRenderingModeAlwaysOriginal];

    UIImage *tile = [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        [(color ?: [UIColor systemGrayColor]) setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, 0, side, side) cornerRadius:7] fill];
        [glyph drawAtPoint:CGPointMake((side - glyph.size.width) / 2, (side - glyph.size.height) / 2)];
    }];
    return [tile imageWithRenderingMode:UIImageRenderingModeAlwaysOriginal];
}
