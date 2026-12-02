//
//  SCITTExtras.x
//  Albrhi for TikTok
//
//  Smaller features: the profile-visitor log, kept recalled messages, no-repeat, the progress bar.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#import <QuartzCore/QuartzCore.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "SCITTExtras.h"
#import "../../Prefs.h"
#import "../../Diagnostics/SCITTDiagnostics.h"
#import "../../SCILog.h"
#import "../../Localization/SCILocalize.h"
#import "../Messages/SCITTRecalledStore.h"

@interface AWEUserService : NSObject
@end

@interface TIMOMessage : NSObject
@end

@interface TTKProfileViewsPresenter : NSObject
@end

/// 47.1.0 draws a direct text message in `AWEIMTextMessageCellView` (a view, not a table cell: `AWEIMTextMessageTableViewCell` is not in that build).
@interface AWEIMMessage : NSObject
- (long long)serverMessageID;
@end

@interface AWEIMTextMessageCellView : UIView
- (id)message;
- (id)cellViewModel;
- (CAShapeLayer *)bubbleLayer;
- (UIView *)bubbleView;
// Added by the hook below (`%property` / `%new`), declared so the hook body can send them.
@property (nonatomic, strong) id albrhiTintOriginal;
- (void)albrhiSyncRecalledTint;
@end

static NSString *sciExtrasState = nil;
/// How many times each engine class was asked to loop and refused (a tally per class, so the report says which one the feed really uses).
static NSUInteger sciLoopRefusedPlayer = 0, sciLoopRefusedOwn = 0, sciLoopRefusedMain = 0, sciLoopRefusedEngine = 0, sciLoopRefusedSystem = 0, sciLoopRefusedAdapter = 0;
static NSUInteger sciVisitorsSeen = 0;

/// The messages whose sender took them back, by `serverMessageID` -- kept in a file now (`SCITTRecalledStore`, 0.29.0), so a message stays visible.
static NSUInteger sciRecalledSeen = 0, sciRecalledStored = 0, sciTintApplied = 0, sciTintRestored = 0;
static NSString *sciTintState = nil;

/// What the content dictionary turned out to hold, recorded once, and which key was marked.
static NSString *sciContentKeys = nil;
static NSString *sciMarkedKey = nil;
static NSUInteger sciMarkedCount = 0;

/// Where the visitor log lives.
static NSString *const kSCITTVisitorKey = @"albrhi_tt_visitors";

static BOOL SCITTEncodingMatches(Class cls, NSString *selectorName, NSString *expected) {
    Method method = class_getInstanceMethod(cls, NSSelectorFromString(selectorName));
    if (!method) return NO;

    const char *types = method_getTypeEncoding(method);
    return types && [expected isEqualToString:[NSString stringWithUTF8String:types]];
}

#pragma mark - The account limit

%group SCITTAccounts

%hook AWEUserService

- (unsigned long long)maxLoginedAccounts {
    if (!SCIPrefEnabled(SCIPrefUnlimitedAccounts)) return %orig;

    return 99;
}

%end
%end

#pragma mark - A message the sender took back

%group SCITTKeepRecalled

%hook TIMOMessage

- (BOOL)recalled {
    BOOL recalled = %orig;

    if (!SCIPrefEnabled(SCIPrefKeepRecalled)) return recalled;

    if (recalled) {
        id identifier = [self respondsToSelector:@selector(serverMessageID)]
            ? ((id (*)(id, SEL))objc_msgSend)(self, @selector(serverMessageID)) : nil;
        if ([[SCITTRecalledStore shared] track:identifier content:nil]) sciRecalledSeen++;
    }

    return NO;
}

%end
%end

/// The setter, as well as the getter -- the lesson written down twice already (`-bypassOnesie`.
%group SCITTKeepRecalledSetter

%hook TIMOMessage

- (void)setRecalled:(BOOL)recalled {
    if (!recalled || !SCIPrefEnabled(SCIPrefKeepRecalled)) {
        %orig;
        return;
    }

    id identifier = [self respondsToSelector:@selector(serverMessageID)]
        ? ((id (*)(id, SEL))objc_msgSend)(self, @selector(serverMessageID)) : nil;
    id content = [self respondsToSelector:@selector(content)]
        ? ((id (*)(id, SEL))objc_msgSend)(self, @selector(content)) : nil;
    if ([[SCITTRecalledStore shared] track:identifier content:content]) sciRecalledSeen++;
    if ([[SCITTRecalledStore shared] contentFor:identifier]) sciRecalledStored++;

    %orig(NO);
}

%end
%end

#pragma mark - Saying which ones were taken back

%group SCITTMarkRecalled

%hook TIMOMessage

- (id)content {
    id content = %orig;

    if (!SCIPrefEnabled(SCIPrefKeepRecalled)) return content;

    id identifier = [self respondsToSelector:@selector(serverMessageID)]
        ? ((id (*)(id, SEL))objc_msgSend)(self, @selector(serverMessageID)) : nil;
    if (!identifier || ![[SCITTRecalledStore shared] isTracked:identifier]) return content;

    id kept = [[SCITTRecalledStore shared] contentFor:identifier];
    if ([kept isKindOfClass:[NSDictionary class]]) content = kept;

    if (![content isKindOfClass:[NSDictionary class]]) return content;

    // Recorded once, so the next release can name the key instead of matching a shape.
    if (!sciContentKeys) {
        sciContentKeys = [[(NSDictionary *)content allKeys] componentsJoinedByString:@", "];
    }

    NSMutableDictionary *marked = [NSMutableDictionary dictionaryWithDictionary:content];
    NSString *badge = SCILocalized(@"recalled_badge");

    NSString *known = content[@"text"];
    if ([known isKindOfClass:[NSString class]]) {
        if ([known hasPrefix:badge]) return content;
        marked[@"text"] = [badge stringByAppendingString:known];
        sciMarkedKey = @"text";
        sciMarkedCount++;
        return marked;
    }

    for (NSString *key in [(NSDictionary *)content allKeys]) {
        if (![key isKindOfClass:[NSString class]]) continue;
        if ([key rangeOfString:@"text" options:NSCaseInsensitiveSearch].location == NSNotFound) continue;

        NSString *value = content[key];
        if (![value isKindOfClass:[NSString class]]) continue;
        if ([value hasPrefix:badge]) return content;   // already marked: idempotent by content

        marked[key] = [badge stringByAppendingString:value];
        sciMarkedKey = key;
        sciMarkedCount++;
        return marked;
    }
    return content;
}

%end
%end

#pragma mark - Tinting the bubble of a message that was taken back

/// The mark is the bubble's colour, and the first thing every redraw does is ask whether this is still the right message.
%group SCITTRecalledBubble

%hook AWEIMTextMessageCellView

%property (nonatomic, strong) id albrhiTintOriginal;

%new(v@:)
- (void)albrhiSyncRecalledTint {
    BOOL recalled = NO;
    if (SCIPrefEnabled(SCIPrefKeepRecalled)) {
        id message = [self message] ?: [[self cellViewModel] message];
        if ([message respondsToSelector:@selector(serverMessageID)]) {
            recalled = [[SCITTRecalledStore shared] isTracked:@([(AWEIMMessage *)message serverMessageID])];
        }
    }

    CAShapeLayer *layer = [self bubbleLayer];
    UIView *body = [self respondsToSelector:@selector(bubbleView)] ? [self bubbleView] : nil;
    if (![layer isKindOfClass:[CAShapeLayer class]] && !body) return;

    if (recalled) {
        if (!self.albrhiTintOriginal) {
            self.albrhiTintOriginal = @{
                @"fill": layer.fillColor ? (__bridge id)layer.fillColor : (id)[NSNull null],
                @"background": body.backgroundColor ?: (id)[NSNull null],
            };
        }
        UIColor *tint = [UIColor colorWithRed:0.93 green:0.30 blue:0.32 alpha:0.9];
        if (layer) layer.fillColor = tint.CGColor;
        if (body) body.backgroundColor = tint;
        sciTintApplied++;
    } else if (self.albrhiTintOriginal) {
        NSDictionary *original = self.albrhiTintOriginal;
        id fill = original[@"fill"], background = original[@"background"];
        if (layer) layer.fillColor = [fill isKindOfClass:[NSNull class]] ? NULL : (__bridge CGColorRef)fill;
        if (body) body.backgroundColor = [background isKindOfClass:[NSNull class]] ? nil : background;
        self.albrhiTintOriginal = nil;
        sciTintRestored++;
    }
}

- (void)p_setBubbleLayerColor {
    %orig;
    // The app has just written the real colour: whatever was remembered as "the original" is stale.
    self.albrhiTintOriginal = nil;
    [self albrhiSyncRecalledTint];
}

- (void)p_configWithCellViewModel:(id)viewModel oldCellViewModel:(id)oldViewModel {
    %orig;
    [self albrhiSyncRecalledTint];
}

%end
%end

#pragma mark - Who looked at the profile

%group SCITTVisitors

%hook TTKProfileViewsPresenter

- (id)model {
    id visitors = %orig;
    if (!SCIPrefEnabled(SCIPrefVisitorLog)) return visitors;

    if (![visitors isKindOfClass:[NSArray class]] || ![visitors count]) return visitors;

    NSMutableArray *log = [NSMutableArray arrayWithArray:
        [[NSUserDefaults standardUserDefaults] arrayForKey:kSCITTVisitorKey] ?: @[]];

    for (id entry in (NSArray *)visitors) {
        NSString *name = [entry respondsToSelector:@selector(nickname)]
            ? [entry performSelector:@selector(nickname)] : nil;
        if (![name isKindOfClass:[NSString class]] || !name.length) continue;

        if ([log.firstObject isEqualToString:name]) continue;
        [log removeObject:name];
        [log insertObject:name atIndex:0];
        sciVisitorsSeen++;
    }

    while (log.count > 200) [log removeLastObject];

    [[NSUserDefaults standardUserDefaults] setObject:log forKey:kSCITTVisitorKey];
    return visitors;
}

%end
%end

#pragma mark - Installation

NSArray<NSString *> *SCITTVisitorLog(void) {
    return [[NSUserDefaults standardUserDefaults] arrayForKey:kSCITTVisitorKey] ?: @[];
}

NSString *SCITTExtrasReport(void) {
    return [NSString stringWithFormat:
            @"%@; visitors remembered: %lu (%lu seen this launch); recalled messages kept in the file: %lu (new this launch %lu, with content %lu), marked by text: %lu%@%@; bubble tint: %@ (applied %lu, put back %lu); loops refused (feed engine): main %lu, engine %lu, player %lu, own %lu, system %lu, adapter %lu",
            sciExtrasState ?: @"not installed",
            (unsigned long)SCITTVisitorLog().count, (unsigned long)sciVisitorsSeen,
            (unsigned long)[SCITTRecalledStore shared].count, (unsigned long)sciRecalledSeen, (unsigned long)sciRecalledStored,
            (unsigned long)sciMarkedCount,
            sciMarkedKey ? [@" via key " stringByAppendingString:sciMarkedKey] : @"",
            sciContentKeys ? [@"; content keys: " stringByAppendingString:sciContentKeys] : @"",
            sciTintState ?: @"not installed", (unsigned long)sciTintApplied, (unsigned long)sciTintRestored,
            (unsigned long)sciLoopRefusedMain, (unsigned long)sciLoopRefusedEngine, (unsigned long)sciLoopRefusedPlayer,
            (unsigned long)sciLoopRefusedOwn, (unsigned long)sciLoopRefusedSystem, (unsigned long)sciLoopRefusedAdapter];
}

%group SCITTHideOnline

%hook AWEIMActivityStatusReportManager

- (BOOL)p_enableReportOnlineStatus {
    if (!SCIPrefEnabled(SCIPrefHideOnline)) return %orig;
    return NO;
}

- (BOOL)canFetchAsReportCurrentUserActivityStatus {
    if (!SCIPrefEnabled(SCIPrefHideOnline)) return %orig;
    return NO;
}

- (void)p_reportActivityStatusIfNeededWithParams:(id)params {
    if (!SCIPrefEnabled(SCIPrefHideOnline)) {
        %orig;
        return;
    }
    [SCITTDiagnostics recordPrivacyAnswer:@"online status withheld (if-needed)"];
}

- (void)p_reportActivityStatusWithParams:(id)params {
    if (!SCIPrefEnabled(SCIPrefHideOnline)) {
        %orig;
        return;
    }
    [SCITTDiagnostics recordPrivacyAnswer:@"online status withheld"];
}

%end

%end

%group SCITTNoLoop

%hook TTVideoEnginePlayer

- (void)setLooping:(BOOL)looping {
    if (SCIPrefEnabled(SCIPrefNoLoop)) {
        if (looping) sciLoopRefusedPlayer++;
        %orig(NO);
        return;
    }
    %orig;
}

- (BOOL)looping {
    if (!SCIPrefEnabled(SCIPrefNoLoop)) return %orig;
    return NO;
}

%end

%end

%group SCITTNoLoopOwn

%hook TTVideoEngineOwnPlayer

- (void)setLooping:(BOOL)looping {
    if (SCIPrefEnabled(SCIPrefNoLoop)) {
        if (looping) sciLoopRefusedOwn++;
        %orig(NO);
        return;
    }
    %orig;
}

- (BOOL)looping {
    if (!SCIPrefEnabled(SCIPrefNoLoop)) return %orig;
    return NO;
}

%end

%end

%group SCITTNoLoopSystem

%hook TTVideoEngineSYSAVPlayer

- (void)setLooping:(BOOL)looping {
    if (SCIPrefEnabled(SCIPrefNoLoop)) {
        if (looping) sciLoopRefusedSystem++;
        %orig(NO);
        return;
    }
    %orig;
}

- (BOOL)looping {
    if (!SCIPrefEnabled(SCIPrefNoLoop)) return %orig;
    return NO;
}

%end

%end

%group SCITTNoLoopAdapter

%hook TTVideoEngineAdapter

- (void)setLooping:(BOOL)looping {
    if (SCIPrefEnabled(SCIPrefNoLoop)) {
        if (looping) sciLoopRefusedAdapter++;
        %orig(NO);
        return;
    }
    %orig;
}

%end

%end

%group SCITTNoLoopMain

%hook TTKMainOwnPlayer

- (void)setLooping:(BOOL)looping {
    if (SCIPrefEnabled(SCIPrefNoLoop)) {
        if (looping) sciLoopRefusedMain++;
        %orig(NO);
        return;
    }
    %orig;
}

- (BOOL)looping {
    if (!SCIPrefEnabled(SCIPrefNoLoop)) return %orig;
    return NO;
}

- (void)setLoop:(BOOL)loop {
    if (SCIPrefEnabled(SCIPrefNoLoop)) {
        if (loop) sciLoopRefusedMain++;
        %orig(NO);
        return;
    }
    %orig;
}

%end

%end

%group SCITTNoLoopEngine

%hook TTVideoEngine

- (void)setLooping:(BOOL)looping {
    if (SCIPrefEnabled(SCIPrefNoLoop)) {
        if (looping) sciLoopRefusedEngine++;
        %orig(NO);
        return;
    }
    %orig;
}

- (BOOL)looping {
    if (!SCIPrefEnabled(SCIPrefNoLoop)) return %orig;
    return NO;
}

%end

%end

void SCITTInstallExtras(void) {
    NSMutableArray<NSString *> *installed = [NSMutableArray array];
    NSMutableArray<NSString *> *skipped = [NSMutableArray array];

    Class accounts = NSClassFromString(@"AWEUserService");
    if (accounts && SCITTEncodingMatches(accounts, @"maxLoginedAccounts", @"Q16@0:8")) {
        %init(SCITTAccounts);
        [installed addObject:@"-maxLoginedAccounts"];
    } else {
        [skipped addObject:@"AWEUserService -maxLoginedAccounts"];
    }

    Class message = NSClassFromString(@"TIMOMessage");
    if (message && SCITTEncodingMatches(message, @"recalled", @"B16@0:8")) {
        %init(SCITTKeepRecalled);
        [installed addObject:@"-recalled"];
    } else {
        [skipped addObject:@"TIMOMessage -recalled"];
    }

    if (message && SCITTEncodingMatches(message, @"setRecalled:", @"v20@0:8B16")) {
        %init(SCITTKeepRecalledSetter);
        [installed addObject:@"-setRecalled:"];
    } else {
        [skipped addObject:@"TIMOMessage -setRecalled:"];
    }

    // The bubble: every selector this reads or hooks asked of the build first, and the text badge stays as the fallback if any is missing.
    Class cellView = NSClassFromString(@"AWEIMTextMessageCellView");
    if (cellView
        && SCITTEncodingMatches(cellView, @"p_setBubbleLayerColor", @"v16@0:8")
        && SCITTEncodingMatches(cellView, @"p_configWithCellViewModel:oldCellViewModel:", @"v32@0:8@16@24")
        && SCITTEncodingMatches(cellView, @"bubbleLayer", @"@16@0:8")
        && SCITTEncodingMatches(cellView, @"message", @"@16@0:8")
        && SCITTEncodingMatches(NSClassFromString(@"AWEIMMessage") ?: [NSObject class], @"serverMessageID", @"q16@0:8")) {
        %init(SCITTRecalledBubble);
        sciTintState = @"installed: AWEIMTextMessageCellView";
        [installed addObject:@"AWEIMTextMessageCellView (recalled bubble tint)"];
    } else {
        sciTintState = cellView ? @"stood down: a selector is missing or differently typed; the text badge marks instead"
                                : @"stood down: AWEIMTextMessageCellView absent; the text badge marks instead";
        [skipped addObject:@"AWEIMTextMessageCellView (recalled bubble tint)"];
    }

    if (message && SCITTEncodingMatches(message, @"content", @"@16@0:8")) {
        %init(SCITTMarkRecalled);
        [installed addObject:@"-content (recalled mark)"];
    } else {
        [skipped addObject:@"TIMOMessage -content"];
    }

    Class online = NSClassFromString(@"AWEIMActivityStatusReportManager");
    if (online && SCITTEncodingMatches(online, @"p_enableReportOnlineStatus", @"B16@0:8")
               && SCITTEncodingMatches(online, @"p_reportActivityStatusWithParams:", @"v24@0:8@16")) {
        %init(SCITTHideOnline);
        [installed addObject:@"-p_report… (hide online)"];
    } else {
        [skipped addObject:@"AWEIMActivityStatusReportManager -p_report…"];
    }

    struct { const char *name; const char *selector; const char *encoding; int group; } loops[] = {
        { "TTVideoEnginePlayer",      "setLooping:", "v20@0:8B16", 0 },
        { "TTVideoEngineOwnPlayer",   "setLooping:", "v20@0:8B16", 1 },
        { "TTVideoEngineSYSAVPlayer", "setLooping:", "v20@0:8B16", 2 },
        { "TTVideoEngineAdapter",     "setLooping:", "v20@0:8B16", 3 },
        { "TTKMainOwnPlayer",         "setLooping:", "v20@0:8B16", 4 },
        { "TTVideoEngine",            "setLooping:", "v20@0:8B16", 5 },
    };

    for (size_t i = 0; i < sizeof(loops) / sizeof(loops[0]); i++) {
        Class engine = NSClassFromString(@(loops[i].name));
        if (!engine || !SCITTEncodingMatches(engine, @(loops[i].selector), @(loops[i].encoding))) {
            [skipped addObject:[NSString stringWithFormat:@"%s -setLooping:", loops[i].name]];
            continue;
        }

        switch (loops[i].group) {
            case 0: %init(SCITTNoLoop); break;
            case 1: %init(SCITTNoLoopOwn); break;
            case 2: %init(SCITTNoLoopSystem); break;
            case 3: %init(SCITTNoLoopAdapter); break;
            case 4: if (SCITTEncodingMatches(engine, @"setLoop:", @"v20@0:8B16") && SCITTEncodingMatches(engine, @"looping", @"B16@0:8")) %init(SCITTNoLoopMain); else { [skipped addObject:@"TTKMainOwnPlayer -setLoop:/-looping"]; continue; } break;
            case 5: if (SCITTEncodingMatches(engine, @"looping", @"B16@0:8")) %init(SCITTNoLoopEngine); else { [skipped addObject:@"TTVideoEngine -looping"]; continue; } break;
        }
        [installed addObject:[NSString stringWithFormat:@"%s -setLooping: (no loop)", loops[i].name]];
    }

    Class presenter = NSClassFromString(@"TTKProfileViewsPresenter");
    if (presenter && SCITTEncodingMatches(presenter, @"model", @"@16@0:8")) {
        %init(SCITTVisitors);
        [installed addObject:@"-model (visitor log)"];
    } else {
        [skipped addObject:@"TTKProfileViewsPresenter -model"];
    }

    sciExtrasState = [NSString stringWithFormat:@"%@%@",
        installed.count ? [@"installed: " stringByAppendingString:
                              [installed componentsJoinedByString:@", "]]
                        : @"nothing installed",
        skipped.count ? [NSString stringWithFormat:@" — skipped: %@",
                            [skipped componentsJoinedByString:@"; "]]
                      : @""];

    SCILogV(@"[Extras] %@", sciExtrasState);
}
