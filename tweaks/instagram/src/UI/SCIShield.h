#import <UIKit/UIKit.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Leaves a button of ours on screen and out of screenshots and screen recordings, while
/// `hide_buttons_capture` is on. Where the system has no such property the button stays as it was.
void SCIShieldFromCapture(UIView *view);

#ifdef __cplusplus
}
#endif
