//
//  SCITTRuntime.h
//  Albrhi for TikTok
//
//  Asking TikTok's classes what they declare before touching them. A class or selector this build lacks is skipped, never assumed.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/message.h>
#import <objc/runtime.h>

/// Whether `cls` declares `selector` with exactly this type encoding (instance method, or class method when `classMethod`).
static inline BOOL SCITTMethodIs(Class cls, BOOL classMethod, const char *selector, const char *encoding) {
    if (!cls) return NO;
    Method method = class_getInstanceMethod(classMethod ? object_getClass(cls) : cls, sel_registerName(selector));
    const char *types = method ? method_getTypeEncoding(method) : NULL;
    return types && strcmp(types, encoding) == 0;
}

static inline BOOL SCITTInstanceMethodIs(Class cls, const char *selector, const char *encoding) {
    return SCITTMethodIs(cls, NO, selector, encoding);
}

static inline BOOL SCITTClassMethodIs(Class cls, const char *selector, const char *encoding) {
    return SCITTMethodIs(cls, YES, selector, encoding);
}

/// The answer of `-name` on `object`, only when the object declares it as returning an object (a scalar getter read as an object crashes).
static inline id SCITTObjectAnswer(id object, NSString *name) {
    if (!object) return nil;
    SEL selector = NSSelectorFromString(name);
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    const char *types = method ? method_getTypeEncoding(method) : NULL;
    if (!types || types[0] != '@') return nil;
    return ((id (*)(id, SEL))objc_msgSend)(object, selector);
}

/// The view controller a view belongs to: the first one up the responder chain.
static inline UIViewController *SCITTViewControllerOf(UIView *view) {
    UIResponder *responder = view;
    for (NSInteger step = 0; responder && step < 30; step++, responder = responder.nextResponder) {
        if ([responder isKindOfClass:[UIViewController class]]) return (UIViewController *)responder;
    }
    return nil;
}
