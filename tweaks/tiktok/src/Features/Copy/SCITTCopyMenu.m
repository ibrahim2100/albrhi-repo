//
//  SCITTCopyMenu.m
//  Albrhi for TikTok
//
//  The menu the download button opens on a hold: one row per thing to copy.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "../../UI/SCITTMark.h"
#import "SCITTCopyMenu.h"
#import "../../SCILog.h"
#import <objc/runtime.h>
#import <objc/message.h>
#import "../../UI/SCITTToast.h"
#import "../../Localization/SCILocalize.h"
#import "../../Prefs.h"
#import "../Media/SCITTMedia.h"
#import "../Audio/SCITTAudioSave.h"

static NSUInteger sciCopyAsked = 0, sciCopyOffered = 0, sciCopyEmpty = 0, sciCopyCopied = 0;
static NSString *sciCopyLastRows = nil;   // the titles on the last menu that was drawn: "offered 4" says a menu opened, not what was on it
static NSString *sciCopyVideoSource = nil, *sciCopyLastRow = nil;

/// An object-returning accessor, asked only when the object has it and declares it as returning an object.
static id SCITTObjectFor(id object, NSString *name) {
    if (!object) return nil;
    SEL selector = NSSelectorFromString(name);
    Method method = class_getInstanceMethod(object_getClass(object), selector);
    const char *types = method ? method_getTypeEncoding(method) : NULL;
    if (!types || types[0] != '@') return nil;
    return ((id (*)(id, SEL))objc_msgSend)(object, selector);
}

static NSString *SCITTTextOf(id value) {
    NSString *text = nil;
    if ([value isKindOfClass:[NSString class]]) text = value;
    else if ([value isKindOfClass:[NSURL class]]) text = [(NSURL *)value absoluteString];
    text = [text stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceAndNewlineCharacterSet]];
    return text.length ? text : nil;
}

static NSUInteger sciCopyLinksCleaned = 0;

/// TikTok's share address with what the share added taken off: on a TikTok host the path alone names the post or the sound.
static NSString *SCITTCleanedLink(NSString *link) {
    NSURLComponents *parts = [NSURLComponents componentsWithString:link];
    NSString *host = parts.host.lowercaseString;
    if (!host.length || !([host isEqualToString:@"tiktok.com"] || [host hasSuffix:@".tiktok.com"])) return link;
    if (!parts.query.length && !parts.fragment.length) return link;
    parts.query = nil;
    parts.fragment = nil;
    NSString *clean = parts.string;
    if (!clean.length) return link;
    sciCopyLinksCleaned++;
    return clean;
}

/// A web address, or nil. A link row must copy a link and nothing that merely sits in a "URL" field.
static NSString *SCITTLinkOf(id value) {
    NSString *text = SCITTTextOf(value);
    NSString *lower = text.lowercaseString;
    return ([lower hasPrefix:@"https://"] || [lower hasPrefix:@"http://"]) ? SCITTCleanedLink(text) : nil;
}

#pragma mark - The rows

@interface SCITTCopyRow : NSObject
@property (nonatomic, copy) NSString *title;
@property (nonatomic, copy) NSString *symbol;
@property (nonatomic, copy) NSString *text;     // exactly what is copied, and exactly what is shown beneath the title
@property (nonatomic, assign) BOOL link;        // shown truncated in the middle
@property (nonatomic, assign) BOOL groupStart;  // a separator above
/// A row that does something instead of copying `text`. `text` is then only the line shown under the title.
@property (nonatomic, copy) void (^action)(void);
@end
@implementation SCITTCopyRow
@end

static SCITTCopyRow *SCITTMakeRow(NSString *titleKey, NSString *symbol, NSString *text, BOOL link) {
    if (!text.length) return nil;
    SCITTCopyRow *row = [[SCITTCopyRow alloc] init];
    row.title = SCILocalized(titleKey);
    row.symbol = symbol;
    row.text = text;
    row.link = link;
    return row;
}

static NSArray<SCITTCopyRow *> *SCITTRowsForModel(id model) {
    id user = SCITTObjectFor(model, @"author") ?: SCITTObjectFor(model, @"getAuthorModel");
    NSString *name = SCITTTextOf(SCITTObjectFor(user, @"uniqueIDForShow"));
    NSString *handle = name ? [name hasPrefix:@"@"] ? name : [@"@" stringByAppendingString:name] : nil;
    NSString *bare = [handle substringFromIndex:MIN((NSUInteger)1, handle.length)];

    // The video's link: TikTok's own share address first, the built one only when TikTok gave none.
    NSString *video = SCITTLinkOf(SCITTObjectFor(model, @"shareURL"));
    sciCopyVideoSource = video ? @"shareURL" : nil;
    if (!video) {
        video = SCITTLinkOf(SCITTObjectFor(SCITTObjectFor(model, @"shareInfo"), @"shareUrl"));
        if (video) sciCopyVideoSource = @"shareInfo.shareUrl";
    }
    if (!video) {
        NSString *itemID = SCITTTextOf(SCITTObjectFor(model, @"itemID"));
        if (bare.length && itemID.length) {
            video = [NSString stringWithFormat:@"https://www.tiktok.com/@%@/video/%@", bare, itemID];
            sciCopyVideoSource = @"built from the account and the post id";
        }
    }
    if (!video) sciCopyVideoSource = @"none";

    id music = SCITTObjectFor(model, @"music") ?: SCITTObjectFor(model, @"getMusicModel");
    NSString *sound = SCITTLinkOf(SCITTObjectFor(SCITTObjectFor(music, @"shareInfo"), @"shareUrl"));

    NSString *caption = SCITTTextOf(SCITTObjectFor(model, @"descriptionString"));
    NSString *bio = SCITTTextOf(SCITTObjectFor(user, @"signature"));
    NSString *profile = bare.length ? [@"https://www.tiktok.com/@" stringByAppendingString:bare] : nil;

    NSMutableArray<SCITTCopyRow *> *rows = [NSMutableArray array];
    void (^add)(SCITTCopyRow *, BOOL) = ^(SCITTCopyRow *row, BOOL groupStart) {
        if (!row) return;
        row.groupStart = groupStart && rows.count > 0;
        [rows addObject:row];
    };

    if (SCIPrefEnabled(SCIPrefCopyMenu)) {
        add(SCITTMakeRow(@"copy_video_link", @"link", video, YES), NO);
        add(SCITTMakeRow(@"copy_caption", @"text.quote", caption, NO), NO);
        add(SCITTMakeRow(@"copy_sound_link", @"music.note", sound, YES), YES);
        add(SCITTMakeRow(@"copy_username", @"at", handle, NO), YES);
        add(SCITTMakeRow(@"copy_bio", @"text.alignleft", bio, NO), NO);
        add(SCITTMakeRow(@"copy_profile_link", @"person.crop.circle", profile, YES), NO);
    }

    if (SCIPrefEnabled(SCIPrefAudioSave)) {
        SCITTCopyRow *audio = SCITTMakeRow(@"audio_row", @"waveform", SCILocalized(@"audio_row_note"), NO);
        audio.action = ^{
            SCITTMediaItem *item = [SCITTMedia itemForModel:model];
            // Only for the file name: who posted it, and the start of what they wrote.
            id poster = SCITTObjectFor(model, @"author") ?: SCITTObjectFor(model, @"getAuthorModel");
            NSString *account = SCITTTextOf(SCITTObjectFor(poster, @"uniqueIDForShow"));
            NSString *words = SCITTTextOf(SCITTObjectFor(model, @"descriptionString"));
            if (item.candidates.count) SCITTAudioSaveVideoSound(item, account, words);
            else SCITTAudioSavePostSound([SCITTMedia soundURLForModel:model], item.itemID ?: SCITTTextOf(SCITTObjectFor(model, @"itemID")), account, words);
        };
        add(audio, YES);
    }
    return rows;
}

#pragma mark - The dropdown

@class SCITTCopyDropdown;
static __weak SCITTCopyDropdown *sciCopyShowing = nil;

@interface SCITTCopyRowControl : UIControl
@property (nonatomic, strong) SCITTCopyRow *row;
@property (nonatomic, weak) UIView *well;
@property (nonatomic, weak) UIImageView *icon;
@property (nonatomic, weak) UILabel *preview;
@end
@implementation SCITTCopyRowControl
- (void)setHighlighted:(BOOL)highlighted {
    [super setHighlighted:highlighted];
    [UIView animateWithDuration:highlighted ? 0.05 : 0.2 animations:^{
        self.backgroundColor = highlighted ? [UIColor colorWithWhite:1 alpha:0.12] : [UIColor clearColor];
    }];
}
@end

@interface SCITTCopyDropdown : UIControl
- (instancetype)initWithRows:(NSArray<SCITTCopyRow *> *)rows anchor:(CGRect)anchor inWindow:(UIWindow *)window;
- (void)dismiss;
@end

@implementation SCITTCopyDropdown {
    UIView *_panel;
    BOOL _chosen;
}

/// The look: one dark glass card with the tool's mark and name at the top, then one row per thing that can be copied -- an icon in a small rounded well.
- (instancetype)initWithRows:(NSArray<SCITTCopyRow *> *)rows anchor:(CGRect)anchor inWindow:(UIWindow *)window {
    if (!(self = [super initWithFrame:window.bounds])) return nil;
    self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
    self.backgroundColor = [UIColor colorWithWhite:0 alpha:0.28];
    [self addTarget:self action:@selector(dismiss) forControlEvents:UIControlEventTouchDown];

    UIEdgeInsets safe = window.safeAreaInsets;
    CGFloat width = MIN(300, window.bounds.size.width - 32);
    const CGFloat rowHeight = 60, headerHeight = 46, groupGap = 8;

    UIView *card = [[UIView alloc] init];
    card.layer.shadowColor = [UIColor blackColor].CGColor;
    card.layer.shadowOpacity = 0.45;
    card.layer.shadowRadius = 24;
    card.layer.shadowOffset = CGSizeMake(0, 10);
    _panel = card;

    UIVisualEffectView *glass = [[UIVisualEffectView alloc] initWithEffect:[UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThickMaterialDark]];
    glass.layer.cornerRadius = 24;
    glass.layer.cornerCurve = kCACornerCurveContinuous;
    glass.clipsToBounds = YES;
    glass.layer.borderWidth = 0.5;
    glass.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.18].CGColor;
    [card addSubview:glass];

    // The header: the mark, the name, and what the card is for.
    UIImageView *mark = [[UIImageView alloc] initWithImage:SCITTMarkImageWeighted(22, [UIColor colorWithWhite:1 alpha:0.92], 0.1)];
    mark.frame = CGRectMake(16, (headerHeight - 22) / 2, 22, 22);
    [glass.contentView addSubview:mark];
    UILabel *name = [[UILabel alloc] initWithFrame:CGRectMake(44, 0, width - 60, headerHeight)];
    name.text = [NSString stringWithFormat:@"Albrhi  ·  %@", SCILocalized(@"copy_menu_title")];
    name.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    name.textColor = [UIColor colorWithWhite:1 alpha:0.6];
    [glass.contentView addSubview:name];

    CGFloat y = headerHeight;
    NSUInteger index = 0;
    for (SCITTCopyRow *row in rows) {
        if (row.groupStart) {
            UIView *gap = [[UIView alloc] initWithFrame:CGRectMake(0, y, width, groupGap)];
            gap.backgroundColor = [UIColor colorWithWhite:0 alpha:0.25];
            [glass.contentView addSubview:gap];
            y += groupGap;
        } else {
            UIView *line = [[UIView alloc] initWithFrame:CGRectMake(index == 0 ? 0 : 64, y, index == 0 ? width : width - 64, 0.5)];
            line.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
            [glass.contentView addSubview:line];
        }
        index++;

        SCITTCopyRowControl *control = [[SCITTCopyRowControl alloc] initWithFrame:CGRectMake(0, y, width, rowHeight)];
        control.row = row;
        [control addTarget:self action:@selector(chosen:) forControlEvents:UIControlEventTouchUpInside];

        UIView *well = [[UIView alloc] initWithFrame:CGRectMake(16, (rowHeight - 34) / 2, 34, 34)];
        well.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
        well.layer.cornerRadius = 10;
        well.layer.cornerCurve = kCACornerCurveContinuous;
        well.userInteractionEnabled = NO;
        UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightSemibold];
        UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:row.symbol withConfiguration:config]];
        icon.tintColor = [UIColor whiteColor];
        icon.contentMode = UIViewContentModeCenter;
        icon.frame = well.bounds;
        [well addSubview:icon];
        [control addSubview:well];

        UILabel *title = [[UILabel alloc] init];
        title.text = row.title;
        title.font = [UIFont systemFontOfSize:15.5 weight:UIFontWeightSemibold];
        title.textColor = [UIColor whiteColor];

        UILabel *preview = [[UILabel alloc] init];
        preview.text = [row.text stringByReplacingOccurrencesOfString:@"\n" withString:@" "];
        preview.font = [UIFont systemFontOfSize:12.5];
        preview.textColor = [UIColor colorWithWhite:1 alpha:0.55];
        preview.lineBreakMode = row.link ? NSLineBreakByTruncatingMiddle : NSLineBreakByTruncatingTail;

        UIStackView *text = [[UIStackView alloc] initWithArrangedSubviews:@[title, preview]];
        text.axis = UILayoutConstraintAxisVertical;
        text.spacing = 2;
        text.userInteractionEnabled = NO;
        text.translatesAutoresizingMaskIntoConstraints = NO;
        [control addSubview:text];
        [NSLayoutConstraint activateConstraints:@[
            [text.leadingAnchor constraintEqualToAnchor:control.leadingAnchor constant:64],
            [text.trailingAnchor constraintEqualToAnchor:control.trailingAnchor constant:-16],
            [text.centerYAnchor constraintEqualToAnchor:control.centerYAnchor],
        ]];
        control.well = well;
        control.icon = icon;
        control.preview = preview;
        [glass.contentView addSubview:control];
        y += rowHeight;
    }

    CGFloat height = y;
    BOOL buttonOnRight = CGRectGetMidX(anchor) > window.bounds.size.width / 2;
    CGFloat x = buttonOnRight ? CGRectGetMinX(anchor) - 10 - width : CGRectGetMaxX(anchor) + 10;
    x = MAX(12, MIN(x, window.bounds.size.width - width - 12));
    CGFloat top = safe.top + 8, bottom = window.bounds.size.height - safe.bottom - 8;
    CGFloat originY = MAX(top, MIN(CGRectGetMidY(anchor) - height / 2, bottom - height));
    card.frame = CGRectMake(x, originY, width, height);
    glass.frame = card.bounds;
    [self addSubview:card];

    // Grows out of the button: the anchor point is the edge of the menu nearest to it.
    CGPoint towards = CGPointMake(buttonOnRight ? 1 : 0, MAX(0, MIN(1, (CGRectGetMidY(anchor) - originY) / height)));
    CGRect frame = card.frame;
    card.layer.anchorPoint = towards;
    card.frame = frame;
    return self;
}

- (void)present {
    _panel.transform = CGAffineTransformMakeScale(0.8, 0.8);
    _panel.alpha = 0;
    self.alpha = 0;
    [UIView animateWithDuration:0.3 delay:0 usingSpringWithDamping:0.76 initialSpringVelocity:0.5 options:UIViewAnimationOptionAllowUserInteraction
                     animations:^{
        self->_panel.transform = CGAffineTransformIdentity;
        self->_panel.alpha = 1;
        self.alpha = 1;
    } completion:nil];
}

- (void)dismiss {
    if (sciCopyShowing == self) sciCopyShowing = nil;
    [UIView animateWithDuration:0.16 animations:^{
        self->_panel.transform = CGAffineTransformMakeScale(0.9, 0.9);
        self->_panel.alpha = 0;
        self.alpha = 0;
    } completion:^(BOOL finished) {
        [self removeFromSuperview];
    }];
}

- (void)chosen:(SCITTCopyRowControl *)control {
    if (_chosen) return;   // a second tap while the confirmation shows copies nothing more
    _chosen = YES;

    if (control.row.action) {
        // An action row closes the menu at once and does its own work; its own banner reports progress and result.
        void (^action)(void) = control.row.action;
        sciCopyLastRow = control.row.title;
        SCILogV(@"[Copy] action row chosen: %@", control.row.title);
        [self dismiss];
        action();
        return;
    }

    [UIPasteboard generalPasteboard].string = control.row.text;
    sciCopyCopied++;
    sciCopyLastRow = control.row.title;

    UINotificationFeedbackGenerator *haptic = [[UINotificationFeedbackGenerator alloc] init];
    [haptic notificationOccurred:UINotificationFeedbackTypeSuccess];

    // The confirmation is on the row: its well turns green with a check, and the preview becomes "Copied".
    UIImageSymbolConfiguration *config = [UIImageSymbolConfiguration configurationWithPointSize:15 weight:UIImageSymbolWeightBold];
    [UIView transitionWithView:control.well duration:0.18 options:UIViewAnimationOptionTransitionCrossDissolve animations:^{
        control.icon.image = [UIImage systemImageNamed:@"checkmark" withConfiguration:config];
        control.well.backgroundColor = [UIColor colorWithRed:0.20 green:0.78 blue:0.35 alpha:1];
        control.preview.text = SCILocalized(@"copy_done");
        control.preview.textColor = [UIColor colorWithRed:0.45 green:0.9 blue:0.55 alpha:1];
    } completion:nil];

    __weak typeof(self) weakSelf = self;
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.55 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        [weakSelf dismiss];
    });
}

@end

void SCITTShowCopyMenu(id awemeModel, UIView *anchor) {
    sciCopyAsked++;
    UIWindow *window = anchor.window;
    if (!awemeModel || !window) {
        sciCopyEmpty++;
        return;
    }
    if (sciCopyShowing) return;   // already open: the same hold, seen twice

    NSArray<SCITTCopyRow *> *rows = SCITTRowsForModel(awemeModel);
    if (!rows.count) {
        sciCopyEmpty++;
        [SCITTToast noticeWithText:SCILocalized(@"copy_nothing") symbol:@"questionmark.circle"];
        return;
    }

    CGRect anchorFrame = [anchor.superview convertRect:anchor.frame toView:window];
    SCITTCopyDropdown *menu = [[SCITTCopyDropdown alloc] initWithRows:rows anchor:anchorFrame inWindow:window];
    if (!menu) return;
    sciCopyOffered++;
    NSMutableArray<NSString *> *titles = [NSMutableArray array];
    for (SCITTCopyRow *row in rows) [titles addObject:row.title ?: @"?"];
    sciCopyLastRows = [titles componentsJoinedByString:@" | "];
    sciCopyShowing = menu;
    [window addSubview:menu];
    [menu present];
}

BOOL SCITTCopyMenuIsOpen(void) {
    return sciCopyShowing != nil;
}

NSString *SCITTCopyReport(void) {
    return [NSString stringWithFormat:@"menus asked %lu, offered %lu, nothing to offer %lu, rows copied %lu (last: %@); video link source: %@; "
            @"links with the share's tracking removed: %lu; switches: copy menu %@, save audio %@; rows on the last menu: %@",
            (unsigned long)sciCopyAsked, (unsigned long)sciCopyOffered, (unsigned long)sciCopyEmpty, (unsigned long)sciCopyCopied,
            sciCopyLastRow ?: @"—", sciCopyVideoSource ?: @"—", (unsigned long)sciCopyLinksCleaned,
            SCIPrefEnabled(SCIPrefCopyMenu) ? @"on" : @"off", SCIPrefEnabled(SCIPrefAudioSave) ? @"on" : @"off", sciCopyLastRows ?: @"—"];
}
