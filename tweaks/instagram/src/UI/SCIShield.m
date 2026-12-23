#import "SCIShield.h"
#import <QuartzCore/QuartzCore.h>
#import "../Utils.h"
#import "../Settings/SCIDiagnosticsViewController.h"

void SCIShieldFromCapture(UIView *view) {
    if (!view || ![SCIUtils getBoolPref:@"hide_buttons_capture"]) return;

    // A private CALayer property the render server reads. Asked for before it is written,
    // because a layer accepts any key through KVC and would swallow a name that means nothing.
    CALayer *layer = view.layer;
    if (![layer respondsToSelector:NSSelectorFromString(@"setDisableUpdateMask:")]) {
        [SCIDiagnostics privacyNote:@"Screenshots · hiding our buttons" value:@"not available on this iOS"];
        return;
    }

    // Bit 1 is left out of a screenshot, bit 4 out of a recording.
    [layer setValue:@((1 << 1) | (1 << 4)) forKey:@"disableUpdateMask"];
}
