//
//  SCITTPlaybackProbe.x
//  Albrhi for TikTok
//
//  Reads a method's real signature before it is hooked.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "SCITTPlaybackProbe.h"

static NSString *sciEncoding = nil;

/// No hook.
void SCITTInstallPlaybackProbe(void) {
    Class controller = NSClassFromString(@"AWEVideoPlayBitrateControler");
    if (!controller) {
        sciEncoding = @"AWEVideoPlayBitrateControler is not in this build";
        return;
    }

    SEL selector = NSSelectorFromString(
        @"willSelectBitrateFromModels:duration:trategyType:autoBitrateModel:");

    Method method = class_getInstanceMethod(controller, selector);
    if (!method) {
        sciEncoding = @"the class is here; that selector is not on it";
        return;
    }

    const char *encoding = method_getTypeEncoding(method);
    sciEncoding = encoding
        ? [NSString stringWithFormat:@"%s (%u args)", encoding, method_getNumberOfArguments(method)]
        : @"the method is here and reports no type encoding";
}

NSString *SCITTPlaybackReport(void) {
    return sciEncoding ?: @"not read yet this launch";
}
