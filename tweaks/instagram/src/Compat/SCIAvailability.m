#import "SCIAvailability.h"

static NSMutableSet<NSString *> *SCIGone(void) {
    static NSMutableSet *gone;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ gone = [NSMutableSet set]; });
    return gone;
}

void SCIMarkUnavailable(NSString *defaultsKey) {
    if (!defaultsKey.length) return;
    @synchronized (SCIGone()) { [SCIGone() addObject:defaultsKey]; }
}

BOOL SCIIsUnavailable(NSString *defaultsKey) {
    if (!defaultsKey.length) return NO;
    @synchronized (SCIGone()) { return [SCIGone() containsObject:defaultsKey]; }
}
