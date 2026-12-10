#import <UIKit/UIKit.h>

/// The tweak's one notice: a dark capsule under the status bar. It takes no touch except
/// the cancel button's, and is safe to call from any thread.
#ifdef __cplusplus
extern "C" {
#endif

/// An icon, a line, an optional second line; goes by itself after `duration`.
void SCIBannerShow(NSString *title, NSString *_Nullable subtitle, NSString *symbol,
                   UIColor *color, NSTimeInterval duration);

/// A download in progress: stays until replaced or hidden. A negative fraction spins instead
/// of filling; `cancel`, when given, adds the ✕.
void SCIBannerProgress(NSString *title, float fraction, void (^_Nullable cancel)(void));

void SCIBannerHide(void);

#ifdef __cplusplus
}
#endif
