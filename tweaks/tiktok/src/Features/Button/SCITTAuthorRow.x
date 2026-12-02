//
//  SCITTAuthorRow.x
//  Albrhi for TikTok
//
//  The two things the date needs from TikTok's author row (the account name line at the bottom left):
//    * when the row is laid out, or its name button changes size (the name arrives after the row is first laid out), the date is measured again,
//      or it would be drawn on top of the wider name;
//    * TikTok draws a date of its own in this row in some feeds; while this tweak draws one for a video, TikTok's is answered "not shown" for that
//      video. The decision is answered, not a view hidden, and only when the video carries a date to draw.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "SCITTButtonInternal.h"
#import "../../Prefs.h"
#import "shared/src/SCIKVC.h"

@interface AWEPlayInteractionAuthorUserNameButton : UIButton
@end

@interface AWEPlayInteractionAuthorView : UIView
@end

@interface AWEPlayInteractionAuthorElement : NSObject
@end

%group AuthorName
%hook AWEPlayInteractionAuthorUserNameButton
- (void)layoutSubviews {
    %orig;
    SCITTRelayoutDateBesideName(self);
}
%end
%end

%group AuthorRow
%hook AWEPlayInteractionAuthorView
- (void)layoutSubviews {
    %orig;
    SCITTRelayoutDateInRow(self);
}
%end
%end

%group NativeStamp
%hook AWEPlayInteractionAuthorElement
- (BOOL)shouldShowTimeStampLabel {
    BOOL original = %orig;
    SCITTDateCountStamp(0);
    if (!original) return original;
    SCITTDateCountStamp(1);
    if (!SCIPrefEnabled(SCIPrefVideoDate)) return original;

    NSNumber *created = SCISafeNumberForKey(SCISafeValueForKey(self, @"model"), @"createTime");
    if (!created || created.doubleValue <= 0) return original;

    SCITTDateCountStamp(2);
    return NO;
}
%end
%end

void SCITTAuthorRowInstall(void) {
    if (NSClassFromString(@"AWEPlayInteractionAuthorUserNameButton")) {
        %init(AuthorName);
    }

    if (NSClassFromString(@"AWEPlayInteractionAuthorView")) {
        %init(AuthorRow);
    }

    Class element = NSClassFromString(@"AWEPlayInteractionAuthorElement");
    Method stamp = element ? class_getInstanceMethod(element, sel_registerName("shouldShowTimeStampLabel")) : NULL;
    const char *types = stamp ? method_getTypeEncoding(stamp) : NULL;
    if (types && strcmp(types, "B16@0:8") == 0) {
        %init(NativeStamp);
    }
}
