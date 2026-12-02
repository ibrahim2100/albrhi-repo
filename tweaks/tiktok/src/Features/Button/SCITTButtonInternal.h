//
//  SCITTButtonInternal.h
//  Albrhi for TikTok
//
//  What the modules of Features/Button share. Nothing outside this folder imports it.
//
//    SCITTButton.m       install and reports
//    SCITTRail.x         the rail: finds the video a rail shows, places and follows the button
//    SCITTRailButton.m   the button itself: its look, its tap, its hold
//    SCITTDateLabel.m    the date (and country flag) drawn beside the account name
//    SCITTAuthorRow.x    the two hooks the date needs on TikTok's author row
//    SCITTButtonStyle.m  the eight designs the button can wear
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import "../Download/SCITTMedia.h"

// MARK: - Tags and keys

/// Tags of our own views inside TikTok's, so a recycled cell finds its view instead of adding another.
extern const NSInteger kSCIRailButtonTag;
extern const NSInteger kSCIRailGlyphTag;
extern const NSInteger kSCIRailCaptionTag;
extern const NSInteger kSCIDateTag;
extern const NSInteger kSCIFlagTag;

/// Associated-object keys on the button: the item it saves, and the id of the video whose date the label currently shows.
extern const void *kSCIItemKey;
extern const void *kSCIDatedItemKey;

/// Where TikTok centres the icons and counts inside a rail item that is 80 points wide (measured on the live hierarchy, 47.1.0).
extern const CGFloat kSCIRailIconCenterX;

// MARK: - Rail (SCITTRail.x)

/// The view controller showing the video a view belongs to: the first controller up the responder chain whose `-model` is an `AWEAwemeModel`.
UIViewController *SCITTOwningController(UIView *view);

/// The item of the video a rail (or the button in it) belongs to, resolved when first asked and rarely after; nil when it has none yet.
SCITTMediaItem *SCITTItemForRail(UIView *rail);

/// Shows or hides our button and flag with TikTok's own icons: visible when at least one other item of the rail is.
void SCITTApplyRailVisibility(UIStackView *stack);

/// Hooks the rail classes this build has. NO when it has none (then there is no in-feed button).
BOOL SCITTRailInstall(void);

/// The rail line of the Status report.
NSString *SCITTRailReport(void);

// MARK: - Button (SCITTRailButton.m)

/// A new download button bound to `item`: glyph and caption in TikTok's own item shape, tap and hold wired. Not yet in any hierarchy.
UIButton *SCITTMakeRailButton(SCITTMediaItem *item);

/// Dresses the button in the design and text chosen now. One string comparison when nothing changed.
void SCITTApplyButtonStyle(UIButton *button);

/// The design line of the Status report.
NSString *SCITTButtonDesignReport(void);

// MARK: - Date label (SCITTDateLabel.m)

/// The label that draws the date, and the flag. It re-measures itself whenever it is laid out, because the numbers it needs are not true yet when
/// it is bound.
@interface SCITTDateLabel : UILabel
@property (nonatomic, weak) UIView *sciButton;        // the button it belongs to
@property (nonatomic, weak) UIView *sciAuthor;        // TikTok's author row when it sits there; nil when it was not found
@property (nonatomic, strong) SCITTMediaItem *sciItem; // what it was last bound to
@property (nonatomic, copy) NSString *sciFullText;     // the whole date and time line; the label may show only the date when the row is crowded
@property (nonatomic, assign) NSInteger sciRetries;
@property (nonatomic, assign) CGFloat sciIconCenterX; // non-zero: centre on this x inside the item below (the flag)
@property (nonatomic, assign) BOOL sciWanted;         // has something to show; whether it shows also depends on TikTok's icons
@property (nonatomic, assign) NSInteger sciLayoutTries;
@end

/// Draws (or hides) the date for `item` beside the account name of the video `button` belongs to, and the flag over the rail.
void SCITTPlaceDateLabel(UIView *host, UIView *button, SCITTMediaItem *item);

/// Measures the label again: when it is laid out, enters a window, or the account name changes size.
void SCITTLayoutDateLabel(UILabel *label, UIView *button);

/// TikTok's author row was laid out: the date is measured again.
void SCITTRelayoutDateInRow(UIView *row);

/// The account name button changed size: its date is measured again.
void SCITTRelayoutDateBesideName(UIView *nameButton);

/// What TikTok's own timestamp label did: 0 was asked about, 1 was wanted, 2 was held back for ours.
void SCITTDateCountStamp(int what);

// MARK: - Author row (SCITTAuthorRow.x)

/// Hooks the account-name button (to measure the date again when it resizes) and TikTok's own timestamp decision (so one date is drawn, not two).
void SCITTAuthorRowInstall(void);
