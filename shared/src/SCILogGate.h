//
//  SCILogGate.h
//  Albrhi — shared
//
//  Whether verbose logging is on, asked cheaply.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import <CoreFoundation/CoreFoundation.h>

/// `verbose_logging` is off for nearly everybody, so the question "is it on" is asked far more often than it is ever answered yes: every `SCILogV` in a
/// hook sits on a path the app runs by the thousand, and each used to read the app's preferences to find that out. The answer is now kept and asked of
/// the preferences again at most every two seconds, which is also how long a change in Settings takes to be seen. A race on the two statics is harmless:
/// the worst outcome is one extra read or one line logged a moment late.
static inline BOOL SCILogGateOpen(void) {
    static BOOL on = NO;
    static CFAbsoluteTime checked = 0;
    CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();
    if (now - checked > 2.0) {
        on = [[NSUserDefaults standardUserDefaults] boolForKey:@"verbose_logging"];
        checked = now;
    }
    return on;
}
