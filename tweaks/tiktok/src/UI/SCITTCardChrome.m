//
//  SCITTCardChrome.m
//  Albrhi for TikTok
//
//  The dimmed backdrop and the blurred card the welcome screen and the question sheet are both drawn on.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTCardChrome.h"

UIView *SCITTAddBackdrop(UIWindow *window, CGFloat dim) {
    UIView *backdrop = [[UIView alloc] initWithFrame:window.bounds];
    backdrop.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    backdrop.backgroundColor = [UIColor colorWithWhite:0 alpha:dim];
    backdrop.alpha = 0;
    [window addSubview:backdrop];
    return backdrop;
}

UIVisualEffectView *SCITTAddBlurCard(UIView *backdrop, CGFloat cornerRadius) {
    UIVisualEffectView *card = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    card.tag = 1;
    card.layer.cornerRadius = cornerRadius;
    card.layer.cornerCurve = kCACornerCurveContinuous;
    card.clipsToBounds = YES;
    card.layer.borderWidth = 0.5;
    card.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.14].CGColor;
    card.translatesAutoresizingMaskIntoConstraints = NO;
    [backdrop addSubview:card];
    return card;
}

void SCITTPopIn(UIView *backdrop, UIView *card, CGFloat scale, NSTimeInterval duration, CGFloat damping) {
    card.transform = CGAffineTransformMakeScale(scale, scale);
    [UIView animateWithDuration:duration delay:0 usingSpringWithDamping:damping initialSpringVelocity:0
                        options:UIViewAnimationOptionAllowUserInteraction animations:^{
        backdrop.alpha = 1;
        card.transform = CGAffineTransformIdentity;
    } completion:nil];
}
