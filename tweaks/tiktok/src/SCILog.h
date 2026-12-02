#import <Foundation/Foundation.h>
#import "shared/src/SCILogGate.h"

/// Logging, off unless the verbose_logging preference is on.
static inline BOOL SCIVerboseLogging(void) {
    return SCILogGateOpen();
}

#define SCILogV(fmt, ...)                                                    \
    do {                                                                     \
        if (SCIVerboseLogging()) {                                           \
            NSLog(@"[AlbrhiTT] " fmt, ##__VA_ARGS__);                        \
        }                                                                    \
    } while (0)
