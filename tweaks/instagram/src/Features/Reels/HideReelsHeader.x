#import "../../Utils.h"
#import "../../Compat/SCIResolve.h"

@interface IGSundialViewerNavigationBar : UIView
@end

%hook IGSundialViewerNavigationBarOld
- (void)didMoveToWindow {
    %orig;

    if ([SCIUtils getBoolPref:@"hide_reels_header"]) {
        SCILogV(@"[SCInsta] Hiding reels header");

        [self removeFromSuperview];
    }
}
%end

// 457 has no "Old" bar, only the Swift one. Hidden, not removed: the controller keeps talking to it.
%group SCIgReelsHeaderSwift
%hook IGSundialViewerNavigationBar
- (void)didMoveToWindow {
    %orig;

    if ([SCIUtils getBoolPref:@"hide_reels_header"]) {
        [(UIView *)self setHidden:YES];
    }
}
%end
%end

%ctor {
    %init;

    if (!NSClassFromString(@"IGSundialViewerNavigationBarOld")) {
        Class bar = SCIResolveClass(@"IGSundialViewerNavigationBar");
        if (bar) %init(SCIgReelsHeaderSwift, IGSundialViewerNavigationBar = bar);
    }
}
