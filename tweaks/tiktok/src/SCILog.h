#import <Foundation/Foundation.h>
#import "shared/src/SCILogGate.h"

///
/// Logging, off unless the verbose_logging preference is on.
///
/// A copy of the other tweaks' rather than a shared header, for the reason written in the
/// others': nothing moves into shared/ until a second consumer needs it and the shape it
/// needs is known.
///
static inline BOOL SCIVerboseLogging(void) {
    return SCILogGateOpen();
}

#define SCILogV(fmt, ...)                                                    \
    do {                                                                     \
        if (SCIVerboseLogging()) {                                           \
            NSLog(@"[AlbrhiTT] " fmt, ##__VA_ARGS__);                        \
        }                                                                    \
    } while (0)
