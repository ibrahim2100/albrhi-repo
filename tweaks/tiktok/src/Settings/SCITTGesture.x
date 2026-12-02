//
//  SCITTGesture.x
//  Albrhi for TikTok
//
//  Opens the settings with a two-finger hold.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "SCITTGesture.h"
#import "SCITTStatus.h"
#import "SCITTSettingsEntry.h"
#import "../Prefs.h"
#import "../UI/SCITTWelcome.h"
#import "../SCILog.h"

@interface SCITTGestureTarget : NSObject
+ (instancetype)shared;
- (void)fired:(UILongPressGestureRecognizer *)recogniser;
@end

@implementation SCITTGestureTarget

+ (instancetype)shared {
    static SCITTGestureTarget *shared = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [[SCITTGestureTarget alloc] init]; });
    return shared;
}

- (void)fired:(UILongPressGestureRecognizer *)recogniser {
    if (recogniser.state != UIGestureRecognizerStateBegan) return;

    BOOL wanted = [[NSUserDefaults standardUserDefaults] boolForKey:SCIPrefGestureOpen];
    if (!wanted && SCIPanelAllowsThisApp() && SCITTSettingsEntryInstalled()) return;
    [SCITTStatus present];
}

@end


static void SCITTAttachGesture(UIWindow *window) {
    if (!window) return;

    static const char *marker = "SCITTGesture";
    if (objc_getAssociatedObject(window, marker)) return;
    objc_setAssociatedObject(window, marker, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);

    UILongPressGestureRecognizer *hold =
        [[UILongPressGestureRecognizer alloc] initWithTarget:[SCITTGestureTarget shared]
                                                      action:@selector(fired:)];
    hold.numberOfTouchesRequired = 2;
    hold.minimumPressDuration = 0.65;

    hold.cancelsTouchesInView = NO;
    hold.delaysTouchesBegan = NO;
    hold.delaysTouchesEnded = NO;

    [window addGestureRecognizer:hold];
    SCILogV(@"gesture attached to %@", window);

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [SCITTWelcome showIfNeeded];
    });
}


%group Gesture

%hook UIWindow

- (void)makeKeyAndVisible {
    %orig;
    SCITTAttachGesture(self);
}

%end

%end


void SCITTInstallGesture(void) {
    %init(Gesture);
}
