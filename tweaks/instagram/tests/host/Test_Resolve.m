// The resolver that finds a class Instagram rewrote in Swift. It silently matched nothing for
// months because it expected `_TtC…` while class_getName answers `Module.Class`.
#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import "Compat/SCIResolve.h"

BOOL SCILogGateOpen(void) { return NO; }

static int failures = 0;
static void check(BOOL ok, const char *what) {
    printf("  %s %s\n", ok ? "ok  " : "FAIL", what);
    if (!ok) failures++;
}

@interface SCIPlainThing : NSObject
@end
@implementation SCIPlainThing
@end

int main(void) {
    @autoreleasepool {
        Class plain = [SCIPlainThing class];
        // Looked up by the stored name, which the runtime accepts whatever it prints.
        Class swift = objc_getClass("_TtC9SCIModule13SCISwiftThing");
        Class nested = objc_getClass("_TtCC9SCIModule8SCIOuter12SCINestedOne");
        check(swift != Nil && nested != Nil, "the Swift library is loaded");

        check(strcmp(class_getName(swift), "SCIModule.SCISwiftThing") == 0,
              "the runtime hands a Swift class back as Module.Class");
        check(SCIResolveClass(@"SCIPlainThing") == plain, "a plain name resolves to itself");
        check(SCIResolveClass(@"SCISwiftThing") == swift, "a Swift class is found by its plain name");
        check(SCIResolveClass(@"SCINestedOne") != nested, "a nested type is not the class asked for");
        check(SCIResolveClass(@"SCINoSuchThing") == Nil, "an absent name answers nil");

        id object = [[swift alloc] init];
        check(SCIIsSwiftObject(object), "a Swift instance is recognised");
        check(!SCIIsSwiftObject([[plain alloc] init]), "a plain instance is not");
    }
    printf("resolve: %s\n", failures ? "FAILED" : "all passed");
    return failures ? 1 : 0;
}
