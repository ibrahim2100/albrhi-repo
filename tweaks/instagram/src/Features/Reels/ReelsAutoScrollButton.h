#import <UIKit/UIKit.h>

/// The button's tag, so the row measurements beside it do not count it as one of Instagram's.
static const NSInteger SCIAutoScrollButtonTag = 0x5CA57;

#ifdef __cplusplus
extern "C" {
#endif

/// Places (or removes) the auto-scroll button above the reels action column.
void SCIRefreshAutoScrollButton(UIView *bar);

#ifdef __cplusplus
}
#endif
