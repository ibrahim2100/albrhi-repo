#import "../../Utils.h"
#import "../../Localization/SCILocalize.h"
#import "../../Compat/SCIResolve.h"
#import <objc/runtime.h>

@interface IGQuickSnapCaptureButton : UIView
@end

// Helper: returns false when the feature is enabled, otherwise the original value.
static inline _Bool _quicksnapValue(_Bool orig) {
    return [SCIUtils getBoolPref:@"disable_instants_creation"] ? false : orig;
}

// Demangled name: IGQuickSnapExperimentation.IGQuickSnapExperimentationHelper
%hook _TtC26IGQuickSnapExperimentation32IGQuickSnapExperimentationHelper
+ (_Bool)isQuicksnapEnabled:(id)enabled {
    _Bool orig = %orig(enabled);
    return _quicksnapValue(orig);
}
+ (_Bool)isQuicksnapEnabledInFeed:(id)feed {
    _Bool orig = %orig(feed);
    return _quicksnapValue(orig);
}
+ (_Bool)isQuicksnapEnabledInInbox:(id)inbox {
    _Bool orig = %orig(inbox);
    return _quicksnapValue(orig);
}
+ (_Bool)isQuicksnapEnabledInStories:(id)stories {
    _Bool orig = %orig(stories);
    return _quicksnapValue(orig);
}
+ (_Bool)isQuicksnapEnabledInNotesTray:(id)tray {
    _Bool orig = %orig(tray);
    return _quicksnapValue(orig);
}
+ (_Bool)isQuicksnapEnabledInNotesTrayWithPeek:(id)peek {
    _Bool orig = %orig(peek);
    return _quicksnapValue(orig);
}
+ (_Bool)isQuicksnapEnabledInNotesTrayWithPog:(id)pog {
    _Bool orig = %orig(pog);
    return _quicksnapValue(orig);
}
+ (_Bool)isQuicksnapNotesTrayEmptyPogEnabled:(id)enabled {
    _Bool orig = %orig(enabled);
    return _quicksnapValue(orig);
}
%end

// **457 keeps only two of those answers**, so hiding the entry points no longer holds and the
// block is where a snap is actually taken: the capture button's press.
%group SCIgQuickSnapCapture

%hook IGQuickSnapCaptureButton
- (void)handlePressGesture:(UIGestureRecognizer *)gesture {
    if (![SCIUtils getBoolPref:@"disable_instants_creation"]) {
        %orig;
        return;
    }
    if (gesture.state == UIGestureRecognizerStateBegan || gesture.state == UIGestureRecognizerStateEnded) {
        [SCIUtils showToastForDuration:1.6 title:SCILocalized(@"instants_blocked")];
    }
}
%end

%end

%ctor {
    // The ungrouped hooks above; Logos stops writing this call once a file has a %ctor.
    %init;

    Class capture = SCIResolveClass(@"IGQuickSnapCaptureButton");
    if (capture && class_getInstanceMethod(capture, @selector(handlePressGesture:))) {
        %init(SCIgQuickSnapCapture, IGQuickSnapCaptureButton = capture);
    }
}
