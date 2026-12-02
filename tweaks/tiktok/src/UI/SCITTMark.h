//
//  SCITTMark.h
//  Albrhi for TikTok
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>

/// The mark: the letter A drawn as one thin line, with its crossbar bent down into the head of a download arrow.
static inline UIImage *SCITTMarkImageWeighted(CGFloat side, UIColor *color, CGFloat weightFraction) {
    UIGraphicsImageRendererFormat *format = [UIGraphicsImageRendererFormat preferredFormat];
    format.opaque = NO;
    UIGraphicsImageRenderer *renderer = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(side, side) format:format];

    return [renderer imageWithActions:^(UIGraphicsImageRendererContext *context) {
        CGFloat u = side;
        CGFloat weight = u * weightFraction;
        [color setStroke];

        // The legs of the A: from the apex to the two feet, joined at the apex with a round join so the top reads as one stroke.
        UIBezierPath *legs = [UIBezierPath bezierPath];
        [legs moveToPoint:CGPointMake(u * 0.17, u * 0.86)];
        [legs addLineToPoint:CGPointMake(u * 0.50, u * 0.14)];
        [legs addLineToPoint:CGPointMake(u * 0.83, u * 0.86)];
        legs.lineWidth = weight;
        legs.lineCapStyle = kCGLineCapRound;
        legs.lineJoinStyle = kCGLineJoinRound;
        [legs stroke];

        CGFloat barY = 0.58;
        CGFloat half = (0.86 - barY) / (0.86 - 0.14) * 0.33;   // distance from the axis to a leg at that height
        UIBezierPath *bar = [UIBezierPath bezierPath];
        [bar moveToPoint:CGPointMake(u * (0.50 - half), u * barY)];
        [bar addLineToPoint:CGPointMake(u * 0.50, u * (barY + half))];
        [bar addLineToPoint:CGPointMake(u * (0.50 + half), u * barY)];
        bar.lineWidth = weight;
        bar.lineCapStyle = kCGLineCapRound;
        bar.lineJoinStyle = kCGLineJoinRound;
        [bar stroke];
    }];
}

static inline UIImage *SCITTMarkImage(CGFloat side, UIColor *color) {
    return SCITTMarkImageWeighted(side, color, 0.075);
}
