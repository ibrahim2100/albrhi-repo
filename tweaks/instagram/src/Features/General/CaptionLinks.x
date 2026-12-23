#import "../../Utils.h"
#import "shared/src/SCIKVC.h"
#import "../../Settings/SCIDiagnosticsViewController.h"
#import <objc/runtime.h>
#import <objc/message.h>

///
/// Makes a web address written in a caption or a comment open when it is tapped.
///
/// Nothing of Instagram's text is rewritten. A tap recognizer of our own sits on its text view and
/// only begins when the finger is on an address, so every other tap reaches Instagram as before.
/// Which character is under the finger is Instagram's own answer: it lays the text out itself,
/// and a second layout of ours would disagree with it on wrapped and right-to-left lines.
///

static const void *kSCILinkRecognizer = &kSCILinkRecognizer;
static const void *kSCILinkTarget = &kSCILinkTarget;

static NSURL *SCIWebLinkAt(UIView *view, CGPoint point) {
    id styled = SCISafeValueForKey(view, @"styledString");
    id text = SCISafeValueForKey(styled, @"attributedString");
    if (![text isKindOfClass:[NSAttributedString class]]) return nil;

    NSString *string = [(NSAttributedString *)text string];
    if ([string rangeOfString:@"."].location == NSNotFound) return nil;

    static NSDataDetector *detector;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ detector = [NSDataDetector dataDetectorWithTypes:NSTextCheckingTypeLink error:NULL]; });

    NSMutableArray<NSTextCheckingResult *> *links = [NSMutableArray array];
    for (NSTextCheckingResult *match in [detector matchesInString:string options:0 range:NSMakeRange(0, string.length)]) {
        NSString *scheme = match.URL.scheme.lowercaseString;
        if (![scheme isEqualToString:@"http"] && ![scheme isEqualToString:@"https"]) continue;
        // "@name.sa" is a mention, not an address.
        if (match.range.location > 0) {
            unichar before = [string characterAtIndex:match.range.location - 1];
            if (before == '@' || before == '#') continue;
        }
        [links addObject:match];
    }
    if (!links.count) return nil;

    // Sent only with the exact signature it was read with; a different one reads wild memory.
    SEL ask = NSSelectorFromString(@"_tapIndexForTapAtPoint:size:inString:");
    Method method = class_getInstanceMethod(object_getClass(view), ask);
    const char *types = method ? method_getTypeEncoding(method) : NULL;
    if (!types || strcmp(types, "q56@0:8{CGPoint=dd}16{CGSize=dd}32@48") != 0) {
        [SCIDiagnostics privacyNote:@"Links · character under the finger" value:types ? @(types) : @"no such method"];
        return nil;
    }

    NSInteger index = ((NSInteger (*)(id, SEL, CGPoint, CGSize, id))objc_msgSend)(view, ask, point, view.bounds.size, text);
    for (NSTextCheckingResult *match in links) {
        if (index >= 0 && NSLocationInRange((NSUInteger)index, match.range)) return match.URL;
    }
    return nil;
}

@interface SCILinkTapper : NSObject <UIGestureRecognizerDelegate>
@end

@implementation SCILinkTapper

+ (instancetype)shared {
    static SCILinkTapper *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ shared = [[SCILinkTapper alloc] init]; });
    return shared;
}

- (BOOL)gestureRecognizerShouldBegin:(UIGestureRecognizer *)recognizer {
    NSURL *url = SCIWebLinkAt(recognizer.view, [recognizer locationInView:recognizer.view]);
    objc_setAssociatedObject(recognizer, kSCILinkTarget, url, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    return url != nil;
}

// Instagram's own tap (open the caption, open the post) waits for ours to fail, which it does
// at once anywhere that is not an address.
- (BOOL)gestureRecognizer:(UIGestureRecognizer *)recognizer
    shouldBeRequiredToFailByGestureRecognizer:(UIGestureRecognizer *)other {
    return [other isKindOfClass:[UITapGestureRecognizer class]];
}

- (void)tapped:(UITapGestureRecognizer *)recognizer {
    NSURL *url = objc_getAssociatedObject(recognizer, kSCILinkTarget);
    if (!url) return;
    [SCIDiagnostics privacyCount:@"Links · opened from text"];
    [[UIApplication sharedApplication] openURL:url options:@{} completionHandler:nil];
}

@end

%hook IGCoreTextView

- (void)setStyledString:(id)string {
    %orig;

    UIView *view = (UIView *)self;
    if (objc_getAssociatedObject(view, kSCILinkRecognizer) || ![SCIUtils getBoolPref:@"caption_links"]) return;

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:[SCILinkTapper shared]
                                                                          action:@selector(tapped:)];
    tap.delegate = [SCILinkTapper shared];
    [view addGestureRecognizer:tap];
    objc_setAssociatedObject(view, kSCILinkRecognizer, tap, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
}

%end
