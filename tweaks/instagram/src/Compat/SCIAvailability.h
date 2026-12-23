//
//  SCIAvailability.h
//  Albrhi
//
//  Which switches have nothing behind them on this build of Instagram.
//
//  A switch that can be turned on and then does nothing is a screen that lies. A hook that finds its
//  method gone says so here, and the settings screen draws that row dimmed with the reason.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

void SCIMarkUnavailable(NSString *defaultsKey);
BOOL SCIIsUnavailable(NSString *defaultsKey);

#ifdef __cplusplus
}
#endif
