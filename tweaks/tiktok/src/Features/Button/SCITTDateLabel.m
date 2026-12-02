//
//  SCITTDateLabel.m
//  Albrhi for TikTok
//
//  The publish date, drawn as a child of TikTok's author row beside the account name, and the country flag over the rail.
//
//  A child of the row, not a sibling: TikTok hides and shows the row itself, so the label goes and comes with the name by construction.
//  The geometry it needs (the name's frame, the row's size) is not true when a video is bound, so the label carries the button it belongs to
//  and measures itself again whenever it is laid out; a bind that finds no row yet is retried a moment later (TikTok fills the row after it
//  hands the controller its model).
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import "SCITTButtonInternal.h"
#import "../../Prefs.h"

const NSInteger kSCIDateTag = 0x5344;
const NSInteger kSCIFlagTag = 0x5345;

// MARK: - Counters
//
// "The date did not appear" is several different faults, so each stage counts itself: not reached, switched off, no date on the item, no row
// found, drawn.
static NSUInteger sciDateCalls, sciDateNoHost, sciDateOff, sciDateNoDate, sciDatePlaced;
static NSUInteger sciDateAboveName;     // drawn in the author row
static NSUInteger sciDateBeside;        // laid out beside the name
static NSUInteger sciDateOnRail;        // no author row found, so no date
static NSUInteger sciNameRelayouts;     // the name changed size and the date was measured again
static NSUInteger sciStampAsked, sciStampWanted, sciStampHeld;
static BOOL sciDateRetrying;            // inside a retry: its counter must not be reset by its own call
static NSString *sciDateAuthorWhy;      // why the last search for the row found nothing
static NSString *sciDateLast;

void SCITTDateCountStamp(int what) {
    if (what == 0) sciStampAsked++;
    else if (what == 1) sciStampWanted++;
    else sciStampHeld++;
}

NSString *SCITTDateReport(void) {
    return [NSString stringWithFormat:
            @"%lu call(s) → %lu with no host yet → %lu off → %lu without a date → %lu drawn (%lu in the author row, %lu layouts beside the name, "
            @"%lu re-measured when the name resized, %lu with no author row found, so no date%@)%@ | TikTok's own timestamp: asked %lu, wanted %lu, "
            @"held back for ours %lu",
            (unsigned long)sciDateCalls, (unsigned long)sciDateNoHost, (unsigned long)sciDateOff, (unsigned long)sciDateNoDate,
            (unsigned long)sciDatePlaced, (unsigned long)sciDateAboveName, (unsigned long)sciDateBeside, (unsigned long)sciNameRelayouts,
            (unsigned long)sciDateOnRail,
            sciDateAuthorWhy.length ? [@"; last miss: " stringByAppendingString:sciDateAuthorWhy] : @"",
            sciDateLast.length ? [@" — last: " stringByAppendingString:sciDateLast] : @"",
            (unsigned long)sciStampAsked, (unsigned long)sciStampWanted, (unsigned long)sciStampHeld];
}

// MARK: - The label

@implementation SCITTDateLabel

- (void)didMoveToWindow {
    [super didMoveToWindow];
    SCITTLayoutDateLabel(self, self.sciButton);
}

// Safe to measure here: the result is a function of the button's frame alone and an equal frame is not written again, so a pass that settles
// nothing stops after one.
- (void)layoutSubviews {
    [super layoutSubviews];
    SCITTLayoutDateLabel(self, self.sciButton);
}

@end

// MARK: - Finding TikTok's views

static UIViewController *SCITTControllerOfView(UIView *view) {
    UIResponder *responder = view;
    for (NSInteger i = 0; responder && i < 30; i++, responder = responder.nextResponder) {
        if ([responder isKindOfClass:[UIViewController class]]) return (UIViewController *)responder;
    }
    return nil;
}

/// The author row (`AWEPlayInteractionAuthorView`) of the video this button belongs to, or nil. Only a row under the same controller counts: climbing
/// far enough reaches a container that also holds the neighbouring videos' cells, and their rows would put a date over somebody else's name.
static UIView *SCITTFindAuthorView(UIView *button) {
    static Class authorClass = Nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ authorClass = NSClassFromString(@"AWEPlayInteractionAuthorView"); });
    if (!authorClass || !button) { sciDateAuthorWhy = @"the author row class is not in this build"; return nil; }

    UIViewController *owner = SCITTControllerOfView(button);
    if (!owner) { sciDateAuthorWhy = @"the button has no view controller above it"; return nil; }

    NSUInteger mismatched = 0, visited = 0;
    UIView *ancestor = button.superview;
    for (NSInteger up = 0; ancestor && up < 8; up++, ancestor = ancestor.superview) {
        NSMutableArray<UIView *> *queue = [NSMutableArray arrayWithObject:ancestor];
        NSUInteger seen = 0;
        for (NSUInteger i = 0; i < queue.count && seen < 4000; i++, seen++) {
            UIView *view = queue[i];
            visited++;
            if ([view isKindOfClass:authorClass]) {
                if (SCITTControllerOfView(view) == owner) return view;
                mismatched++;
                continue;   // another video's row, and nothing below it is this one's
            }
            // The sticker layers fill the screen with views that never hold an account name.
            NSString *name = NSStringFromClass([view class]);
            if ([name hasPrefix:@"ACCSticker"] || [name hasPrefix:@"TTKSticker"] || [name isEqualToString:@"TTKFeedRightInteractionStackView"]) continue;
            for (UIView *child in view.subviews) [queue addObject:child];
        }
    }
    sciDateAuthorWhy = [NSString stringWithFormat:@"not found after %lu views (%lu belonged to another controller)",
                        (unsigned long)visited, (unsigned long)mismatched];
    return nil;
}

/// The frames, in the row's own coordinates, of everything visible in the row that draws something: labels that hold text and pictures that hold an
/// image. Hidden views and `skip` (our own label) do not count, and a container is never a leaf (the row's inner stack spans the whole row and says
/// nothing about what is in it). This is what the date is placed after: whatever the name is drawn with, it is in here.
static void SCITTCollectRowLeaves(UIView *view, UIView *skip, UIView *row, NSMutableArray<NSValue *> *leaves, NSUInteger *visited) {
    if (!view || view == skip || view.hidden || view.alpha < 0.01 || ++(*visited) > 200) return;

    BOOL visibleChild = NO;
    for (UIView *child in view.subviews) {
        if (child != skip && !child.hidden && child.alpha >= 0.01) { visibleChild = YES; break; }
    }

    BOOL shows = ([view isKindOfClass:[UILabel class]] && (((UILabel *)view).text.length || ((UILabel *)view).attributedText.length))
              || ([view isKindOfClass:[UIImageView class]] && ((UIImageView *)view).image);
    CGRect frame = [row convertRect:view.bounds fromView:view];
    if (shows && !visibleChild && CGRectGetWidth(frame) > 1 && CGRectGetHeight(frame) > 1) [leaves addObject:[NSValue valueWithCGRect:frame]];
    for (UIView *child in view.subviews) SCITTCollectRowLeaves(child, skip, row, leaves, visited);
}

/// Where the name cluster (name, badge, anything TikTok draws right after it) ends: from the outermost leaf on the side the name is on, leaves are
/// absorbed while each starts within 120 points of the cluster so far. A far-off view is not part of the name. `onLeft` is the side the cluster is on.
static CGFloat SCITTNameClusterEdge(NSArray<NSValue *> *leaves, CGFloat rowMidX, BOOL *onLeft) {
    CGFloat lo = CGFLOAT_MAX, hi = -CGFLOAT_MAX;
    for (NSValue *v in leaves) { lo = MIN(lo, CGRectGetMinX(v.CGRectValue)); hi = MAX(hi, CGRectGetMaxX(v.CGRectValue)); }
    *onLeft = (lo + hi) / 2 <= rowMidX;

    NSArray<NSValue *> *ordered = [leaves sortedArrayUsingComparator:^NSComparisonResult(NSValue *a, NSValue *b) {
        CGFloat x = CGRectGetMinX(a.CGRectValue), y = CGRectGetMinX(b.CGRectValue);
        return x < y ? NSOrderedAscending : (x > y ? NSOrderedDescending : NSOrderedSame);
    }];
    if (*onLeft) {
        CGFloat edge = CGRectGetMaxX(ordered.firstObject.CGRectValue);
        for (NSValue *v in ordered) {
            CGRect f = v.CGRectValue;
            if (CGRectGetMinX(f) <= edge + 120) edge = MAX(edge, CGRectGetMaxX(f)); else break;
        }
        return edge;
    }
    CGFloat edge = CGRectGetMinX(ordered.lastObject.CGRectValue);
    for (NSValue *v in ordered.reverseObjectEnumerator) {
        CGRect f = v.CGRectValue;
        if (CGRectGetMaxX(f) >= edge - 120) edge = MIN(edge, CGRectGetMinX(f)); else break;
    }
    return edge;
}

// MARK: - Layout

void SCITTLayoutDateLabel(UILabel *label, UIView *button) {
    UIView *host = label.superview;
    SCITTDateLabel *dateLabel = [label isKindOfClass:[SCITTDateLabel class]] ? (SCITTDateLabel *)label : nil;

    // In the author row: the label is the row's child, so its frame is in the row's coordinates, on the side of the name that has room.
    UIView *author = dateLabel.sciAuthor;
    if (author && host == author) {
        CGRect row = author.bounds;
        if (CGRectGetWidth(row) < 1 || CGRectGetHeight(row) < 1) return;   // not laid out yet: it calls back when it is

        // The date goes after the name cluster, on the side the name is on (measured, not assumed from the language: on an Arabic phone TikTok
        // mirrors its tabs and lists but leaves this info column on the left, name first). A row with nothing drawn in it yet, or none at all
        // (a landscape video shows no name), has no place for a date: hidden, and measured again shortly while the row may still be filling.
        NSMutableArray<NSValue *> *leaves = [NSMutableArray array];
        NSUInteger visited = 0;
        SCITTCollectRowLeaves(author, label, author, leaves, &visited);

        if (!leaves.count) {
            label.hidden = YES;
            if (dateLabel.sciLayoutTries < 12) {
                dateLabel.sciLayoutTries++;
                __weak SCITTDateLabel *weakLabel = dateLabel;
                dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.25 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
                    SCITTDateLabel *current = weakLabel;
                    if (current && current.sciAuthor) SCITTLayoutDateLabel(current, current.sciButton);
                });
            }
        } else {
            const CGFloat gap = 8;
            BOOL nameOnLeft = YES;
            CGFloat edge = SCITTNameClusterEdge(leaves, CGRectGetMidX(row), &nameOnLeft);
            CGFloat x = nameOnLeft ? edge + gap : CGRectGetMinX(row);
            CGFloat room = nameOnLeft ? CGRectGetMaxX(row) - x : edge - gap - CGRectGetMinX(row);
            // The whole line when it fits; the date alone (no time) when the name and its badges leave less; nothing when not even that fits.
            NSString *full = dateLabel.sciFullText ?: label.text;
            NSRange dot = [full rangeOfString:@"\u00B7"];
            NSString *compact = dot.location != NSNotFound
                ? [[full substringToIndex:dot.location] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]] : full;
            if (room < 90 && room >= 52 && compact.length) {
                if (![label.text isEqualToString:compact]) label.text = compact;
            } else if (full.length && ![label.text isEqualToString:full]) {
                label.text = full;
            }
            if (room >= 52) {
                label.textAlignment = nameOnLeft ? NSTextAlignmentLeft : NSTextAlignmentRight;
                CGRect frame = CGRectMake(x, 0, room, CGRectGetHeight(row));
                if (!CGRectEqualToRect(label.frame, frame)) label.frame = frame;
                label.hidden = NO;
                dateLabel.sciLayoutTries = 0;
                sciDateBeside++;
            } else {
                label.hidden = YES;   // a long name leaves no room; a line over the row would be outside TikTok's own view
            }
        }
        if (author.subviews.lastObject != label) [author bringSubviewToFront:label];
        return;
    }

    // Over the rail (the flag): centred on the button, or on the icon column, and kept on screen.
    if (!host || !button || button.superview != host) return;

    CGRect b = button.frame;
    if (CGRectGetWidth(b) < 1 || CGRectGetHeight(b) < 1) return;   // the stack has not sized the button yet; the layout that does calls back

    CGSize fits = [label sizeThatFits:CGSizeMake(150, 60)];
    CGFloat width = MIN(MAX(ceil(fits.width) + 8, 60), 150);
    CGFloat height = MAX(ceil(fits.height) + 2, 16);

    CGFloat centerX = CGRectGetMidX(b);
    if (dateLabel.sciIconCenterX > 0) centerX = CGRectGetMinX(b) + dateLabel.sciIconCenterX;
    CGRect frame = CGRectMake(centerX - width / 2, CGRectGetMinY(b) - height - 2, width, height);

    // Clamped to the screen, in the window's space (the rail is about 44 points wide and cannot contain a 150-point label): pushed back by however
    // much it overhangs. With no window it is left centred rather than clamped against a guess.
    UIView *root = host.window;
    if (root) {
        CGRect inWindow = [host convertRect:frame toView:root];
        const CGFloat margin = 4;
        CGFloat over = CGRectGetMaxX(inWindow) - (CGRectGetWidth(root.bounds) - margin);
        if (over > 0) inWindow.origin.x -= over;
        if (CGRectGetMinX(inWindow) < margin) inWindow.origin.x = margin;
        frame = [host convertRect:inWindow fromView:root];
    }

    // An equal frame is not written again: assigning one from a layout pass is how a pass talks itself into another.
    if (!CGRectEqualToRect(label.frame, frame)) label.frame = frame;
    host.clipsToBounds = NO;   // the rail clips by default, which cut the digits off
    if (host.subviews.lastObject != label) [host bringSubviewToFront:label];
}

void SCITTRelayoutDateInRow(UIView *row) {
    SCITTDateLabel *label = (SCITTDateLabel *)[row viewWithTag:kSCIDateTag];
    if (![label isKindOfClass:[SCITTDateLabel class]] || label.sciAuthor != row) return;
    sciNameRelayouts++;
    SCITTLayoutDateLabel(label, label.sciButton);
}

void SCITTRelayoutDateBesideName(UIView *nameButton) {
    UIView *row = nameButton.superview;
    for (NSInteger i = 0; row && i < 6; i++, row = row.superview) {
        if ([row isKindOfClass:NSClassFromString(@"AWEPlayInteractionAuthorView")]) break;
    }
    if (row) SCITTRelayoutDateInRow(row);
}

// MARK: - The country flag

/// The flag: its own small label over the top of the rail, centred on the icon column. nil text hides it.
static void SCITTPlaceFlagLabel(UIView *host, UIView *button, NSString *text) {
    SCITTDateLabel *flag = (SCITTDateLabel *)[host viewWithTag:kSCIFlagTag];
    if (!text.length || !host || !button) {
        flag.sciWanted = NO;
        flag.hidden = YES;
        return;
    }

    // Above the first visible item: the room above our own button belongs to the bookmark's count.
    UIView *anchor = button;
    if ([host isKindOfClass:[UIStackView class]]) {
        for (UIView *item in ((UIStackView *)host).arrangedSubviews) {
            if (item.tag != kSCIRailButtonTag && !item.hidden) { anchor = item; break; }
        }
    }
    if (![flag isKindOfClass:[SCITTDateLabel class]]) {
        [flag removeFromSuperview];
        flag = [[SCITTDateLabel alloc] initWithFrame:CGRectZero];
        flag.tag = kSCIFlagTag;
        flag.textAlignment = NSTextAlignmentCenter;
        flag.font = [UIFont systemFontOfSize:20];
        flag.numberOfLines = 1;
        flag.userInteractionEnabled = NO;
        [host addSubview:flag];
    }
    flag.text = text;
    flag.sciWanted = YES;
    flag.hidden = NO;
    flag.sciButton = anchor;
    flag.sciAuthor = nil;
    flag.sciIconCenterX = kSCIRailIconCenterX;
    SCITTLayoutDateLabel(flag, anchor);
    if ([host isKindOfClass:[UIStackView class]]) SCITTApplyRailVisibility((UIStackView *)host);
}

// MARK: - Placing the date

/// One formatter set, kept: building a date formatter is expensive and this runs for every video that scrolls past. The phone's language and
/// region, but the Gregorian calendar and Western digits (an Arabic phone in Saudi Arabia would otherwise answer with the Hijri calendar and
/// Arabic-Indic digits, which nobody compares with the counts TikTok draws beside it).
static NSDateFormatter *SCITTFormatter(int part) {
    static NSDateFormatter *full, *dateOnly, *timeOnly;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *base = [[NSLocale currentLocale].localeIdentifier componentsSeparatedByString:@"@"].firstObject;
        NSLocale *locale = [NSLocale localeWithLocaleIdentifier:[base stringByAppendingString:@"@calendar=gregorian;numbers=latn"]];
        NSCalendar *gregorian = [NSCalendar calendarWithIdentifier:NSCalendarIdentifierGregorian];
        NSDateFormatter *(^make)(NSDateFormatterStyle, NSDateFormatterStyle) = ^(NSDateFormatterStyle date, NSDateFormatterStyle time) {
            NSDateFormatter *f = [[NSDateFormatter alloc] init];
            f.dateStyle = date;
            f.timeStyle = time;
            f.locale = locale;
            f.calendar = gregorian;
            return f;
        };
        full = make(NSDateFormatterMediumStyle, NSDateFormatterShortStyle);
        dateOnly = make(NSDateFormatterMediumStyle, NSDateFormatterNoStyle);
        timeOnly = make(NSDateFormatterNoStyle, NSDateFormatterShortStyle);
    });
    return part == 0 ? full : (part == 1 ? dateOnly : timeOnly);
}

/// Removes date labels under `root` that are not the one in `keep`. (`viewWithTag:` searches the whole subtree, so asking it from the row's parent
/// found the label inside the row and removed that one: the date then never came back on any video that was bound twice.)
static void SCITTRemoveStrayDateLabels(UIView *root, UIView *keep) {
    for (UIView *child in [root.subviews copy]) {
        if (child == keep) continue;
        if (child.tag == kSCIDateTag && [child isKindOfClass:[SCITTDateLabel class]]) { [child removeFromSuperview]; continue; }
        SCITTRemoveStrayDateLabels(child, keep);
    }
}

void SCITTPlaceDateLabel(UIView *host, UIView *button, SCITTMediaItem *item) {
    sciDateCalls++;   // counted before any guard, so the number is calls and not successes

    // The label lives with the button, and the button's frame is in its own superview's coordinates, whatever host the caller passed.
    if (button.superview) host = button.superview;
    if (!host || !button) { sciDateNoHost++; return; }

    // In the author row when it can be found; no date when it cannot (over the button it would cover the bookmark's count).
    UIView *author = SCITTFindAuthorView(button);
    UIView *labelHost = author ?: host;
    SCITTDateLabel *label = (SCITTDateLabel *)[labelHost viewWithTag:kSCIDateTag];
    if (author && host != labelHost) {
        // A date drawn elsewhere by an earlier bind of this cell would be a second one.
        SCITTRemoveStrayDateLabels(host, author);
        SCITTRemoveStrayDateLabels(author.superview, author);
    }

    // The date and the stats line (the flag) share this label: a second one would be a second thing to place.
    BOOL dateOn = SCIPrefEnabled(SCIPrefVideoDate);
    BOOL statsOn = SCIPrefEnabled(SCIPrefVideoStats);
    BOOL wantDate = dateOn && item.posted;
    BOOL wantStats = statsOn && item.stats.length;

    if (!dateOn && !statsOn) {
        sciDateOff++;
        label.hidden = YES;
        SCITTPlaceFlagLabel(button.superview, button, nil);
        return;
    }
    if (!wantDate && !wantStats) {
        sciDateNoDate++;
        label.hidden = YES;
        SCITTPlaceFlagLabel(button.superview, button, nil);
        return;
    }

    if (![label isKindOfClass:[SCITTDateLabel class]]) {
        [label removeFromSuperview];
        label = [[SCITTDateLabel alloc] initWithFrame:CGRectZero];
        label.tag = kSCIDateTag;
        label.textAlignment = NSTextAlignmentCenter;
        label.font = [UIFont systemFontOfSize:10 weight:UIFontWeightSemibold];
        label.textColor = [UIColor whiteColor];
        label.numberOfLines = 3;
        label.userInteractionEnabled = NO;
        // The shadow TikTok gives its own rail text, so white stays readable over a bright frame.
        label.layer.shadowColor = [UIColor blackColor].CGColor;
        label.layer.shadowOffset = CGSizeMake(0, 1);
        label.layer.shadowOpacity = 0.6;
        label.layer.shadowRadius = 2;
        [labelHost addSubview:label];
    }

    // "date" and "time" are cut out of the full string so the separator is whatever the locale puts between them, not an English word.
    NSString *text = wantDate ? [SCITTFormatter(0) stringFromDate:item.posted] : @"";
    NSString *head = wantDate ? [SCITTFormatter(1) stringFromDate:item.posted] : nil;
    NSString *tail = wantDate ? [SCITTFormatter(2) stringFromDate:item.posted] : nil;
    BOOL splits = head.length && tail.length && [text hasPrefix:head];

    if (author) {
        // One quiet line, "22 Oct 2026 · 3:50 PM". Each piece sits in a bidi isolate so a Latin date beside an Arabic name cannot merge into one
        // run and read backwards.
        NSMutableArray<NSString *> *pieces = [NSMutableArray array];
        if (wantDate) {
            if (splits) { [pieces addObject:head]; [pieces addObject:tail]; }
            else if (text.length) [pieces addObject:text];
        }
        NSMutableArray<NSString *> *isolated = [NSMutableArray array];
        for (NSString *piece in pieces) [isolated addObject:[NSString stringWithFormat:@"⁨%@⁩", piece]];
        text = [isolated componentsJoinedByString:@"  ·  "];
        SCITTPlaceFlagLabel(button.superview, button, wantStats ? item.stats : nil);

        BOOL rtl = labelHost.effectiveUserInterfaceLayoutDirection == UIUserInterfaceLayoutDirectionRightToLeft;
        label.font = [UIFont systemFontOfSize:12 weight:UIFontWeightMedium];
        label.textColor = [UIColor colorWithWhite:1 alpha:0.82];
        label.textAlignment = rtl ? NSTextAlignmentRight : NSTextAlignmentLeft;
        label.numberOfLines = 1;
        label.lineBreakMode = NSLineBreakByTruncatingTail;
        label.adjustsFontSizeToFitWidth = YES;   // shrunk a little before it is cut: the time at the end is the part that must not go
        label.minimumScaleFactor = 0.7;
        sciDateAboveName++;
    } else {
        text = @"";
        label.numberOfLines = 1;
        sciDateOnRail++;
        SCITTPlaceFlagLabel(button.superview, button, wantStats ? item.stats : nil);
    }
    label.text = text;
    if (author) label.sciFullText = text;
    label.hidden = text.length == 0;
    sciDatePlaced++;
    sciDateLast = label.text;

    // The label carries the button and item it belongs to (a recycled cell hands it a different button than it was made for) and measures itself.
    label.sciButton = button;
    label.sciAuthor = author;
    label.sciItem = item;
    label.sciLayoutTries = 0;   // a new bind gets its full number of waits for the row to fill
    SCITTLayoutDateLabel(label, button);

    // TikTok fills the author row after it hands the controller its model, so a first search can find it empty: asked again after 0.15, 0.5 and 1.2 s.
    // A bind that came in meanwhile cancels the old attempt (the label no longer carries the item it was for).
    if (!sciDateRetrying) label.sciRetries = 0;
    if (!author && label.sciRetries < 3) {
        static const double delays[3] = {0.15, 0.5, 1.2};
        double wait = delays[label.sciRetries];
        label.sciRetries++;
        __weak SCITTDateLabel *weakLabel = label;
        __weak UIView *weakButton = button;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(wait * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            SCITTDateLabel *current = weakLabel;
            UIView *liveButton = weakButton;
            if (!current || !liveButton || current.sciItem != item || current.sciAuthor || !liveButton.superview) return;
            sciDateRetrying = YES;
            SCITTPlaceDateLabel(liveButton.superview, liveButton, item);
            sciDateRetrying = NO;
        });
    }
}
