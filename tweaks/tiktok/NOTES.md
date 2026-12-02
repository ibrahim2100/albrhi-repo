
# Albrhi for TikTok — notes

The reasoning behind the code, kept out of it. The sources carry code and one-line summaries; what was measured, what failed first, and why a
thing is done the way it is lives here, per file, in the order it appears in the file. The project-wide rules are in `CLAUDE.md` (§4 and §5.4).

Entries were moved here from the source comments on 2026-12-02; each is headed by the declaration it described.

## Diagnostics/SCITTDiagnostics.h

**file header**


 SCITTDiagnostics.h
 Albrhi for TikTok

 What actually attached, read from the running app rather than assumed from a class
 dump made on a different machine. Settings → Diagnostics exists precisely because a
 class dump says what exists and nothing about what actually runs.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**+ (void)recordPrivacyAnswer:(NSString \*)which;**

Same idea, its own set -- so a report about the jailbreak checks and a report about
what was withheld from TikTok's own servers never get mixed into one undifferentiated
list.


**+ (void)recordBypassAnswer:(NSString \*)which;**

One line per bypass hook, the first time each answers a real caller — not every
call, or a check asked hundreds of times a session would drown out everything else.

## Diagnostics/SCITTDiagnostics.m

**static NSMutableOrderedSet<NSString \*> \*sciBypassAnswered = nil;**

Which hooks have answered at least once, in the order they first did. A set rather
than a running tally: TikTok's own checks run continuously in the background, and a
number that climbs into the thousands says nothing a single "yes, this ran" does not
already say better.

## Features/Ads/SCITTAdBlock.h



**void SCITTInstallAdBlock(void);**

Hooks AWEAwemeModel so a feed item the server itself marked as an ad never becomes an
object at all. Safe to call unconditionally.

## Features/Ads/SCITTAdBlock.x

**static BOOL SCITTModelIsAd(id built) {**


One gate, at the model's own construction, rather than a view hidden after the fact.

`-isAds` is the server's own mark for a promoted item — read from `AWEAwemeModel`
itself, confirmed present in TikTok 46.4.0's own binary rather than guessed. Refusing
the object at `-init`/`-initWithDictionary:error:` means an ad is never built into a
feed cell in the first place, which is sturdier than hiding a cell afterwards: nothing
downstream that reads the feed array ever sees a gap where an ad used to be, because
there was never anything there.

`%orig` still runs first in both hooks. Refusing the object *after* construction,
not by skipping construction, is deliberate: `-isAds` cannot be read before the
model has actually decoded the dictionary that sets it.

`isAd`/`isAdItem`/`isAdsOrPseudoAds` are checked the same way, each guarded by its
own `-respondsToSelector:` — see TikTokHeaders.h for why those three are held to a
lower confirmation bar than `isAds` itself, and why any one of the four is enough
to drop the model rather than requiring all four to exist.

A kept model is left alone: its download link is resolved when it is shown (see below), not when it is built.


**return built;**

**Nothing is resolved here (0.32.0).** This used to walk the model's download links the moment it was built -- dozens of models a second in a feed
burst, on whichever thread the app parses on (and then, from 0.31.4, on the main thread) -- for videos that mostly are never shown. A video is
resolved when it is on screen (`+[SCITTMedia settledItemForModel:]`), which is when the answer is needed.

**void SCITTInstallAdBlock(void) {**


**There is no launch-ad suppression here, and the code that claimed there was is gone.** A `%group` hooked
`-isSplashDisabled` and `-shouldShowSplash` on three splash managers; read against the 46.4.0 and 47.1.0
binaries, `AWESplashManager` and `BDASplashManager` declare neither selector and `TTAdSplashManager` is not
there at all, so Logos *added* two methods nobody sends to classes that never asked for them. It was
"attached" in the log and did nothing in the app. The classes that decide a launch ad are
`BDASplashManager` (`-pickModelWithBlock:isWarmStart:`, `-displaySplashOnWindow:`) and
`AWESplashManager` (`-tryToShowSplash`); each is on the launch path, where a swallowed call is an app
waiting for a finish that never comes, so none is hooked until a device says what refusing it does.


**if (SCIPrefEnabled(SCIPrefHideAds) && SCITTModelIsAd(built)) {**

The ad switch, then the two filters that drop a model at this same moment (LIVE items, suggested-account cards): one place that
decides what a feed model is allowed to be.

**%end**

(There is no `-init` hook: a model fresh out of `-init` has nothing in it to ask, so every answer was NO -- two checks and two preference reads for every
model, to refuse nothing. `-initWithDictionary:error:` is where a model holds what the server sent.)

## Features/Audio/SCITTAudioSave.h



**void SCITTAudioSaveVideoSound(SCITTMediaItem \*item, NSString \*_Nullable account, NSString **

The video's own sound -- voice and music together -- as an `.m4a`, handed to the share sheet (Save to Files, AirDrop, any app).
`account` and `caption` only name the file (`@account - caption - id.m4a`, SCIFileName); both may be nil.

## Features/Audio/SCITTAudioSave.m

**@interface SCITTDownload (SCITTAudioPresenting)**


**Saving sound, not sending it.** 0.29.0 built "use a video's sound as a voice message" (a swap at `AVAudioRecorder -stop`), which is not what was asked
for; this is. Two rows in the menu the download button opens when held:

  * **the video as audio** -- the video's own track (voice and music as TikTok mixed them) taken out as an `.m4a`, the whole length;
  * **the post's sound on its own** -- `AWEAwemeModel.music.playURL`, the music or recording the post uses, as the file TikTok serves it.

**Neither goes to Photos, which does not take audio**: the file is handed to the share sheet, so it can go to Files, AirDrop, Voice Memos' share targets or any
app. Not run on a device -- the simulator copy is used to look at the menu and the sheet -- and the report counts each step.


**static UIViewController \*SCITTAudioPresenter(void) {**

The controller to present from. `+[SCITTDownload topViewController]` answers through the banner's host view, which is nil whenever no banner is
on screen (found by running it: the sheet had "nowhere to present"), so this asks the scenes' windows itself: the key window's root, else the
first window that has one, followed up through whatever is presented.


**static NSURL \*SCITTAudioTarget(NSString \*account, NSString \*caption, NSString \*itemID, NSS**

A file name a person can recognise in Files: `@account - the start of the caption - id.m4a` (SCIFileName, host-tested), and when the post says
nothing about itself, "TikTok audio <id>" as before.

## Features/Browse/SCITTBrowse.h

**void SCITTInstallBrowse(void);**

Seven small answers to questions TikTok's own code asks, each behind its own switch and installed only where the build declares the class
and the selector with the encoding it was written against: links in Safari, the warning label, the TikBot button, a muted video's sound,
advancing at the end of a video, starting on Following and the bio's length. Each decides on its own, so a build missing one class costs
that feature and no other.

## Features/Browse/SCITTBrowse.x

**@interface AWEPlayInteractionWarningElementView : UIView**


**Seven answers to questions TikTok's own code asks, each found by reading TikTok 47.1.0 and none copied from anywhere.**

A closed reference tweak (ASJTok, unlicensed) showed that these places exist; this file was written from what
`tools/objc-classes.py` says the app declares, from `docs/investigations/na9-scripts/callers.py` for who asks, and from a
reading of what the reference *does* with each answer (a decompiler pass, no code carried over). Where the two disagreed the
binary won, and each hook below says what it is a decision of.

**Who asks** (caller scan over `MusicallyCore` 47.1.0):

  * `-[TTKPlayInteractionTikBotElement p_shouldShowtikBotButton]` is read by `-containerDidFullyDisplayWithReason:` -- the element
    asks once per video whether it should exist, so refusing the answer removes the button instead of hiding a view that is built
    anyway. `p_shouldShowTikbotButtonStatic` is read by that method and by `…WithCompletion:`.
  * `-[AWEThirdWebModuleServiceImpl shouldOpenURLInIAB:]` is read by `-tryOpenURL:dataflowId:` of the same class and of
    `PHFDfidRouterServiceImpl`; `-tryOpenURL:dataflowId:` is read by `-tryOpenURLString:dataflowId:`, so the string door is covered by
    the URL door.

**Not run on a device.** Every class and encoding below was read from the 47.1.0 binary. What happens on a phone is what the
Status screen's counters are for: "installed" beside "0 answered" would be a hook on a path nothing takes.


**%group SCITTBrowseTikBotView**

**The button itself, as well as the question.** 47.8.0 gave the element a Tako entry plugin and a relay component beside it
(`-takoEntryPlugin`, `-relayComponent`, `-searchTikBotCapability`), and a phone on 47.8.0 showed the TikBot button at the bottom left of the
screen: the two "should this be shown" answers above no longer decide whether the button is *built and added*, and a button the rail does
not lay out lands at the origin of the view it was added to. So the view is refused as well -- hidden when it reaches a window and kept hidden
against any later `-setHidden:NO` or fade-in -- and its touches go nowhere. This is the second door, not a replacement of the first.

**NSInteger live = SCITTFollowingIndexIn(self);**

**Where it was last seen, once the feed had drawn its whole tab row, beats what the control says while it is still being built.**
A cold start asks this question with Following as the first item and puts Community in front of it afterwards, so the live answer
was 0 -- Community -- and the app opened there (simulator, 2026-10-29, after a fresh install; the launch before had it right only
because Community was already in). The stored index is written at the feed's first appearance, from the complete row.


**static _Thread_local NSUInteger sciUnmuteDepth = 0;**

How many `-muteMusicIfNeeded` calls are on this thread's stack. Thread-local: a mute asked on another thread while the main thread
happens to be inside that method is not the question being answered.

**if (sciUnmuteDepth > 0 && mute) {**

Only a mute asked *while* the component decides whether music should be muted is turned into "not muted". A mute the user asked
for -- the speaker button, a muted autoplay -- comes from another path and passes through.

**static __weak AWENewFeedTableViewController \*sciFeedOnScreen = nil;**

The feed that is on screen, or nil. Weak, set when the feed appears and cleared when it goes: a video that loops under a profile the
user has opened must not scroll the feed beneath it.

**static NSInteger SCITTFollowingIndexIn(id container) {**

Where the Following tab is among a tab control's items, found by the item's class and not by its title (titles are translated, and
this repository ships to an Arabic phone). -1 when there is no tab control yet or no such item.

**static BOOL sciFollowFeedAppeared = NO;**

The feed has appeared in this launch. Until it has, the initial index is ours to answer; after it, the app's own answer stands,
so a later regeneration of the tab bar (a login, a language change) never throws the user back to a tab they left.

**static NSString \*const kSCITTFollowTrippedKey = @"albrhi_tt_following_tripped";**

Stood down after an unfinished launch, and stays down until the switch has been seen off once -- a switch that resets itself is a
switch that lies, and a launch that fails every other time is worse than a feature that waits to be turned on again.

**if (SCITTBrowseHas(NSClassFromString(@"AWEPlayInteractionWarningElementView"), "updateCont**

Each decides for itself: a build missing one class must not cost the others, and a hook on a selector the class does not declare
would *add* it. Every one waits for its own type encoding.

## Features/Browse/SCITTLinks.h

**void SCITTInstallLinks(void);**

Opens an address TikTok does not own in Safari instead of TikTok's own browser, at every door the app is known to use for one:
its router (`GBLRouterImpl`), its web container service (`AWE3rdWebContainerService`), the two services that decide between the
in-app browser and the system (`AWEThirdWebModuleServiceImpl`, `PHFDfidRouterServiceImpl`), its Safari-view wrapper
(`AWESafariViewController`) and, as the last net, a web view inside an in-app browser being asked to load a foreign host.
Each door is installed only where the build declares the selector with the encoding it was written against.


**NSString \*SCITTLinksReport(void);**

Which door answered how often, the host of the last address handed over, and -- for a foreign address a web view loaded that no door
caught -- the class chain it was loaded in, so a door nobody knew about names itself.

## Features/Browse/SCITTLinks.x

**static NSString \*sciLinksState = nil;**


**Links in Safari, rebuilt from where the reference actually intercepts.**

The first version (0.26.0) hooked two selectors of one class, `AWEThirdWebModuleServiceImpl`, and did nothing on a phone. Reading what
ASJTok does with REA showed why, and showed three things the first version did not have:

  1. **The doors.** It does not wait for TikTok to ask "browser or system?". It intercepts where the address enters: the four
     `-[GBLRouterImpl openURLString:…]`, the three `-[AWE3rdWebContainerService openURL:…]`, and -- as a net under both -- every
     `-[WKWebView loadRequest:]` of an external host. When the address is an http(s) one it opens it with `UIApplication` and
     **swallows the call** (the original never runs).
  2. **The wrapper.** A link TikTok shows people is often not the address itself but TikTok's link-safety redirect: a host containing
     `tiktoklinksafety`, or a path beginning `/link/`, with the real address in a query item (percent-encoded, starting `http`).
     That is a tiktok.com address, so a test of "is this foreign" on the wrapper says no and the page stays in TikTok -- which is
     exactly what 0.26.0's `-isThirdHttpURL:` gate would have done. The wrapper is opened and the target taken.
  3. **Who is foreign.** Nine hosts the reference treats as TikTok's own (`tiktokv.com`, `tiktokcdn.com`, `byteoversea.com`,
     `bytedance.com`, `musical.ly`, `ttwstatic.com`, `ibytedtos.com`, `tiktokglobalshop.com`, `capcut.com`); this file adds
     `tiktok.com`, because an address inside TikTok must stay inside TikTok -- the reference sends even those to Safari.

Read in the 47.1.0 binary: `PHFDfidRouterServiceImpl` declares its **own** `-shouldOpenURLInIAB:`, `-tryOpenURL:dataflowId:` and
`-tryOpenURLString:dataflowId:` (the same decision as `AWEThirdWebModuleServiceImpl`'s, and `-shouldOpenURLInIAB:` is called from its
`-tryOpenURL:dataflowId:`), which 0.26.0 never touched. Both are hooked now.

**What this machine cannot say** is which door a link in a bio or a comment really takes (the caller scan of the router names live-room
components and `TPPieceParser handleClickableStringPiece:…`, which is where clickable text is built). So every door counts, and a foreign
address that a web view loads without any door having caught it is recorded with its class chain. **Not run on a device.**


**CFAbsoluteTime now = CFAbsoluteTimeGetCurrent();**

Two doors can be walked by one tap (a router that calls a container); the first swallows, but a service that decides and then asks
again would open the page twice. The same address within a second is one request.

**static BOOL SCITTIsBrowserController(UIViewController \*controller) {**

Whether a controller is TikTok's browser for foreign pages, by its class name. Payment, wallet, sign-in and similar pages load foreign
hosts on purpose and are never redirected.

## Features/Budget/SCITTBudget.x

**static NSUInteger sciBudgetAppeared = 0, sciBudgetCounted = 0, sciBudgetNoKey = 0;**


**What counts as "a video watched".** `AWEFeedCellViewController` is the controller TikTok keeps for each page of the feed; its `-viewDidAppear:`
fires when that page becomes the one on screen (the hierarchy shows the others as "disappeared"). The video's own id is the key, so a page that
appears twice in a row (a pull, a rotation, coming back from a comment sheet) is one video, and the same video seen again after another is a new look.
A page TikTok only *prepares* ahead of the swipe does not appear, so the neighbours are not counted.

The limits live in two ordinary choices in Settings (videos, minutes), 0 = off. With both off this installs nothing and counts nothing.

## Features/Button/SCITTAuthorRow.x

**file header**


 SCITTAuthorRow.x
 Albrhi for TikTok

 The two things the date needs from TikTok's author row (the account name line at the bottom left):
   * when the row is laid out, or its name button changes size (the name arrives after the row is first laid out), the date is measured again,
     or it would be drawn on top of the wider name;
   * TikTok draws a date of its own in this row in some feeds; while this tweak draws one for a video, TikTok's is answered "not shown" for that
     video. The decision is answered, not a view hidden, and only when the video carries a date to draw.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.

## Features/Button/SCITTButton.h



**BOOL SCITTCopyHoldOnDownloadButton(UIView \*hit);**

Whether a hold began on one of our download buttons, and if so opens the copy menu for the video it belongs to. Asked by the window's touch
follower (`SCITTHold.x`). NO when the copy menu is off or the view is not ours.

**BOOL SCITTTouchIsOnCopyButton(UIView \*hit);**

Whether a touch beginning on this view begins on one of our download buttons while the copy menu is on. Asked at touch-down so TikTok's own
long-press panel (the same hold) can be kept from opening under the menu.

## Features/Button/SCITTButtonInternal.h

**file header**


 SCITTButtonInternal.h
 Albrhi for TikTok

 What the modules of Features/Button share. Nothing outside this folder imports it.

   SCITTButton.m       install and reports
   SCITTRail.x         the rail: finds the video a rail shows, places and follows the button
   SCITTRailButton.m   the button itself: its look, its tap, its hold
   SCITTDateLabel.m    the date (and country flag) drawn beside the account name
   SCITTAuthorRow.x    the two hooks the date needs on TikTok's author row
   SCITTButtonStyle.m  the eight designs the button can wear

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**@interface SCITTDateLabel : UILabel**

The label that draws the date, and the flag. It re-measures itself whenever it is laid out, because the numbers it needs are not true yet when
it is bound.

## Features/Button/SCITTButtonStyle.h

**file header**


 SCITTButtonStyle.h
 Albrhi for TikTok

 The designs the download button can wear, chosen in Settings › Download.

 **Drawn here, never borrowed.** TikTok's rail is solid white glyphs with no disc behind them, so every design is a solid white shape drawn from
 paths (a stroke or a fill with the arrow cut out of it) -- the same material as the icons around it, which is what "as if it came native" asks.
 They are drawn with Core Graphics only, so the shape of each can be measured on the build machine (`tests/host/run.sh`) and so no design depends
 on which SF Symbols an iOS version carries (the owner's phone is 16.1).

 The first design (`mark`) is the one the button always had and is the default: choosing it removes the key.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**NSUInteger SCITTButtonStyleIndexForID(NSString \*_Nullable identifier);**

The design a stored value names; 0 (the default) for nothing stored or a value this build does not know, so an old preference can never leave the
button without a glyph.

**void SCITTButtonStyleDraw(NSUInteger index, CGContextRef context, CGFloat side);**

Draws design `index` into a `side` x `side` square at the origin of `context`, in whatever colour is already set as the fill and stroke colour.
Cut-outs are made with the clear blend mode, so the context must have an alpha channel. Draws nothing for an index out of range.

## Features/Button/SCITTButtonStyle.m



**static void SCITTDrawMark(CGContextRef c, CGFloat u) {**

The tool's own mark: the letter A as one thin line whose crossbar bends down into the head of a download arrow (what the button always wore;
the same proportions as `SCITTMark.h`, at the weight the rail needs).

## Features/Button/SCITTDateLabel.m

**file header**


 SCITTDateLabel.m
 Albrhi for TikTok

 The publish date, drawn as a child of TikTok's author row beside the account name, and the country flag over the rail.

 A child of the row, not a sibling: TikTok hides and shows the row itself, so the label goes and comes with the name by construction.
 The geometry it needs (the name's frame, the row's size) is not true when a video is bound, so the label carries the button it belongs to
 and measures itself again whenever it is laid out; a bind that finds no row yet is retried a moment later (TikTok fills the row after it
 hands the controller its model).

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**static void SCITTCollectRowLeaves(UIView \*view, UIView \*skip, UIView \*row, NSMutableArray<**

The frames, in the row's own coordinates, of everything visible in the row that draws something: labels that hold text and pictures that hold an
image. Hidden views and `skip` (our own label) do not count, and a container is never a leaf (the row's inner stack spans the whole row and says
nothing about what is in it). This is what the date is placed after: whatever the name is drawn with, it is in here.

**NSMutableArray<NSValue \*> \*leaves = [NSMutableArray array];**

The date goes after the name cluster, on the side the name is on (measured, not assumed from the language: on an Arabic phone TikTok
mirrors its tabs and lists but leaves this info column on the left, name first). A row with nothing drawn in it yet, or none at all
(a landscape video shows no name), has no place for a date: hidden, and measured again shortly while the row may still be filling.

**static NSDateFormatter \*SCITTFormatter(int part) {**

One formatter set, kept: building a date formatter is expensive and this runs for every video that scrolls past. The phone's language and
region, but the Gregorian calendar and Western digits (an Arabic phone in Saudi Arabia would otherwise answer with the Hijri calendar and
Arabic-Indic digits, which nobody compares with the counts TikTok draws beside it).


**- (void)layoutSubviews {**

Safe to measure here: the result is a function of the button's frame alone and an equal frame is not written again, so a pass that settles
nothing stops after one.

**static UIView \*SCITTFindAuthorView(UIView \*button) {**

The author row (`AWEPlayInteractionAuthorView`) of the video this button belongs to, or nil. Only a row under the same controller counts: climbing
far enough reaches a container that also holds the neighbouring videos' cells, and their rows would put a date over somebody else's name.

**static CGFloat SCITTNameClusterEdge(NSArray<NSValue \*> \*leaves, CGFloat rowMidX, BOOL \*onL**

Where the name cluster (name, badge, anything TikTok draws right after it) ends: from the outermost leaf on the side the name is on, leaves are
absorbed while each starts within 120 points of the cluster so far. A far-off view is not part of the name. `onLeft` is the side the cluster is on.

**UIView \*root = host.window;**

Clamped to the screen, in the window's space (the rail is about 44 points wide and cannot contain a 150-point label): pushed back by however
much it overhangs. With no window it is left centred rather than clamped against a guess.

**static void SCITTRemoveStrayDateLabels(UIView \*root, UIView \*keep) {**

Removes date labels under `root` that are not the one in `keep`. (`viewWithTag:` searches the whole subtree, so asking it from the row's parent
found the label inside the row and removed that one: the date then never came back on any video that was bound twice.)

**NSMutableArray<NSString \*> \*pieces = [NSMutableArray array];**

One quiet line, "22 Oct 2026 · 3:50 PM". Each piece sits in a bidi isolate so a Latin date beside an Arabic name cannot merge into one
run and read backwards.

**if (!sciDateRetrying) label.sciRetries = 0;**

TikTok fills the author row after it hands the controller its model, so a first search can find it empty: asked again after 0.15, 0.5 and 1.2 s.
A bind that came in meanwhile cancels the old attempt (the label no longer carries the item it was for).

## Features/Button/SCITTRail.x

**file header**


 SCITTRail.x
 Albrhi for TikTok

 The download button's place in TikTok's interaction rail (the column of avatar, like, comment, bookmark, share, music disc).

 The button is an arranged subview of the rail, in front of the share item, so the stack lays it out and it rides with the column like one of
 TikTok's own. Which video a rail shows is asked of the rail (its responder chain reaches the controller that holds the model), never guessed
 from "the newest capture".

 Two facts about TikTok shape everything below:
   * the rail is reused for the next video without being laid out again, so `-layoutSubviews` alone never hears about a swipe; the page that
     comes on screen (`AWEFeedCellViewController -viewDidAppear:`) does, and asks the rail to place itself again;
   * the column is filled after its first layout, so a button placed on a half-built rail lands in the wrong slot: it waits for the music disc.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**void SCITTApplyRailVisibility(UIStackView \*stack) {**

Ours shows when TikTok's icons show. TikTok hides its rail items one by one (`hidden = YES` on each, in the zoomed state and in "Clear display"),
not the rail, so an item that only followed the rail stayed on screen and sank as the stack collapsed. The truth is read from the neighbours:
visible when at least one other arranged item is, at the opacity it has.

**static NSUInteger SCITTDesiredRailIndex(UIStackView \*stack, UIView \*button) {**

The slot for the button: in front of the item before the music disc (the share item), or NSNotFound while the disc is not in the rail yet.
The item holding the disc is remembered per rail and confirmed by identity, so the breadth-first search through it runs only when the rail was
rebuilt, not twice at every layout pass.

**__weak UIViewController \*controller = (UIViewController \*)self;**

Every page rebinds to a new video when its cell is reused, visible or not, and each page has its own rail and author row: so each updates its
own. Three visits (at once, and after TikTok has written the account name and caption), the later ones redrawing the date even if the first
believed it had.


**static void SCITTRaiseRailButton(UIStackView \*stack, UIView \*button) {**

Our button sits above the avatar in z-order: the avatar's follow badge and live ring draw outside its box and would paint over it. Done only
when needed; reordering subviews is not free even when nothing moves.

**objc_setAssociatedObject(existing, kSCIItemKey, item, OBJC_ASSOCIATION_RETAIN_NONATOMIC);**

Follow the video: the rail is reused without a layout, so the item, and the date drawn for it, are rebound when the video changed.
A nil item hides the button (nothing to save).

**if (SCITTDesiredRailIndex(stack, nil) == NSNotFound && stack.arrangedSubviews.count < 6) {**

Not until the column is complete: placed on a half-built rail the button dropped and came back on every swipe. It is complete when the music
disc is in it; a rail with six or more items and no disc is a build that draws none, and is let through.

**static void SCITTRefreshRailsIn(UIViewController \*controller, BOOL again) {**

Asks the rail inside a page to place itself again. The page's controller is the one that hears a swipe (`-viewDidAppear:` fires once per video
shown); the rail, being reused, does not.

## Features/Button/SCITTRailButton.m

**file header**


 SCITTRailButton.m
 Albrhi for TikTok

 The download button: what it looks like, what a tap does, what a hold does.

 It is shaped like one of TikTok's own rail items (80 x 66 with a 32-point glyph at the top and a short caption under it, white, no disc),
 because a button that reads as an addition looked like one. The glyph and caption are subviews pinned by constraints of our own, not the
 button's image or title: `UIButton` reinterprets image placement through its configuration and the glyph read tilted every time.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**SCITTMediaItem \*item = SCITTItemForRail(button) ?: objc_getAssociatedObject(button, kSCIIt**

Resolved again here rather than trusting the item stored when the button was bound: a cell is recycled and a photo album is swiped after
placement, so the stored item can be a video ago. The stored one is only the fallback for a button whose chain no longer reaches a controller.

**BOOL SCITTTouchIsOnCopyButton(UIView \*hit) {**

The hold is not followed by a recogniser on the button (it loses to TikTok's own feed long-press, which recognises at the same half second):
the window follows the touch itself (`SCITTHold.x`) and asks these two.

## Features/Bypass/SCITTBypass.h

**file header**


 SCITTBypass.h
 Albrhi for TikTok

 Answers TikTok's own anti-tamper and jailbreak-detection checks the way an
 unmodified phone would. Touches nothing about payment or subscriptions -- the same
 line Locket's own bypass keeps, and for the same reason.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**void SCITTInstallBypass(void);**

Hooks every confirmed detection point, each guarded by its own class check. Safe to
call unconditionally.

## Features/Bypass/SCITTBypass.x

**@interface TTAdSplashDeviceHelper : NSObject**


Every hook here answers one question TikTok's own code asks about the device, the
way an unmodified phone would answer it. Nothing here touches a purchase, a receipt
value, or a subscription flag -- that line is deliberate, the same one Locket's own
bypass keeps, and reviewed the same way before writing a line of this file.

Each class is declared where it is hooked, forward-declared as `NSObject` with only
the one selector this file sends it -- the same minimal-declaration discipline the
rest of this project uses for a hooked class it does not otherwise touch.


**static inline BOOL SCITTBypassOn(void) {**

**There is no switch for this any more (0.29.0, the owner's decision).** It used to be one row,
«Hide the jailbreak», on by default, and nobody ever turned it off; a row that exists to be left
alone is a screen that asks a question with one answer. The only stop that remains is the panel's
per-app switch, which every feature here reads through the same call, so turning Albrhi off for
TikTok still leaves every hook below answering `%orig`.

**%hook BDADeviceHelper**

ByteDance's shared device helper: a class method `+isJailBroken` (`B16@0:8`) on a class whose instance side
is empty, read in `MusicallyCore` 47.1.0. A closed reference tweak names it and ours did not; the class and the
encoding were checked in the binary before this was written, not taken from that list.

**%hook NSBundle**

PIPOStoreKitHelper is deliberately left alone even though a reference tweak names an
-isJailBroken selector on it -- this project's own TikTok changelog (v0.1.0) already
drew the line at that class and its sibling PIPOIAPStoreManager, the same way
Check0verPlus was refused for Locket: it sits inside the in-app-purchase/StoreKit
surface, and one confirmed method on it is not enough reason to cross a boundary this
project set on purpose. If a jailbreak question genuinely needs answering there, it
is answered upstream by the six checks already hooked above -- TikTok never asks the
same question in only one place.

**%hook NSBundle**

A signed app has no embedded provisioning profile; a resigned one usually does, and
this is one of the places that gets checked for. Only the one file extension is
touched -- every other resource lookup passes straight through.

**%group BypassWide**

**An answer that is installed only where the process already has the selector.** Logos *adds* a
method to a class that lacks it: an added `-btd_isJailBroken` on UIDevice is a selector the app never
sends. The selector is declared by no class in the 46.4.0 or 47.1.0 dumps; it is a category method if it exists at all,
so the question is put to the runtime.

**Two answers that are installed with no such question, because the owner asked for exactly that (0.29.0):**
`+[IOSSecuritySuite amIJailbroken]` and `-[NSObject jailbroken]`, both from VibeTok's table. **Measured first:**
neither the class nor the selector string exists anywhere in `MusicallyCore` 47.1.0 (a `strings` pass over the whole
877 MB image), so on that build nothing sends either message and these two answer nobody. They were deleted in 0.24.0
for that reason and are back because a TikTok that links the detector later, or a third-party framework that probes the
selector, is then answered without a release. **The cost is real and is the one 0.24.0 named:** `-jailbroken` is added to
`NSObject`, so every object in the process answers `respondsToSelector:@selector(jailbroken)` YES.


**%hook TTAdSplashDeviceHelper**

The direct question: is this device jailbroken. Confirmed as a real selector on
TikTok 46.4.0's own binary before this was written, not guessed at.

**%hook GULAppEnvironmentUtil**

Google's own environment probe, asked here for whether the app looks like a genuine
App Store install running as itself.

**%hook FBSDKAppEventsUtility**

Meta's SDK, asked whether this is a debug build -- a jailbroken, resigned app can
answer this differently from a genuine App Store one.

**%hook AWESecurity**

Whatever this collects, it is collected about the device's own modification state --
answered by doing nothing, the same shape as every hook above it.

**%hook AppsFlyerUtils**

AppsFlyer's own device-integrity check, asked with the option to skip its own more
advanced validation -- answered as an unmodified device either way.

**%hook IESLiveDeviceInfo**

TikTok's own live-streaming device-info object, asked the same question its
download and signing checks are.

## Features/Clean/SCITTClean.h

**void SCITTInstallClean(void);**

Six switches, each refusing one question TikTok's own code asks: the feed surveys, Tako (TikTok's AI assistant) in the feed, the search
page and the comments, the floating promotion badges, the bulletin-board cards, and the sensitive-content overlay. Each gate is installed
only where the build declares the class and the selector with the encoding it was written against, and each decides on its own.

## Features/Clean/SCITTClean.x

**static NSString \*sciCleanState = nil;**


**Six switches that each refuse one question TikTok's own code asks, and none of them hides a view after it was built.**

A closed, licensed reference tweak (OSTikTok 1.3.1, `docs/investigations/ostiktok.md`) showed that these places exist: its public
settings list and the TikTok class names it asks the runtime for. Nothing was copied and none of its protected code was read. Every
class, selector and type encoding below was then read from **TikTok 47.4.0's own `MusicallyCore`** (`tools/objc-classes.py --dump`),
and who asks each gate was measured with `docs/investigations/na9-scripts/callers.py`. A reference tweak's selector is a map of its
build, never a manifest of ours (CLAUDE.md §2), and this file is the second half of that sentence.

**Who asks** (caller scan, 47.4.0; the owner attribution is the nearest preceding method, a hint):

  * Surveys: `-[TIKTOKFeedSurveyManager canShowSurvey:preModel:playInteractionContext:]` is read by `TTKFeedInteractionSurveyManager`
    (`containerWillDisplay`, `rootGestureShouldBegin:`), `TTKFeedSurveyBizComponent` and `TTKFeedDetailCommonSurveyComponent` -- the
    component that *inserts* a survey cell reads it, so refusing the answer prevents the cell rather than hiding one.
    `canShowSurveyForPreloadModel:playInteractionContext:` is the same question asked ahead of time. The three config classes answer
    the same question one level down (and `TTKABTest` asks one of them), and `TTKCommerceSurveyService -canShowSurvey:` is the shop's
    own survey, read by the survey container and the gesture controller.
  * Tako (TikTok's AI assistant): `-shouldShowTakoEntranceWithAwemeModel:referString:playlistPreviousPage:` is declared by **three**
    classes (grep every implementer: the Swift `FeedInteractionTakoEntryPluginImpl` is the one the layout code and
    `TTKFeedTikBotHelper` actually read), so all three are answered. `TTKSearchTabBar -p_isTakoAllow` is read by `p_takoStyle`;
    `TTKCommentTakoGateHelper +shouldShowTakoInCommentWithAweme:` by the comment mention ranking.
  * Floating promotions ("pendants"): every one of them -- the activity badge, the reward timer, the new-user tip -- is added to the
    screen through **one** place, `-[TTKPendantUIManager tryAddPendantWithController:inContainer:]`, called by
    `TTKNormalPendantController` and `TTKTimerPendantBaseController`. Refusing the add is the narrowest cut and leaves every
    controller's own decision logic alone.
  * Board cards: `TTKFeedBottomBarContainerView -updateWithData:` asks each bottom-bar manager `-shouldShowWithData:`.
  * The sensitive-content mask: `AWEPlayInteractionServerDerivedMaskViewManager` builds the overlay from the server's mask info.

**Not run on a device.** "Installed" beside "0 refused" on the Status screen is a hook on a path nothing takes (CLAUDE.md §4.2).


**%group SCITTCleanTakoFeedPlugin**

**47.8.0 moved the question to plugins that did not exist before** (`FeedTakoEntryPluginImpl`, `TabDataCenterTakoEntryPluginImpl`, and the
service object behind them, `TikTokTakoEntryInnerService`), each answering the same entrance question, plus `shouldShowFYPTabOrSearchInflow
TakoEntrance` for the Tako item in the tab corners. Measured by diffing the class dumps of 47.1.0 and 47.8.0. They are answered NO beside the
three that were already answered, so whichever the layout reads decides the same.


**%group SCITTCleanPendants**

Every pendant is added through here, so one refusal covers the activity badge, the reward timer and the new-user tip. The rectangle it
returns is the space the pendant took; zero is "none".

**%group SCITTCleanBoardProfile**

The "create your own board" banner on a profile. The inbox variant of this question returns an object (`@16@0:8`), not a BOOL, and an
answer of the wrong kind is worse than no answer, so it is left alone.

**%group SCITTCleanMask**

The overlay is built by this manager from the server's mask info and removed by the person tapping "watch video". Not building it is
the whole feature; nothing about the video, the model or the server's answer is touched.

**Class survey = NSClassFromString(@"TIKTOKFeedSurveyManager");**

Each gate waits for its own class, its own selector and the encoding it was written against: a hook on a selector the class does not
declare would *add* it (CLAUDE.md §4.2), and one build missing a class must not cost the others.

## Features/Comments/SCITTComments.h

**void SCITTInstallComments(void);**

Turn on two features TikTok's own comment panel already contains and keeps behind server-side switches: the comment search icon and the
"translate all comments" button. Nothing is built here; the app's own code draws and runs both, and whether the server then answers
for this account is TikTok's.

## Features/Comments/SCITTComments.x

**@interface TTKABTest : NSObject**


**Search and translate the comments with TikTok's own code, not a copy of it.**

The comment panel of TikTok 47.4.0 already contains both. Search: `TTKCommentSearchEntranceComponent` (with
`TTKCommentSearchEntranceButton` and the result views `TTKSearchComment…`), shown when `+[TTKABTest searchCommentIconEnabled]` answers
yes -- a server-side experiment flag, read by `-[TTKPlayInteractionCommentManager presenterDidBuildCommentVC:]` when the panel is built.
Translate: `AWECommentsTranslationController` (batch translation, inline translation, the "show original" label) draws its translate-all
button when `-isTranslationButtonDisplayEnabled` is yes.

Both are the **decision**, so the app builds nothing it was not going to build and the person gets TikTok's own interface, in the right
place, in the right language and mirrored on an Arabic phone. The alternative -- a search box and a translator of our own over the loaded
comment list -- is a second implementation of something the app does, and was not written for that reason.

**What this cannot promise, and does not pretend to.** A flag forced here changes the client's question only. If TikTok's server does
not serve comment search or translation for the account, the icon can appear and then show nothing, and no tweak can change that. The
Status screen counts how many times each question was asked and how many answers this changed (a question that is never asked is a
gate on a path nothing takes; an answer that was already yes is a switch that did nothing). **Not run on a device**, and not runnable
in the simulator: a signed-out TikTok has no comment panel features to ask for.


**static id SCITTCommentOf(id handler) {**


**The comment a long-press row acts on is `context.selectedComment`**, on the handler the row belongs to (`TTKCommentListRowActionItemHandler
-context`, `TTKCommentListRowActionContext -selectedComment`; `-comment` is the same object for a top-level comment and the *reply* is
`selectedComment` when a reply was pressed). Read through the safe accessors: these are the app's own models and a half-built one must
answer nil, not trap.


**static __weak id sciCopyingComment = nil;**

The comment being copied right now, set for exactly the length of the Copy row's own action. The Copy handler calls
`+[TTKCommentCopyOperation copyContent:tokenText:identifier:]` synchronously from `-handleAction` (seen in the disassembly and in the call
trace), so a plain static is a correct scope, not a hope.

**static BOOL SCITTIsStickerComment(id comment) {**


**TikTok's long-press panel already has a row for a comment's picture, and it is the right place for ours.** The panel is a list of row
handlers (`TTKCommentListRowAction…Handler`, one class each: Report, Translate, Copy, and the Swift `…SavePhotoHandler`,
`…SaveStickerHandler`, `…PhotoToStickerHandler`); each answers three gates (`isBasicRequirementEnabled`, `isInteractionEnabled`,
`isManagementEnabled`) and the panel then draws a cell from the handler's own `longPressTitle` and `longPressIconImage` and calls
`didSelectedCell` on a tap (measured with a call trace on 47.1.0). **The `TUXActionSheetAction` a handler also builds
(`makeActionItem`, through `TTKCommentListRowActionItemFactory`) is the older action-sheet style, which this panel does not draw:** the
first version of this hooked that and the row appeared with TikTok's title and a tap that reached nothing of ours.

**What TikTok offers for a sticker is "Save sticker", which adds it to the account's sticker favourites and saves nothing to Photos.** "Save
photo" is for a comment that carries a *photo* (`imageList`) and only when its author allows it (`allowDownloadPhoto`). A sticker is a
library item (a model `hasSticker`, `stickerData`), not somebody's own picture, so the Save-photo handler is answered YES for a sticker
comment and its title, icon and action are replaced for that comment alone. Nothing is bypassed: a *photo* comment is not touched, and
its author's choice still decides.

The links are the sticker's own (`stickerData.animatedUrl` and `.staticUrl`, each in three sizes, each an `AWEURLModel` with an
`originURLList`), handed to the same saver as a photo post -- which measures them, takes the largest that decodes, and keeps an animated
WebP moving as a GIF.


**static UIImage \*SCITTStickerRowIcon(void) {**

The row's icon: the system's "save" arrow, in the colour of the other rows' icons (black on the light panel, white on the dark one), **not a
template image** -- a template takes the app's tint, which is blue here, and every neighbouring icon is plain. Built once, with a dark variant
registered on it so the right one is drawn whichever way the phone is set.


**for (NSString \*size in @[@"highResolutionURL", @"midResolutionURL", @"lowResolutionURL"]) **

Largest size first, the animated one before the still of the same size; the saver measures them anyway and this is only the order it
meets ties in.

## Features/Confirm/SCITTConfirm.h

**void SCITTInstallConfirm(void);**

Installs the confirmation hooks. Every one of them passes straight through when its own switch
is off, so this is safe to install unconditionally and the switches decide behaviour at tap time
rather than at launch.


**NSString \*SCITTConfirmReport(void);**

What the confirmations have done this launch: asked, allowed, cancelled -- and which hook points
attached at all, since a confirmation nobody sees has those two very different causes.

## Features/Confirm/SCITTConfirm.x

**@interface TTKFeedInteractionLikeManager : NSObject**


Ask before a like, ask before a follow.

**Every hook point here was confirmed against the real TikTok 46.4.0 framework, with its type
encoding read rather than assumed** -- `tools/objc-classes.py` now prints encodings beside
selectors for exactly this, after a hook declared from a selector's *name* crashed the app
repeatedly (a `^q` out-parameter written as an `NSInteger`, a `void` return written as `id`):

  TTKFeedInteractionLikeManager   -onLikeButtonClicked          v16@0:8
  TTKFeedInteractionLikeManager   -doubleTapLikeWithAnimation:   v24@0:8@16
  AWEPlayInteractionUserAvatarElement  -onFollowViewClicked:     v24@0:8@16
  AWEIMProfileRelationView        -p_didTapFollowButton          v16@0:8

Both reference tweaks hook the same four, which is as much corroboration as this project ever
gets -- but the encodings are ours, from our build, because a working tweak's selector list is
what worked for its author.

**The one design decision worth reading: `%orig` is never captured in a block.** A confirmation
is asynchronous -- the answer arrives after the method has already returned -- so the obvious
shape is to call `%orig` from the alert's handler, and `%orig` inside a block is exactly the
fragile Logos construct this project's own toolchain notes warn about. Instead the action is
*replayed*: a flag is raised, the same selector is sent to the same object, and the hook lets it
through untouched. That also makes nesting safe by construction -- if TikTok's double-tap path
calls the button path internally, the inner call sees the flag and asks nothing.


**static BOOL sciReplaying = NO;**

Raised only while a confirmed action is being replayed.

Read and written on the main thread alone -- every one of these hooks is a tap handler, and the
replay happens inside a `UIAlertAction` handler, which UIKit runs on the main thread. A lock here
would be answering a question that cannot be asked.

**static NSMutableArray<NSString \*> \*sciAttached = nil;**

There is no third counter, and that is deliberate: a refusal is `asked - allowed`.

A cancel *button* handler would have missed the sheet being dismissed by a tap outside it, which
is an answer of no that no button reports — so a counter incremented in that handler would have
disagreed with the other two, and the first attempt at this file set one from the difference at
ask time, when the answer had not arrived yet. Deriving it at report time is the only version
that cannot drift.

**static void SCITTAsk(NSString \*title, NSString \*symbol, void (^proceed)(void)) {**


Asks, and calls `proceed` only on yes.

**The question is asked in the tweak's own sheet, not in a `UIAlertController`, and that was a
deliberate replacement.** A system alert appearing over TikTok's black feed reads as an error
dialog from the app rather than as a setting the person turned on themselves -- and it looked
like nothing else this tweak draws, while the saving banner and the feed button share one dark
blurred material. `SCITTSheet` also needs no view controller to present from, which removes the
whole class of failure where TikTok already has something presented.

**When there is nowhere to ask, the action happens.** A confirmation that cannot be presented
must not become a silent refusal: that would turn "ask me first" into "liking is broken", which
is the same mistake as hiding the download button whenever its preferred model lookup failed.
The point of a confirmation is the question, and if the question cannot be put, the tap the user
actually made is the best available answer.


**- (void)doubleTapLikeWithAnimation:(id)animation {**

The double tap on the video itself, which is where an accidental like actually comes from --
hooked separately because it is a separate entry point, not a caller of the one above on every
build. Its argument is an object (`v24@0:8@16`), carried through the replay unchanged rather
than reconstructed.

**- (void)p_didTapFollowButton {**

The follow button on a profile page and in a chat's own profile header. A different surface with
its own selector, so following from a profile is asked about too -- otherwise the switch would
only cover the feed and read as unreliable rather than as scoped.

**if (NSClassFromString(@"TTKFeedInteractionLikeManager")) [sciAttached addObject:@"like"];**

Recorded from the runtime rather than assumed from the hook list: a `%hook` on a class this
build does not carry attaches nothing and says nothing, which is how a feature is reported
missing for releases while its switch is on.

**return [NSString stringWithFormat:@"%@ | %@ | asked %lu, allowed %lu, refused %lu",**

Three counters, not one. "It never asked" and "it asked and I cancelled every time" are the
same number of likes and completely different findings -- the tally-versus-snapshot rule from
CLAUDE.md, applied before it costs a release this time.


**@interface AWECommentModel : NSObject**

A comment's heart and thumbs-down. Both are target-actions of the cell (`-onLikeAction:` / `-onDislikeAction:`, `v24@0:8@16`, read
from TikTok 47.4.0); the model is the cell's `-commentModel` and says whether the heart is already on (`-userDigged`, `B16@0:8`).

**id model = [self respondsToSelector:@selector(commentModel)] ? [self commentModel] : nil;**

Taking a heart back is never asked about -- the same rule as an unlike or an unfollow on the video. When the model cannot say
(a build that renamed the getter), the tap is asked about: a question too many is better than a heart nobody meant.

## Features/Copy/SCITTCopyMenu.h

**void SCITTShowCopyMenu(id _Nullable awemeModel, UIView \*_Nullable anchor);**

A dropdown that opens beside the download button and lets the person copy one thing about the video at a time: the video's link, its
caption, the sound's link, the account's name, its bio, its profile link. **Each row copies exactly what it says and nothing else**, and
shows under its title the text it will copy, so a wrong value is visible before it is chosen.

Reads only what the model already holds (accessors that answer with an object); nothing is fetched and nothing is sent. A row with
nothing behind it is not drawn. `anchor` is the button the menu hangs from.


**BOOL SCITTCopyMenuIsOpen(void);**

Whether the dropdown is on screen now. The next-video-at-the-end switch asks, so a menu opened on one video is never left hanging over
another one (seen in the simulator: the feed moved on under an open menu and its rows described the video that had just left).

## Features/Copy/SCITTCopyMenu.m

**static NSUInteger sciCopyAsked = 0, sciCopyOffered = 0, sciCopyEmpty = 0, sciCopyCopied = **


**A dropdown from the download button, rows that each copy one thing.**

The first version was a bottom sheet of four rows, one of which glued the account, the caption and the link into a single block. It
is replaced by six independent rows, drawn as a small menu that hangs from the button the hold began on (to its left when the button
is on the right half of the screen, as TikTok's rail is). Each row shows what it will copy, truncated to a line, so the person checks it
by reading rather than by trusting a label.

Where each value comes from (47.1.0 class metadata, every accessor returns an object):

  video link   AWEAwemeModel -shareURL, else -shareInfo.shareUrl, else built from the account and the post id
               (`https://www.tiktok.com/@<name>/video/<id>`, the form TikTok itself resolves)
  caption      AWEAwemeModel -descriptionString
  sound link   AWEAwemeModel -music -> AWEMusicModel -shareInfo -> AWEShareInfoModel -shareUrl   (no built fallback: a guessed
               address for a sound would be a guess)
  username     AWEAwemeModel -author -> AWEUserModel -uniqueIDForShow, copied with its `@`
  bio          AWEUserModel -signature
  profile      built from the username: `https://www.tiktok.com/@<name>`

**Not run on a device.** The report names the source of the last video link, so a wrong one is traceable.


**static NSString \*SCITTCleanedLink(NSString \*link) {**

TikTok's share address with what the share added taken off: on a TikTok host the path alone names the post or the sound, and
everything after the `?` is the sharer's (`_r`, `u_code`, `sharer_language`, `_d`, `share_item_id`, `source`, ...). Copying it
would hand that to whoever receives the link. Any other host is left exactly as it came.

**if (SCIPrefEnabled(SCIPrefAudioSave)) {**

**Not a copy row: it saves the sound** (SCITTAudioSave.m). One row, one meaning -- "save the audio of this post". The video's own track is taken
when the video's link is known (the item captured for *this* model, `+itemForModel:`, never "the newest capture", CLAUDE.md §5.4); when it
is not, the post's own sound is fetched instead, so the row never has nothing to do while the post has a sound.

**- (instancetype)initWithRows:(NSArray<SCITTCopyRow \*> \*)rows anchor:(CGRect)anchor inWindo**

The look: one dark glass card with the tool's mark and name at the top, then one row per thing that can be copied -- an icon in a small
rounded well, the name of the thing, and under it exactly the text that will be copied. A hairline between rows, a wider gap between the
groups (the video / the account). Choosing a row turns its well green with a check and says "Copied" in place of the preview, and the card
closes a moment later: the confirmation is on the row that was touched, not a banner somewhere else.


**CGFloat height = y;**

To the left of the button when it is on the right half of the screen (TikTok's column), to the right otherwise; centred on the button
and clamped inside the safe area so it never runs under the status bar or the home indicator.

## Features/Copy/SCITTHold.h



**void SCITTInstallHold(void);**

Follows a single finger held for half a second from `-[UIWindow sendEvent:]` and decides what the hold was on: one of this tweak's
download buttons (the copy menu), or text on a profile (copied). Does nothing while the "Hold to copy" switch is off.

## Features/Copy/SCITTHold.x

**static NSUInteger sciHoldToken = 0;**


**The hold is followed by the window, not by a recogniser on the thing held.**

The first version put a long-press recogniser on the download button and copied nothing: TikTok's feed has its own long-press (the
panel), a gesture that recognises first fails the others, and a recogniser added below it loses that race. Instagram's copy feature in
this repository met the same wall and was fixed the same way (CLAUDE.md §5.1, 4.7.9): `-[UIWindow sendEvent:]` sees the raw touch
before any recogniser, so a half-second timer started at touch-down, stopped by a lift, a move of more than 12 points, a second finger or a
cancel, does not depend on who else is listening. The touch is never consumed -- `%orig` always runs -- so everything underneath
behaves exactly as before.

What the hold was on:

  * one of the tweak's download buttons -> the copy menu for that video (`SCITTCopyHoldOnDownloadButton`);
  * text on a profile -> that text is copied. "A profile" is a responder chain that passes through a controller whose class name holds
    `Profile`; the text is the first label, text view or text-bearing view at or above the finger, within five superviews. A control
    in the way (a button, a tab) means no copy: a hold on a button is not a request to copy its title.

**Not run on a device.** The report keeps the class chain under the last hold that matched nothing: a miss will name the view.


**static BOOL sciHoldPending = NO;**

**Why a hold did not reach half a second** (0.29.2). A phone's report said `holds begun 22, reached half a second 0`: the timer was started and never
survived, and a single counter could not say who stopped it. Every way the timer can be cancelled is counted apart, while one is pending, plus the
longest a finger stayed down and the farthest it drifted -- the stage before the one that failed (CLAUDE.md §5.1, the copy-by-press lesson).

**static NSHashTable<UIGestureRecognizer \*> \*sciSilenced = nil;**

Long-press recognisers switched off for the length of one touch that began on a download button, and how many touches that was.
TikTok's own long-press (the panel with Report, Download and Clear display) recognises at the same half second as ours and opened
under the copy menu; it is not asked to listen while a finger is on our button, and is given its ears back the moment the finger lifts.


**if (seen.count < 24) [seen addObject:[NSString stringWithFormat:@"%@%@@%@", NSStringFromCl**

Every recogniser on the chain is named in the report, silenced or not: if TikTok's panel still opens on a phone, the class that
opens it is in that line and nowhere else.

## Features/Download/SCITTDownload.h

**NSString \*SCITTDownloadReport(void);**

What the last save attempt actually did, in the words of whatever refused it --
an HTTP status, Photos' own reason, or which extension/MIME pair decided a file was
audio. For the status screen: "couldn't save it" on a HUD is all a user needs and
nothing a fix can be built from.


**void SCITTRecordDownload(NSString \*state);**

Records that state. Called from the downloader itself; declared here so the
status screen and the downloader agree on one source of truth.

## Features/Download/SCITTDownload.m

**@property (nonatomic, assign) NSUInteger candidateIndex;**

Which of `item.candidates` is being fetched, and what the ones already tried
turned out to be -- so a give-up message can name every link it rejected rather
than only the last.

**static NSMutableSet<SCITTDownload \*> \*_running = nil;**

Kept alive by hand while it runs -- an NSURLSession retains its delegate, but
nothing retains the object here, so without this it is released the moment +save:
returns and the download stops with no error and no callback. Locket's and X's own
downloaders keep the same set for the same reason.

**static NSUInteger sciCancelEpoch = 0;**

Cancelling: one banner, so one thing to cancel. Each operation notes the epoch when it begins; cancelling bumps it, and every stage after a
wait asks whether its epoch is still current, so "cancelled" is real rather than a banner over a transfer that saves anyway. Requests on a
shared session are registered in a weak table and cancelled (which wakes a waiting semaphore); video transfers own their session.

**SCITTArmCancel();**

**Shown on the tap, before anything slow.** The gap the owner reported was not a stall in
the download -- it was the Photos permission callback plus a `HEAD` for every candidate
link, up to ten seconds each, all of it ahead of the first pixel of feedback. The work was
running; nothing said so. **A button must answer the finger, not the network.**

**NSMutableArray<NSString \*> \*origins =**

Grown and shrunk together with `links`, because a parallel array that is only
sometimes updated is worse than none: the labels stay plausible while naming the
wrong thing, which is exactly what a device report showed.

**SCITTRecordDownload([NSString stringWithFormat:@"no candidate was a video — %@",**

Every candidate fetched and every one of them turned out to be something
other than a video. Naming all of them is the point: one rejected link says
nothing, the whole list says which chain family to stop trusting.

**if ([task.response isKindOfClass:[NSHTTPURLResponse class]]) {**

An HTTP error answers with a body like any other response, and NSURLSession
hands that body over as a perfectly successful download -- so a 403 on the
resolved link arrives here as an error page saved with a .mp4 name, which
Photos then refuses for reasons that say nothing about the real cause.

**if (videoTracks == 0 && audioTracks == 0) {**

Neither kind of track at all is a file that is not media -- an error page, a
truncated transfer, an HTML redirect that answered 200. Saying so is worth far
more than handing it to Photos and reporting whatever Photos makes of it.

**SCITTRecordDownload([NSString stringWithFormat:@"Photos refused: %@",**

Named, not just "couldn't save it". Photos refuses a video for reasons that
need opposite fixes -- a file it will not decode, a permission narrower than
it appeared, a zero-length download that answered 200 -- and the message
shown so far could not tell any of them apart.


**@property (nonatomic, assign) BOOL cancelled;**

Set by `+cancelAll` and read by every callback that could still arrive: a cancelled transfer must never fetch a next candidate,
import a file or put the banner back.

**+ (UIViewController \*)topViewController {**

Saves every picture of a photo post, in order, on a background queue (+dataWithContentsOfURL: blocks per picture). Each picture is
imported in its own change block so one failure does not discard the post; the counter reports both numbers ("saved 6 of 8").

**if (SCIPrefEnabled(SCIPrefExternalHD) && item.itemID.length) {**

The one link in this tweak that leaves TikTok, and only on request: it asks tikwm.com, keyed by the post id, so it tells a third party
which video is being watched. Off unless switched on, and its own row says so.

**[SCITTToast showText:SCILocalized(@"save_working") symbol:@"arrow.down.circle" progress:0]**

The banner is already on screen from the tap; this only gives it a real fraction to show
now that a transfer exists to measure.

**NSURL \*staged = [NSURL fileURLWithPath:**

Asked of the file, not of its name: a URL's extension and a response's MIME type were each wrong on a real device (a genuine video saved
as "sound saved"). The downloaded file's own track list is the measurement.

**if (audioOnly) {**

Audio is a rejected candidate, not an outcome: `originURLList` can answer with the sound's link, so an audio-only file means "wrong
candidate, try the next". Only when every candidate lacked a video track is audio accepted (see -fetchCurrentCandidate's exhausted branch).

**[self rejectCandidate:[NSString stringWithFormat:@"transfer failed: %@",**

A transfer that failed outright is a rejected candidate like any other -- the
next link in the list may well be reachable when this one was not.

**[SCITTDownload report:message ok:success];**

Left to `+report:` below, which turns the banner into its finished state rather than
taking it away and putting a second one back.

## Features/Download/SCITTDownloadInternal.h

**file header**


 SCITTDownloadInternal.h
 Albrhi for TikTok

 What the files of Features/Download share. Nothing outside this folder imports it.

   SCITTDownload.m         saving a video: the transfer, the candidates, the banner
   SCITTDownloadPhotos.m   saving a photo post, one picture or all, or one picture with the post's sound
   SCITTDownloadRanking.m  measuring candidate links and ordering them
   SCITTPhotoFile.m        bytes to pictures, and pictures to Photos
   SCITTStillVideo.m       a picture and a sound as one video

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.

## Features/Download/SCITTDownloadPhotos.m

**if (all.count < 2) {**

**One picture is still a question now, and that is the change.** It used to save immediately
whenever the post had a single image, because the only question then was "this one or all of
them" and there was nothing to choose between. There is now: the post's sound can be laid
over the picture and saved as a clip, which is a real choice about a one-picture post too.

**[self savePhotos:@[current]];**

Nowhere to ask. Saving the one on screen is the conservative answer: a post of sixteen
arriving whole in Photos unasked is the complaint this exists to answer, and one more tap
gets the rest.

**[SCITTToast showText:SCILocalized(@"audio_working") symbol:@"music.note" progress:-1];**

Indeterminate rather than a percentage: the work here is a download, a render and an
export, and a bar that only knows about the first of the three tells the user the save is
finished when it is a third done.

**+ (void)savePhotos:(NSArray<NSArray<NSURL \*> \*> \*)groups {**

A picture is a list of links, and the save takes the first whose bytes actually read: a variant can be unreadable on this phone (a VVC
still, which iOS cannot decode, was refused by Photos with 3302) while the model offers others. Not a failure to stop on: a reason to try
the next link.

**sizes[candidate.absoluteString] = @(bytes > 0 ? bytes : LLONG_MAX / 2);**

A link that will not answer keeps its place rather than sinking: refusing
to be measured is not evidence of being small, and this project has
already disabled a working feature by treating it as such.


**+ (void)offerAudioForPicture:(NSArray<NSURL \*> \*)picture item:(SCITTMediaItem \*)item {**

Offers the post's sound over one picture, and saves the picture plainly if the answer is no. The offer is only made when there is a sound.
(A format string is a callee: `%.0f` with an `int` literal read every clip as "0 seconds".)

**+ (void)saveClipFromPicture:(NSArray<NSURL \*> \*)picture**

One picture plus the post's sound, saved as a video. Both are fetched through the photo helper (browser headers, HTTP status). The sound
not arriving does not fail the clip: the picture is written regardless.

**NSString \*note = nil;**

The same walk the photo save does: a variant iOS cannot decode is the next link's
turn, not the end of the attempt.

**NSArray<NSURL \*> \*ordered = group;**

For one picture, the largest readable variant, measured with one HEAD per link ("first" is a position in a list, not a size). Only
for a single picture: an album of twenty-one at ten links each would be two hundred round trips before anything is saved.

**NSMutableArray<NSURL \*> \*clean = [NSMutableArray array];**

Clean before watermarked, and size only decides inside each kind: a watermarked copy is the same picture with something painted
on it and usually the larger file, so sorting by bytes alone saved the watermark back.

**BOOL watermarked = [origin rangeOfString:@"watermark"**

Only the accessor's name knows this. Nothing measurable about the bytes
says whether a watermark is painted into them.

**NSString \*kind = SCITTSniffImageKind(data);**

Read here, before Photos is asked: a format the phone has no decoder for is
the next link's turn, not an error to stop on.

**if (lastError.length && !tried.count) noData++;**

Counted by what actually happened: nothing readable is a different problem
from nothing arriving, and both used to land in one number.

**NSMutableString \*note = [NSMutableString stringWithFormat:@"photo post — saved %lu of %lu"**

Counted apart, because a download that never arrived and a library that refused
the file need different fixes and one number said only that nothing happened.

## Features/Download/SCITTDownloadRanking.m

**NSURL \*SCITTExternalHDLink(NSString \*identifier) {**

Asks the external service for its HD link, or nil. The service is an API, not an endpoint: one JSON request names the links, and the
`…/hdplay/<id>.mp4` shortcut only works afterwards. On the one video measured, `hd_size` was byte for byte the file already downloaded
internally, so the route is not always better, and it tells a third party what is being watched: off by default.

**kind = response.MIMEType.lowercaseString;**

**The type was in the response all along and 0.14.0 threw it away.** Measuring
by size alone chose a 0.9 MB `audio/mpeg` over an .mp4 whose HEAD was refused --
saving the music, which this project has already recorded as worse than saving
nothing. Size only ever settles a tie *between videos*.

**+ (NSArray<NSURL \*> \*)orderByMeasuredSize:(NSArray<NSURL \*> \*)links**

Reorders an item's candidate links so the largest file is tried first (off the main thread, skipped for a single link). TikTok populates the
ladder only with the gears it is streaming (five gears up to 720 on one video, a single `comet_lowest_540_1` on the next), so neither the
ladder nor `downloadNoWatermarkURL` is reliably better; the byte count is.

**if ([origin isEqualToString:@"tikwm HD"] && size > 0) rank = 3;**

Switching the external HD source on is a request for *that source*, not a hint to be
outvoted by an internal link that happens to measure larger. It ranks above them all
when it answers at all — and when it does not answer, it keeps its ordinary rank and
loses on the merits, so a service that is down costs the download nothing.

**sciMeasured = [NSString stringWithFormat:@"%@ — took %@",**

A link that would not answer scores 0 and sinks to the bottom rather than being dropped:
a server that refuses HEAD still serves GET, and losing a working link to a measurement
that failed would be the same class of mistake as hiding the button when a lookup
returned nil.


**void SCITTAddBrowserHeaders(NSMutableURLRequest \*request) {**

Headers a plain `NSURLSession` request does not send: the external HD service declined a request that does not look like a browser's;
TikTok's own CDN does not mind, so every measurement carries them.

**for (NSString \*key in @[@"hdplay", @"play"]) {**

`hdplay` first, then the plain copy: both are watermark-free there, and the
second is still better than nothing when a post has no HD variant at all.

**long long SCITTMeasureByRange(NSURL \*url, NSString \*\*outKind) {**

The same question asked a second way, for servers that refuse HEAD: a one-byte range GET answers, and `Content-Range: bytes 0-0/12345`
gives the total (a refused HEAD was scoring zero and sinking the external HD link the user had switched on).

**NSUInteger index = [links indexOfObjectIdenticalTo:url];**

A clean video outranks a watermarked one whatever the sizes say; among equals, size decides. The index is the loop's own, never
`-indexOfObject:` (it mislabelled every link once the external address was inserted at the front): a parallel array is walked in lockstep.

**[measured sortUsingComparator:^NSComparisonResult(NSURL \*a, NSURL \*b) {**

Kind first, size second. A bigger audio file is still the wrong file, and a bigger
watermarked file is still a watermarked file.

## Features/Download/SCITTPhotoFile.m

**BOOL SCITTSavePhotoData(NSData \*data, UIImage \*image, NSURL \*source,**

Saves one downloaded picture, trying three ways and naming the one that worked. `PHPhotosErrorDomain 3302` is Photos refusing the format,
not the bytes (a data resource has no file name, so the library guesses the type, and WebP it will not take). So: the original bytes with
their own file name (saved exactly as posted), then a JPEG re-encode of the decoded image, then the plain image request.


**NSString \*SCITTSniffImageKind(NSData \*data) {**

What a blob of bytes is, from its own signature. The two non-image answers matter as much as the image ones: a CDN that refuses a request
answers HTML or JSON, which arrives as a successful download of something that is not a picture.

**UIImage \*SCITTDecodePicture(NSData \*data) {**

The picture these bytes hold, or nil when nothing on this phone can read them. `UIImage` and `ImageIO` are two different answers: `UIImage`
declines formats the system can decode. When both refuse (a VVC still), the caller's business is the next link, not an error message.

**NSData \*SCITTFetchPhoto(NSURL \*url, NSString \*\*outNote) {**

Downloads one picture and says what happened when it does not arrive. `+dataWithContentsOfURL:` cannot report an HTTP status (a 403 page
and a photograph are both "some bytes") and sends no useful headers.

**NSURL \*SCITTStageAudio(NSURL \*remote) {**

The post's sound on disk with an extension `AVURLAsset` can act on: TikTok's music links carry no extension, and AVFoundation picks its
parser by it, so the first bytes name the container.

**NSString \*kind = SCITTSniffImageKind(data);**

The file name is built from what the bytes are, not from the URL (an opaque id, or a misleading extension): a WebP announced as a JPEG
was refused with `PHPhotosErrorDomain 3302`.

**if (!image) {**

Decoded through ImageIO as well as UIImage: `UIImage` declines some of what TikTok serves, which made the JPEG fallback unreachable
exactly when it was needed.

**\*outError = [NSString stringWithFormat:@"%@ [%@, %lu bytes, named %@; tried: as posted%@]"**

What the bytes are, named: a refusal has two causes with one sentence (a real picture in a format Photos will not take, or an HTML/JSON
refusal from the CDN), and one is a format problem and the other a download problem.

## Features/Download/SCITTPlaybackProbe.h



**extern NSString \*SCITTPlaybackReport(void);**

What the player was offered and what it chose — the one comparison that settles whether a
better gear exists than the one the download takes.

## Features/Download/SCITTPlaybackProbe.x

**void SCITTInstallPlaybackProbe(void) {**


**No hook. This reads a type encoding and nothing else.**

0.15.1 hooked `AWEVideoPlayBitrateControler`'s selection method with a signature invented
from the selector name — `(double)duration`, `(NSInteger)trategyType`, returning `id` — and
TikTok crashed repeatedly. Arguments of the wrong width arrive in the wrong registers; there
is no polite failure. `class_getInstanceMethod` returning non-NULL proves the selector
exists and says nothing whatever about its types.

So the missing step is taken on its own, with no hook installed and therefore no way to
crash: `method_getTypeEncoding` gives the real signature, and the settings screen prints it.
A future release can then declare exactly that and refuse to install on any mismatch.

**Why this is still worth asking.** 0.16.0 tried to reach the player's ladder without a hook
by reading `__playBSModel` and its siblings off the video model — and the device answered
that each returns a *single* gear at the same low bitrate as `bitrateModels`, not the
four-times-larger list the player is handed. The high-bitrate models are not on the object
this tweak holds, so the only place they have ever been observed is that method's argument.

## Features/Download/SCITTStillVideo.h

**@interface SCITTStillVideo : NSObject**


One picture plus the post's sound, written as a video.

A TikTok photo post is a slideshow with music, and saving a picture from it throws the music
away -- which is most of what made the post. This writes the chosen picture as a still video of
a chosen length with that sound over it, which is what the Instagram tweak already does for the
same reason.

**Two steps rather than one, and the reason is that neither step is the hard one people expect.**
`AVAssetWriter` can write a still into a video track but has to be fed audio sample by sample;
`AVAssetExportSession` handles audio properly but cannot invent a video track from a `UIImage`.
So the picture becomes a silent video first, and a composition then lays the trimmed sound over
it and exports the pair. Each half is then the thing its own API is for.


**+ (void)renderImage:(UIImage \*)image**

Writes `image` for `seconds` with the audio at `audioURL` over it, then hands back a file URL.

`completion` runs on an arbitrary queue with either a URL or a reason -- never both nil, so a
caller reporting failure always has something to report.

## Features/Download/SCITTStillVideo.m

**static const int32_t kSCIStillFPS = 15;**

15 frames a second for a picture that never moves.

Nothing in the frame changes, so every frame after the first is the same pixel buffer -- but a
video track still needs frames spread across its duration or players show a black screen after
the first instant. Fifteen is enough for that and keeps a 60-second export at 900 appends of an
already-rendered buffer, which costs nothing measurable.

**static CVPixelBufferRef SCITTPixelBufferForImage(UIImage \*image, CGSize size) {**

The image drawn into a pixel buffer once, at even dimensions.

H.264 requires even width and height, and a photo whose size is odd by one pixel fails the
encoder rather than being rounded for you.

**(CGBitmapInfo)kCGImageAlphaNoneSkipFirst);**

Cast written out, because the parameter is a
`CGBitmapInfo` and the constant is a
`CGImageAlphaInfo` -- two enums that share a bit
field by design. **CI's clang rejects the implicit
conversion under `-Wimplicit-enum-enum-cast` and
the local one does not**, which is the first time
this project has hit a warning that exists on one
toolchain and not the other: a clean local build
is not proof of a clean CI build.

**AVAssetTrack \*audioTrack = nil;**

**Audio is optional here, deliberately.** A post whose sound could not be resolved or
downloaded still produces a saveable clip of the picture; refusing the whole export
because the music is missing would be the "correct principle in the wrong place" mistake
this project has already made once, when a button was hidden because a lookup failed.


**CGContextSetFillColorWithColor(context, [UIColor blackColor].CGColor);**

Filled black first: a picture with transparency or one that does not fill an even-sized
canvas would otherwise carry whatever was in the buffer's memory.

**int spins = 0;**

Waiting rather than dropping: `-appendPixelBuffer:` refuses while the input is not ready
and a dropped frame here is a gap in the middle of the clip.

**CMTime take = CMTimeMinimum(length, audioTrack.timeRange.duration);**

Trimmed to whichever is shorter: asking for ten seconds of a seven-second sound
is not an error, it is seven seconds of sound.

## Features/Download/SCITTWatermark.h

**extern void SCITTInstallWatermarkHooks(void);**

Installs the watermark hook, or stands down if the class is absent.

Called from the tweak's own `%ctor` after the panel gate, like every other group here, so
"off" really means no hooks installed.

## Features/Download/SCITTWatermark.x

**@interface AWEAwemeACLItem : NSObject**


The class that carries a post's watermark decision.

Confirmed present in TikTok 46.4.0 by reading MusicallyCore's own class metadata: it
declares `watermarkType` (an unsigned integer) with a setter, and `AWEAwemeModel` declares
`allowDownloadWithoutWatermark` and `preventDownload` beside it. NA9 hooks the same setter,
which is a second confirmation of the target rather than the source of it.

**static NSUInteger sciForced = 0;**


`AWEAwemeModel` comes from TikTokHeaders.h, which every file here already shares.

**The permission flags' names differ from what the references use, and that matters.** NA9
hooks `-canDownload` and `-isPreventDownload`; neither is on this class in 46.4.0. This build
declares `preventDownload` and `disableDownload`, confirmed from its own class metadata --
the same "a working tweak's selectors are not your build's" trap this project has now hit
four times.

**sciForced++;**

Zero is "no watermark". Forced at the setter rather than at the getter because the app
reads this value through more than one path, and a stored zero is true for all of them
while a lying getter is only true for the callers that go through it -- the same lesson
the YouTube tweak paid for with `-bypassOnesie`.

**sciForced++;**

Counted here as well as at the setter, and this was a real gap: the device reported
"0 cleared" while the getter was very likely answering thousands of times, because only
the setter incremented. A counter that does not count the path that actually runs says
"not working" about working code -- the same failure as the tally that recorded only the
last event.

**return 0;**

Both ends, because NA9 hooks both and the reason is sound: the setter covers every
reader of the stored value, but a value TikTok never sets keeps whatever it decoded from
the response. Answering the getter as well costs nothing and closes that case.


**- (NSUInteger)watermarkType;**

Declared as a method, not a property: the hook below overrides the getter by that name, and
a @property here would make the two the same declaration twice over.

## Features/Extras/SCITTExtras.h

**void SCITTInstallExtras(void);**

The account limit, the recall of a received message, and a local record of profile visitors.

**Three features that share nothing but their provenance**: each was confirmed against the real
46.4.0 binary before a hook was written, and each installs only if the runtime encoding matches
what it was compiled against.

## Features/Extras/SCITTExtras.x

**@interface AWEUserService : NSObject**


**Where these came from, and what was measured before any of it was written.**

The three features exist in VibeTok, which is unlicensed and is read here for architecture only
-- never for code, the same line this project keeps for every unlicensed TikTok reference. What
its hook table gave was a list of *places to look*, and every one of them was then confirmed
against the real binary with tools/objc-classes.py before a line was written.

**That confirmation immediately corrected it.** VibeTok hooks `-isRecalled` on `TIMOMessage`;
**that selector does not exist in 46.4.0 at all** -- the property is `recalled` and its getter is
`-recalled`. A reference's selector is what worked for its author, not what is in front of you,
which is a rule this project has already paid for twice with `downloadAddr` and
`bestURLtoDownload`.

Confirmed on 46.4.0, and again on 45.7.0, so these are stable across two builds rather than
true of one:

    AWEUserService              -maxLoginedAccounts        Q16@0:8
    TIMOMessage                 -recalled                  B16@0:8
    TTKProfileViewsPresenter    -model                     @16@0:8   (NSMutableArray)


**@interface AWEIMMessage : NSObject**

47.1.0 draws a direct text message in `AWEIMTextMessageCellView` (a view, not a table cell: `AWEIMTextMessageTableViewCell` is not in that
build), whose bubble is a `CAShapeLayer` filled by `-p_setBubbleLayerColor`. `-message` and `-cellViewModel` come from its base class
`AWEIMMessageBaseCellView`; `AWEIMMessage -serverMessageID` is a `long long`, the same id `TIMOMessage` carries as an `NSNumber`.

**static NSUInteger sciRecalledSeen = 0, sciRecalledStored = 0, sciTintApplied = 0, sciTintR**

The messages whose sender took them back, by `serverMessageID` -- **kept in a file now** (`SCITTRecalledStore`, 0.29.0), so a message
stays visible, and stays marked, across launches and not only for the one in which the recall arrived.

**The hook that hides the recall is also the only thing that knows one happened.** `%orig` answers YES a moment before Albrhi answers NO, so the
fact is there to be kept rather than swallowed -- and keeping it is what lets the message be *marked* instead of quietly restored.
A message shown as though nothing happened is the tweak deciding something on the reader's behalf without saying so, which is the same
objection this project raised about a watch being told it was up to date.

**BOOL recalled = %orig;**

Called once, on its own line, and the answer reused. `if (%orig)` shares its line with a
brace, which this Logos version cannot expand -- check.py caught it here, in code written by
the same hand that added the rule two days ago.

**return NO;**

The message is still here: TikTok received it, then received an instruction to hide it, and
hiding is done by the client. Nothing is fetched back from a server -- what is refused is the
instruction to stop showing what already arrived.

**%group SCITTKeepRecalledSetter**

**The setter, as well as the getter** -- the lesson written down twice already (`-bypassOnesie`, `AWEAwemeACLItem.watermarkType`): code that
reads the ivar directly never passes through a getter hook, while a stored value is true for every reader. This is also the one moment the
message still has its own content: it is read here, kept, and only then is NO stored in place of YES.

**if (![content isKindOfClass:[NSDictionary class]]) return content;**

**The text carries the mark always, and the bubble's colour is added to it** (0.29.1). 0.29.0 made the colour the only mark and the owner's phone
showed no mark at all: the bubble can be drawn from an image or a gradient that a fill colour never reaches, and a mark that depends on a surface nobody
has looked at is a mark that can silently not be there. The text badge is the one that was confirmed on a device (`marked: 1 via key text`).

**NSMutableDictionary \*marked = [NSMutableDictionary dictionaryWithDictionary:content];**


**`text` is the key, confirmed on a device rather than matched by shape** (0.19.x: `marked: 1 via key text`), and a shape rule stays
underneath it as the fallback for a build that renames it: the first key whose own name contains "text", carrying a string. If nothing
matches, **nothing is marked** and the report carries every key there was -- an honest miss that names the fix.


**%group SCITTRecalledBubble**

**The mark is the bubble's colour, and the first thing every redraw does is ask whether this is still the right message.** A cell is reused
(CLAUDE.md 4.5: a recycled cell is never removed from its window), so a tint put on a bubble and never taken off would follow the cell to
the next message it shows. The colour the app had is kept on the cell (`albrhiTintOriginal`) and put back whenever the message in it is not a
recalled one. Two doors, both confirmed on 47.1.0: the app's own colour write (`-p_setBubbleLayerColor`, which also means the colour just
written is the new original) and the bind that fills a reused cell (`-p_configWithCellViewModel:oldCellViewModel:`).

**Not seen on a screen:** a direct message needs an account, which the simulator copy does not have. A custom chat wallpaper draws the
bubble as an image (`bubbleImageView`) and a gradient bubble draws over the shape; those are not tinted.

**if (![visitors isKindOfClass:[NSArray class]] || ![visitors count]) return visitors;**


**Recorded as they arrive, and never merged back into TikTok's own list.**

The reference keeps its cache and hands a combined array back to the app, which is what makes
somebody who has since blocked you still appear in TikTok's own screen. That is not done
here: feeding objects the app did not create back into a list it is about to render is the
same shape of thing that crashed the Watch app -- a view told an item exists and reading
something out of it. Albrhi keeps its own record and shows it on its own screen instead.

The effect a person actually asked for survives that: a visitor seen once is remembered, so a
block afterwards does not erase what was already delivered.


**NSString \*name = [entry respondsToSelector:@selector(nickname)]**

Only a description is kept -- a name and the moment it was seen. Holding TikTok's own
objects would keep them alive past the screen that made them, and a tweak that changes an
app's object lifetimes has stopped being an observer.

**%group SCITTHideOnline**


**Never reported as online.**

Confirmed against this device's own 46.4.0 binary rather than against a reference tweak's list:
four chokepoints on `AWEIMActivityStatusReportManager`, each with its encoding read before a hook
was written. The two `-p_report…` calls are where a status actually leaves the phone; the two
booleans above them are what decides whether it is worth sending. Refusing all four is the
difference between "the report was suppressed once" and "there is nothing to suppress".

This is the same shape as the three privacy switches already here: **a report is withheld from
leaving the device, and the server is never told anything untrue.** Nothing here claims to be
offline; it simply stops announcing.


**%group SCITTNoLoop**


**A video that has finished does not start again — and the first attempt hooked the wrong thing.**

0.19.11 hooked `AWEFeedCellViewController -playerWillLoopPlaying:` and the video kept repeating,
reported immediately. Reading the binary properly showed why: **that selector is an announcement,
not a decision.** Around twenty classes implement it -- caption managers, view-count managers,
danmaku, preload, clear-mode records -- because it is how the player tells everyone it is about
to loop. Refusing one listener's copy of the news changes nothing about the news.

The decision lives on TikTok's playback engine: `TTVideoEnginePlayer`, `TTVideoEngineOwnPlayer`
and `TTVideoEngineSYSAVPlayer` each own `looping` (`B16@0:8`) with `-setLooping:` (`v20@0:8B16`),
and `TTVideoEngineAdapter` carries the setter too.

**Both ends are answered, for the reason this project already wrote down twice** -- once for
`-bypassOnesie` in the YouTube tweak and once for TikTok's own watermark: code that reads an
ivar directly never passes through a getter hook, while a stored value is true for every reader.
So the setter refuses to store YES, and the getter refuses to report it.


**%group SCITTNoLoopMain**


**47.8.0 retired `TTVideoEngineOwnPlayer` and the feed's player became `TTKMainOwnPlayer`** (measured 2026-11-24 by diffing the class
dumps of 47.1.0 and 47.8.0: the old class is gone, the new one carries 491 of its 504 methods and `setLooping:` / `looping` / `setLoop:` with the
same encodings), so every loop setter this feature held was on a class the feed no longer plays through and "do not repeat" quietly did nothing.
`TTVideoEngine` is the engine object both generations drive; it gets the same pair so a rename of the player underneath it costs nothing.


**Class accounts = NSClassFromString(@"AWEUserService");**


**Each of the three decides for itself.** A build missing one of these classes must install
the other two rather than stand down entirely -- a gate narrower than what it guards fails
silently in the direction of doing less, which this project has now written down twice.


**struct { const char \*name; const char \*selector; const char \*encoding; int group; } loops[**


Four engine classes, each asked for itself: a build may carry any subset, and a %hook on a
class that is not there never attaches while a %hook on a method a class does not declare
*adds* one -- which would be inventing an API nobody calls.


**static NSString \*const kSCITTVisitorKey = @"albrhi_tt_visitors";**

Where the visitor log lives. TikTok's own defaults, because this runs inside TikTok and the log
is only ever read there and by Albrhi's own screen inside the same process.

**return 99;**

Raised, not removed: the app asks how many are allowed and something downstream will size a
list from the answer. A number it can hold is a different thing from no answer at all.

**id identifier = [self respondsToSelector:@selector(serverMessageID)]**

Remembered before it is answered away -- by id only: this getter is asked constantly, and reading the content from here would
run the content hook below on every call. The content is taken where the recall is *set* (`-setRecalled:`), once.

**id kept = [[SCITTRecalledStore shared] contentFor:identifier];**

What TikTok left of the message after the recall is not what was said. The content kept when the recall arrived is, so it is handed back
(a copy of TikTok's own dictionary is never written through, and nothing is stored back into it).

**if (recalled) {**

**Both surfaces, because either can be the one that is visible**: the shape layer is the bubble's fill; `bubbleView` is the view that holds it (and the
one VibeTok colours on the build it was written for). What the cell had is kept as a pair and put back together.

**while (log.count > 200) [log removeLastObject];**

Bounded, because a log that grows without limit inside somebody's app is the thing this
project switched off in Albrhi NextUp.

## Features/Feed/SCITTFeedFilters.h



**void SCITTInstallFeedFilters(void);**

Installs the four small answers in this file's group, each only where its class and selectors exist with the encoding they were
written against: suggested accounts, longer comments, closed comments.

## Features/Feed/SCITTFeedFilters.x

**static NSUInteger sciSuggestedRefused = 0, sciLongCommentLifted = 0, sciCommentsOpened = 0**


**Four decisions TikTok takes about what to show, answered where it takes them.**

The idea of each came from a published feature list (ASJTok, unlicensed, read for its list of features only -- it has no source in its
repository); every class and selector below was then read out of 46.4.0's own `MusicallyCore` with tools/objc-classes.py before a line was
written, and each group installs only where the build declares the selector with the encoding it was written against.

Nothing here is a view hidden after the fact: a suggestion is refused at the decision that inserts it, a LIVE item at the model's
construction, a label at the flag that decides it, a length at the getter the input asks.


**%hook AWEFeedContainerViewController**

**The LIVE the eye sees is not the LIVE item in the list.** Dropping a LIVE `AWEAwemeModel` where it is built
(above) removes the video that is a live room, and leaves the other places TikTok puts LIVE: the badge in the
feed's top bar (`AWEFeedContainerViewController`'s `MTLiveEntranceView`, with a left and a right placement) and the
"someone you follow is live" bubble (`AWETopLiveBubbleManager`). Both are decided by a BOOL the app already asks
before it draws anything, so answering NO is the app's own "not now" path rather than a view hidden after.


**if (limit >= 100 && limit < 500) {**

Only a limit of comment size is lifted: a field limited to a handful of characters (a name, a tag) is not a comment box, and the server
would refuse a long one.

## Features/Interface/SCITTKeyboard.x

**@interface UIKBBackdropView : UIView**


**A keyboard that is black, not dark grey, on an OLED screen.**

The system keyboard's backdrop is `UIKBBackdropView`, a private `UIView` subclass that is handed its colour through the ordinary
`-setBackgroundColor:` (`v24@0:8@16`, inherited from `UIView`; a subclass of the app's process sees every keyboard it shows). VibeTok (unlicensed;
architecture only, CLAUDE.md §2) replaces that colour only with one the person chose in its own colour picker, read from a defaults key it shares
with the author's Instagram tweak. Here there is no picker: **when the switch is on and the backdrop is in dark mode, the colour is black**, and
nothing else is touched. Light mode keeps the system's.

**"Dark" is asked three ways, and any one is enough** (0.29.1 -- the owner's phone said the first version did nothing). The first version asked only the
backdrop view's own traits, and a keyboard's backdrop does not always carry the dark style its keys are drawn in: UIKit gives a keyboard its look through
the field's `keyboardAppearance` and private styling, not necessarily through the view's trait collection. VibeTok asks the *current* trait collection
and the phone's own dark mode; so does this now: the view's traits, the trait collection of whoever is calling, and the screen's (the system's setting).

**And the colour is applied when the backdrop arrives in a window as well as when UIKit sets it**, because a colour set while the keyboard was being
built (before the switch was read) is never set again until the keyboard changes.


**static NSMutableArray<NSString \*> \*sciKeyboardShapes = nil;**

**What a keyboard backdrop looks like on a phone, written down.** 0.29.1's own report said `backdrop colours set 10, made black 10` beside a keyboard
that stayed grey on the owner's iOS 16.1: the colour reaches the view and the view is not what is seen. Which layer is, is not knowable from this
machine (the simulator runs iOS 27, where the same code works), so the first few backdrops are described here -- own class, frame, colour, the
classes of its layers and views, its parents and its siblings -- and the next report names the one that is actually drawn.

**static void SCITTKeyboardCover(UIView \*backdrop, BOOL wanted) {**

**The colour was never the thing seen (0.29.3, from 0.29.2's own report).** On iOS 16.1 the keyboard's body is a `UIKBBackdropView` whose layers are
`[UICABackdropLayer (3 filters)]` plus a `_UIVisualEffectBackdropView` subview with a backdrop layer of its own, inside a `UIKBInputBackdropView`, and
the key caps are *not* in that view (its only sibling is itself). A view's `backgroundColor` sits **under** its sublayers, and a backdrop layer paints
the blurred, tinted screen over everything beneath it -- so `-setBackgroundColor:` reached the view ("made black 18") and nothing changed on screen.
The grey is drawn by those filters. What does cover them is a plain black layer placed on top of them, still inside the keyboard's own backdrop so the
keys (a different branch, drawn above it) are untouched. Only the *body* backdrop is covered -- the one whose parent is `UIKBInputBackdropView`;
the 33x46 ones inside `UIKBBlurredKeyView` are the key caps' own backing and are left as before.


**cover = [CALayer layer];**

**A layer, never a subview: in the simulator (iOS 27) this class is a `UIVisualEffectView`, and its `-addSubview:` is forbidden and throws**
-- the first version of this cover did exactly that and ended TikTok at the first keyboard. A sublayer cannot throw there.

## Features/Interface/SCITTProgressBar.x

**@interface AWEFeedPlayerBottomProgressBar : UIView**


Keep the playback progress bar on screen.

TikTok fades its own bar out a moment after a video starts and only restores it while a
finger is on it, so there is normally no way to see how far through a clip you are, or to
tell a six-second loop from a three-minute one before it repeats.

**The class is `AWEFeedPlayerBottomProgressBar`, confirmed present in TikTok 46.4.0's own
binary** -- not taken on trust from NA9, which hooks the same one. Its Logos symbols name
`layoutSubviews`, `setAlpha:` and `setHidden:`, and those two setters are the whole
technique: the bar is never removed, only faded and hidden, so answering them is enough
and nothing has to be drawn or positioned.

**This answers the question rather than fighting the view** -- the same shape as this
project's successful hooks, and the opposite of what cost the download button seven
releases. No subview is added, no frame is owned, nothing competes with TikTok's own
layout. If a future build renames the class the hook never attaches and the bar behaves
exactly as it does without the tweak.

`%orig` is called in both cases rather than the property being set directly, so TikTok's
own state stays consistent and only the value that lands is overridden. Skipping through
would leave the app believing it had hidden something the user can still see, which is how
a visibility hook turns into a scrubbing bug.


**if (!SCIPrefEnabled(SCIPrefProgressBar)) {**

Written out rather than as `{ %orig; return; }` on one line: Logos expands %orig with
#line directives and it has to sit alone inside a full block, which check.py's rule 4
exists to catch.

**%orig(alpha <= 0.01 ? 1.0 : alpha);**

Only the fade to nothing is refused. A partial alpha is TikTok animating the bar in or
out, and overriding those would make it flicker at full strength through every
transition -- worse to look at than the fade this exists to stop.

## Features/Lock/SCITTAppLock.m

**static BOOL sciUnlocked = NO, sciAsking = NO, sciInstalled = NO;**


**A question asked when TikTok comes back to the screen.** Face ID, Touch ID or the passcode.

No TikTok class is involved: the app leaving and returning is announced by the system, so a build of TikTok that
renames everything still has the lock. The cover is raised while the app is resigning -- the app switcher's card is
photographed then, so a cover added afterwards would show in the app and not in the card.

Passcode is accepted, not only biometry: a phone whose owner has Face ID switched off must not be locked out of an
app on their own device by this. A device that can evaluate neither is let through, and the report says so. A
refusal keeps the cover and nothing else: closing TikTok because a check failed would be deciding something
nobody asked for.

## Features/Media/SCITTMedia.h



**@property (nonatomic, copy) NSArray<NSURL \*> \*candidates;**

Every http(s) link the resolver found, in the order the chains produced them. One chain resolving is not the same as it resolving the video
(a link once produced an audio-only file), so the downloader tries them in turn and keeps the first file that carries a video track.

**@property (nonatomic, copy) NSArray<NSString \*> \*candidateOrigins;**

Which accessor each entry of `candidates` came from, in the same order. The downloader prefers a clean copy over a watermarked one by it
(`downloadURL` is the watermarked save copy and usually the largest file, so size alone stamps a watermark on every download).

**@property (nonatomic, copy) NSArray<NSArray<NSURL \*> \*> \*photoVariants;**

Every link each picture is offered under, in preference order, one inner array per picture: a variant can be unreadable on this phone (a VVC
still, which iOS cannot decode) while the picture is fine.

**@property (nonatomic, copy, nullable) NSDate \*posted;**

When the video was published (`AWEAwemeModel.createTime`), or nil. Kept on the item: the model is walked once, where it is held, and a label
that reached back for it on every layout pass is the shape of thing that crashed this app once.

**+ (nullable SCITTMediaItem \*)settledItemForModel:(id)model;**

The item for the video a view is showing, resolved when that video is shown and not before: one walk straight away, another after 0.4 s while
nothing came out, and up to two more while the gears are still arriving, never one per layout pass. Main thread.

## Features/Media/SCITTMedia.m

**+ (SCITTMediaItem \*)settledItemForModel:(id)model {**

A video is resolved when it is *shown*, not when its data arrives: at most once straight away, again after 0.4 s while nothing came out
(the app fills a model in after handing it over), and twice more, 2 s apart, while its gears are still arriving. Never once per layout pass.
A tap resolves afresh (`+captureSettledModel:`). (Before 0.32.0 every model the feed parsed was walked the moment it existed.)


**- (NSArray<NSURL \*> \*)photoURLs {**

The first link of each picture — what a caller wants when it only needs to count them or index
into them. Derived, never stored, so it cannot disagree with the variants it comes from.

**SCITTCapturePostedDate(model);**

The date, stats and id are set here, where the model is, once and before any branch: a pending value written on one path and read on
several is either missing or stale.

**@try {**

Only ever called for a model the app has finished building and is showing (the feed cell's button), never from its `-init`: the same walk
there crashed the app in 0.12.0.

**static NSMutableDictionary<NSString \*, NSNumber \*> \*sciResolveStamp = nil;**

When each video was last resolved and how many times, by its own id (or by address for a model with none). Main thread only: every caller is
a layout pass, a bind or a tap. Bounded: past 120 entries both are dropped, which costs one more resolution per video on screen.

## Features/Media/SCITTMediaInternal.h

**file header**


 SCITTMediaInternal.h
 Albrhi for TikTok

 What the files of Features/Media share. Nothing outside this folder imports it.

   SCITTMedia.m         the item, and resolving a video when it is shown
   SCITTMediaLinks.m    the links of a video: the gear ladder and the model's own chains
   SCITTMediaPhotos.m   the pictures of a photo post
   SCITTMediaStore.m    items built from what was resolved, and the list of recent ones
   SCITTMediaProbe.m    counters and the accessor dumps of the Status report

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.

## Features/Media/SCITTMediaLinks.m

**if ([value isKindOfClass:[NSArray class]]) {**

A list of URLs/strings (several candidate chains from the live property dump
end in one, e.g. -URLList) -- the first entry is the same choice this project's
other "several plausible sources" pickers make elsewhere.

**static NSString \*sciGearLadder = nil;**

The highest-bitrate variant TikTok offers for this video, or nil. A chain of named accessors cannot answer this: `bitrateModels` is a list
of alternatives and the right one is chosen by comparing them (taking `firstObject` yielded the SD copy as often as not). Each entry has
`-bitrate`, `-gearName`, `-qualityType` and its own `-playAddr`. Only ever called for a settled model (`+captureSettledModel:`).

**for (NSString \*name in @[@"__playBSModel", @"__playBSModelV2", @"awe_playBSModel",**

The playback ladder first: `__playBSModel` and its siblings are the player's own models, and carry the same gear names at about four times
the bitrate of `bitrateModels` (`adapt_lower_720_1`: 1,512,265 against 373,349), so downloads had been taking a reduced copy of the right
gear. They are methods, not declared properties, so each is asked behind `-respondsToSelector:` and accepted only if it looks like a gear
list (an array whose members answer `playAddr`).

**long long fps = SCITTIntegerOf(entry, @"fps");**

Deduplicated by what the gear is, not by object identity (the three lists are identical objects apart). Frame rate and codec go
beside the bitrate because neither the gear name nor the byte count says whether a clip is 30 or 60 fps; both are declared integer
properties on `AWEVideoBSModel`, read through their own encoding.

**NSArray<NSArray<NSString \*> \*> \*chains = @[**

The aweme model's own chains, for a video whose `-video` is not populated yet when it is first shown: asked again by `+settledItemForModel:`
once the app has filled the model in. Confirmed against TikTok's own metadata (`MusicallyCore`), not a reference tweak's list, whose
`bestURLtoDownload`, `bitratePlayURL` and `downloadHDVideo:` are not in this build. `URLList` and `playURIString` are left out on purpose:
the first is the *sound's* list (every "success" was an audio-only file), the second answers a non-http(s) identifier.
Order of preference: `bitrateModels` (the HD ladder, read separately), `downloadNoWatermarkURL`, `downloadURL`, `h264DownloadURL`,
`playURL` (the streaming copy).


**static id SCITTTry(id obj, NSString \*name, NSString \*\*outFailure) {**

Sends `name` to `obj` if it answers, guarded the same way every step in this file
already is. `outFailure` is set to why it did not, only when it did not.

**BOOL SCITTURLLooksDownloadable(NSURL \*url) {**

A usable download link: http(s), and never the music (a `.mp3` or a `-music-` host got in as a candidate once and made the report lie about
what was resolved). `NSURL URLWithString:` happily builds a URL out of an internal identifier that is not fetchable.

**static long long SCITTIntegerOf(id entry, NSString \*name) {**

A declared integer property, read through the cast its own type encoding names. The type is asked of the runtime, never assumed: reading a
property through the wrong cast crashed the app in 0.12.0. An encoding not recognised answers 0, which costs a line in a report and never a process.

**static NSString \*sciGearLadder = nil;**

Every gear the last settled video offered, as text, with the chosen one marked: the report then says what was available, not just what
was taken ("the picker chose wrong" against "there was nothing better").

**NSMutableArray \*list = [NSMutableArray array];**

`bitrateModels`, `SDRBitrateModels` and `HDRBitrateModels` are gathered into one ladder: a gear missing from one list is not a gear the
app does not have. The winner's list is named in the report.

**NSMutableArray<NSURL \*> \*found = [NSMutableArray array];**

Every chain is run, not just up to the first that answers: one resolving is not the same as it resolving the video (`originURLList`
once answered reliably and every file it produced was audio only). The downloader gets all of them and the file picks the winner.

**NSArray<NSURL \*> \*SCITTAllLinksForVideoModel(id videoModel, NSString \*\*outVia,**

Every link this video model can offer. Nothing is preferred here: the ladder holds only the gears TikTok is streaming (one video had five,
the next exactly `comet_lowest_540_1`), so preferring it over `downloadNoWatermarkURL` would take the worse file. The downloader measures them.

**NSMutableArray<NSString \*> \*origins = [NSMutableArray array];**

Which accessor each link came from, kept beside it: size alone cannot tell a watermarked copy from a clean one (`downloadURL` is the
watermarked save copy and usually the largest file).

## Features/Media/SCITTMediaPhotos.m

**static NSUInteger sciPhotoIndex = NSNotFound;**

Every picture of a photo post, in order, or nil for an ordinary video. The pictures are on the aweme model (`photoAlbum`/`imagePostInfo`),
not on the video model, and a post is six or eight pictures, so all are collected and the caller saves the lot. Every step is asked
with `-respondsToSelector:`: an accessor list says a name exists somewhere, never on what.
The index the photo album is showing, recorded alongside the URLs it resolved.

**static NSArray<NSURL \*> \*SCITTRewrittenPictureURLs(NSURL \*url) {**

The same picture asked for in a format the phone can read, by rewriting the CDN's own template (everything after `~` in a ByteDance image
URL is a processing template the server applies on the way out). A guess: these sit after every link the model offered, are decoded before
they are offered to Photos, and are named in the report when they are what worked. Same host, same object, so no privacy cost.

**for (NSString \*inner in @[@"originPhotoURL", @"photoRankedURLModels", @"dynamicImageURL",**

The accessors of the two element classes, in preference order. `AWEPhotoAlbumPhoto` (from `photoAlbum.photos`) offers the picture at
several qualities, `originPhotoURL` being the one as posted; `AWEImageModel` (from `-images`) names its URL models by appearance.
Every clean copy comes before any watermarked one (the saver walks the list until something decodes, so the order is the decision: a
post whose original is an undecodable VVIC used to fall through to the watermarked copy, which cannot be undone). A thumbnail is small
but usable, so it still beats a watermark. `photoRankedURLModels` is an array of URL models, TikTok's own ranking, second after the original.


**static NSString \*sciPhotoHolder = nil;**

The photo chain, recorded as it is walked, so the report describes the walk that happened: a post that saves one picture of several loses
the others at exactly one of these steps.

**static NSMutableArray<NSArray<NSString \*> \*> \*sciPhotoOrigins = nil;**

Which accessor produced each link, one inner array per picture, built in the same pass as the
links themselves.

**static NSArray<NSURL \*> \*SCITTVVICReplacementURLs(id urlModel) {**

The links this URL model gives when asked for something other than VVIC, through the app's own `needReplaceVVICFormat` flag. The flag is
restored before returning: the model is TikTok's and drives what the app requests for its own display.

**for (NSString \*wrapper in @[@"imagePostInfo", @"photoAlbum"]) {**

`AWEAwemeModel` answers `-images` itself and has no `imagePostInfo` in 47.x; the wrappers are asked first because a build that has one
puts the list inside it.

**sciPhotoIndex = NSNotFound;**

A photo post here is an `AWEPhotoAlbumModel` reached through `-photoAlbum` whose list is `photos` (`images` is the other container's name).
`currentIndex` is read beside the list it indexes into, so the two cannot describe different posts.

**NSArray \*models = [resolved isKindOfClass:[NSArray class]] ? resolved : @[resolved];**

One accessor answers with a list; the rest answer with a single model. Both are
walked the same way below rather than branching twice.

**for (NSString \*name in @[@"originURLList", @"URLList", @"urlList"]) {**

`URLList` with that casing is what AWEURLModel declares; the lowercase spelling is
kept only because a different build might use it, and it costs one failed question.

**for (NSURL \*replaced in SCITTVVICReplacementURLs(model)) {**

TikTok's own answer to the unreadable format: `AWEURLModel.needReplaceVVICFormat` (`B16@0:8`, setter `v20@0:8B16`), the app's flag for
"hand me this picture in something other than VVIC". Set, read and put back (the object is TikTok's and decides its own requests from it).

**sciPhotoHolder = chainHolder;**

Committed only on success: these are written by every model the resolver walks, nearly all of them videos with no album, and a record
built from several calls described nothing that happened.

**continue;**

An encoding this does not recognise loses rather than being guessed at, the same rule
the bitrate read follows.

## Features/Media/SCITTMediaProbe.m

**if (!sciResolveSuccesses && sciLastAttemptState) {**

The last attempt's own detail is kept, but only after the counts, and only when
nothing has ever succeeded -- once one chain works, two hundred lines about
models that were merely asked too early say nothing worth the space.

**Class walk = cls;**

The accessor may sit on a superclass rather than on the named class itself --
TikTok's own hierarchy is not something this project has a class dump of, so a
few levels up are read too rather than assuming it is declared exactly here.


**NSUInteger sciResolveSuccesses = 0;**

Successes and the winning chain are kept apart from the last attempt: the last attempt is nearly always a model asked too early, and a
report built on it read "every chain failed" while the button was visibly working.

**NSMutableString \*out = [NSMutableString stringWithFormat:@"%lu resolved of %lu tried",**

Successes first and prominently -- see the note beside sciResolveSuccesses for
why the last attempt's own text alone was actively misleading.

## Features/Media/SCITTMediaStore.m

**NSURL \*SCITTAudioURLFromModel(id model) {**

A photo post: its own entry, holding every picture. Not folded into `SCITTAddResolvedList`, which treats its array as alternative links to
one file (a six-picture post would save one picture and record a success).

The post's own sound: `AWEAwemeModel.music.playURL`, then `addedSoundMusicInfo` (a sound added after the fact, which the app plays when present).

**sciPendingItemID = nil;**

**Which video this capture is about, for every route** (it used to be set on the video route only, so a photo post's item could
not be told from its neighbours'). `+itemForModel:` finds the item by this, and a date label must never be read from "whatever
was captured last": the feed captures the videos around the visible one too.


**static NSObject \*SCITTRecentLock(void) {**

`sciRecent` is read and written from the main thread, the download's background queues and the diagnostics; one lock around each touch (never
around a call into TikTok, which could wait on the main thread while the main thread waits here).

**static NSArray<NSString \*> \*sciPendingOrigins = nil;**

Counted separately: "no date appeared" was true for four different reasons and one number could not say which.
Which accessor produced each of the links about to be recorded.

**SCITTMediaItem \*item = [[SCITTMediaItem alloc] init];**

Same video seen twice -- a recycled cell rebound, a scroll back up -- moves
to the front rather than duplicating.

**static void SCITTCaptureStats(id model) {**

The video's region as a flag, from `-region` (confirmed on 46.4.0). Never throws a missing selector. (The like count that used to be read
beside it was removed on the owner's word: nothing here reads `-statistics` any more.)

**item.posted = sciPendingPosted;**

The same pending date and stats as `SCITTAddResolvedList`: a photo post does not go through that function (a list of pictures and a list of
alternative links to one file mean different things), and a value set in one place and consumed in two is only right when both consume it.

## Features/Messages/SCITTMessages.x

**@interface TIMInputStatusManager : NSObject**


**Three direct-message switches, from VibeTok's table and re-measured against TikTok 47.1.0's own class metadata.** VibeTok is unlicensed and
is read for architecture only (CLAUDE.md §2): what was taken is the list of places to look. The owner allowed copying; a licence is the
author's to give, so nothing was copied and every body below is written here.

  TIMInputStatusManager          -sendInputStatusWithConversationID:inputStatus:   v28@0:8@16i24
  AWEIMMessageDeletionComponent  -deleteMessageForMe:                                v24@0:8@16
  AWEIMMessageDeletionComponent  -recallMessageForEveryone:                          v24@0:8@16
  AWEIMMessageDataController     -undoDeleteMessage:completion:                     v32@0:8@16@?24

**A different door from the reference's, on purpose.** VibeTok asks before `AWEIMMessageDataController -recallMessage:completion:`, a data-layer
call (a caller scan of 47.1.0 shows it reached from `-deleteMessageForMe:` among others). The two methods of the *component* are what a tap on
"Delete for me" and on "Unsend" run, so the question is asked where the person acted and cannot be put by anything that is not a tap.


**static void SCITTOfferUndo(id component, id argument) {**

After a message was deleted for the person, offers to take it back through TikTok's own `-undoDeleteMessage:completion:` -- the call TikTok
itself reaches from this component. **Whether TikTok restores a message it just deleted for me is not known from this machine** (no account in
the simulator copy): the sheet says "asked", never "restored", and the report counts offers and taps.

**Class messageClass = NSClassFromString(@"AWEIMMessage");**

**What `-undoDeleteMessage:completion:` is handed must be an `AWEIMMessage`, and the argument of the component's method is not known to be
one** (it is typed `id`, and an object of another class sent into the data controller is a crash, not a refusal). Taken as is when it is
one, else through the two accessors a cell view model declares for its message (`-message`, `-getUnderlyingMessage`, both `@16@0:8`);
anything else offers nothing and is counted.


**static void SCITTAskBeforeDelete(NSString \*titleKey, id message, BOOL unsend, void (^proce**

Asks, and calls `proceed` on yes. **When there is nowhere to ask, the action happens** -- a confirmation that cannot be presented must not become
a silent refusal (the same rule as the like and follow questions): the tap the person made is the best answer left.

## Features/Messages/SCITTReadAlert.x

**@interface AWEIMMessageConversation : NSObject**


**"Somebody read what you sent."**

TikTok keeps, per conversation, where each other person has read up to (`AWEIMMessageConversation -uidParticipantReadIndexDict`, a dictionary of
user id to read position) and says so when it changes (`-p_notifyParticipantReadIndexDidUpdate`, `v16@0:8`) -- both confirmed in 46.4.0's own
binary. This compares each person's position with the one it held last time and tells you when somebody's moved *forward*.

**The first look at a conversation is a baseline and says nothing.** The same notification fires when a chat is loaded and when old state is
replayed; an alert for each of those would be a banner every time an old chat opened. Only a position that rises after it was first seen counts.

**The dictionary is read from its ivar, not through its getter.** The getter has a dispatch queue beside it (`_uidParticipantReadIndexQueue`);
if this notification is delivered from inside that queue, a getter that synchronises on it would wait for itself. An ivar read waits for
nothing. The comparison itself then runs on the main queue, away from whoever called.

Your own position is left out (`-currentUserID`): reading a chat moves yours, and that is not news.

## Features/Messages/SCITTRecalledStore.h

**@interface SCITTRecalledStore : NSObject**


**Why this is a file and not a set in memory.** Until 0.29.0 the ids of recalled messages lived in an in-memory set, so a message
stayed visible *for that launch*: the next one loaded it from TikTok's own store as recalled again, with whatever TikTok left of its
content, and the mark on it was gone with the set. VibeTok keeps a plist keyed by the message's server id and hands the stored content
back; this does the same, written from scratch, and adds what that one lacks: a ceiling, a debounce and atomic writes.

One entry is `{date, content}` under the message's `serverMessageID`. `content` is whatever TikTok's content dictionary held at the moment
of the recall **if it can be stored as a property list and is under 16 KB**; otherwise the id is still kept (the message is still
*marked*) and the content is simply not. The newest `limit` entries are kept; a log that grows without limit inside somebody's app is
the thing this project switched off in NextUp.

Pure Foundation and no TikTok class, so it has a host test (`tests/host`).


**- (BOOL)track:(nullable id)serverMessageID content:(nullable id)content;**

Remembers a message. A nil or empty `content` never replaces content already kept for the same id. Returns YES when the id was new.
Cheap for an id already known: the recall getter calls this on every read.

## Features/Privacy/SCITTPrivacy.h



**void SCITTInstallPrivacy(void);**

Hooks every confirmed report-to-server point, each guarded by its own class check.
Safe to call unconditionally.

## Features/Privacy/SCITTPrivacy.x

**@interface TTKStoryNetworkService : NSObject**


Three confirmed points where the app tells TikTok's own servers what was seen,
cross-validated between NA9 For TikTok and VibeTok -- both independently hook the
same three selectors, which is the same "two references agree" bar the rest of
this project holds a finding to before hooking it.

  TTKStoryNetworkService +reportStoryViewedWithStoryID:uid:… a story was opened
  AWEIMMessageReadComponent -p_markReadSyncToServerWithMessage:
                                                      a DM was read
  TTKProfileViewsVisitor -reportProfileView /
                         -p_shouldReportProfileView   a profile was visited

The message case is the one worth being careful about: TikTok keeps a *local*
mark-as-read selector, `-p_markMessageAsReadLocally:`, entirely separate from the
one that syncs it outward. Only the sync method is hooked here, left untouched
otherwise, so the conversation's own unread badge still clears normally on this
device -- the same distinction Instagram's own story-seen feature draws between a
local record and the receipt built from it.


**%group PrivacyStory**


**The story report is a class method of the network service, and it was hooked on the wrong class for
as long as this file existed.** `TTKStoryMarkReadService` is a Swift class: the runtime sees `-init`,
`-initWithContext:`, `-readItemIDs` and `-setReadItemIDs:` and nothing else, so a hook on `-markAsRead:`
*added* a method nobody sends, in 46.4.0 and in 47.1.0 alike -- "installed" in the log and silent in the
app. What actually goes to the server is `+[TTKStoryNetworkService reportStoryViewedWithStoryID:uid:completion:]`
and its `unlocked:` sibling (both declared, class methods, encodings read from the dumps). The local mark
that greys a story's ring (`-[TTKStoryManager markStoryReaded:]`) is a different selector and is left alone,
so the story still looks watched on this phone. The completion is not called: nothing was sent, and TikTok's
own in-flight set keeps the id for the session, which only stops it asking twice.


**- (void)visit:(id)profile {**

Two more of this same class's own selectors, found in the same NA9/VibeTok symbol
tables the three above came from and confirmed present in TikTok 46.4.0's own
binary the same way -- -visit: is the entry point both references hook alongside
-reportProfileView, and this gate answers a second, separate "has this already been
reported" question the other two do not. (47.1.0 added a report cooldown beside them,
`-p_hitReportCooldown`; every path to it goes through these four.)

## Features/Profile/SCITTAvatarSave.h



**void SCITTInstallAvatarSave(void);**

A Save button on the screen TikTok opens when somebody taps a profile picture. Installed only where `TTKEnlargeAvatarViewController`
declares `-configWithUserModel:` and `-viewDidAppear:` with the encodings it was written against.

## Features/Profile/SCITTAvatarSave.x

**@interface TTKEnlargeAvatarViewController : UIViewController**


**A Save button on the enlarged profile picture.**

`TTKEnlargeAvatarViewController` is the screen TikTok opens for a tapped avatar. It is handed an `AWEUserModel` by
`-configWithUserModel:` (`v24@0:8@16`), and the model carries the picture in four sizes, each an `AWEURLModel` with a `-URLList`:
`avatarLarger`, `avatar300`, `avatarMedium`, `avatarThumb` (all `@16@0:8` on `AWEUserModel` in 47.1.0). The links go to the same
saver the photo posts use, as **one picture offered several ways**, largest first -- that saver takes the first link whose bytes
actually decode and says which one it was.

The button is a view this code adds once per screen; nothing of TikTok's is moved or replaced. **Not run on a device.**


**[NSLayoutConstraint activateConstraints:@[**

Four-edge reasoning does not apply to a small control; centred and a fixed distance above the safe area is what is
true on every size of phone and in either layout direction.

## Features/Profile/SCITTExactCounts.x

**@interface TTKProfileExternalUserRelationInfoFollowerComponent : NSObject**


**The exact number, from TikTok's own getter on the component that draws it -- not from a model reached around it.**

VibeTok (unlicensed; architecture only, CLAUDE.md §2) reads `context.currentPageUser.followerCount` and rewrites the label after `-updateUI`.
47.1.0's metadata shows the component answers the question itself, so this asks the component:

  TTKProfileExternalUserRelationInfoFollowerComponent  -getFollowerCount        q16@0:8
                                                       -p_shouldShowFollowerCount B16@0:8   -countLabel @16@0:8   -updateUI v16@0:8
  TTKProfileExternalUserRelationInfoLikeComponent      -p_getLikeCount           q16@0:8
                                                       -p_shouldShowLikeCount     B16@0:8   -countLabel @16@0:8   -updateUI v16@0:8

**When it writes, and when it does not -- the rule that makes this right for any account:**
  * only after TikTok's own `-updateUI` has run, so everything TikTok decided (private counts, a loading state, a hidden list) is already on
    the label;
  * only when TikTok's own gate (`p_shouldShow…Count`) says the count is shown. A profile that hides its likes, a private follower list: the
    gate answers NO and the label is left exactly as TikTok drew it;
  * only for a count above zero. Zero is also what a getter answers before the data has arrived, and "0" is what TikTok draws for a real zero
    anyway, so writing it could only ever replace a right answer with a wrong one;
  * the number is a `long long` from the component, grouped in thousands with a comma and Latin digits whatever the phone's language. Below a
    thousand it equals what TikTok drew, so nothing visibly changes.

**What this does not cover, and the report says which layout appeared.** TikTok has a second profile layout built from
`TTKProfileUserRelationInfoComponent` and one `TTKProfileUserRelationInfoItemComponent` per number (`socialStatisticFormatWithType:enterFrom:`,
`p_isInPersonalPageOptimize`). Which layout an account sees is TikTok's experiment, not a setting. It is not rewritten here (its count is
not exposed by a getter), and a hook that only *counts* its `-updateUI` calls is installed so that a report names it: "the other layout drawn N
times" is the signal that a person is seeing abbreviated numbers this switch cannot reach.

**Not seen on a screen**: the simulator copy has no account, and a guest's profile header arrives empty.

## Features/Profile/SCITTProfileBackground.h

**void SCITTInstallProfileBackground(void);**

Opens TikTok's own profile-background editor, which is in the binary and shipped switched off.

Two small things, each installed only where the build declares the class and selector with the expected type
encoding: the experiment flag that says this device is in the test group, and a stand-in for the profile's
background component while the editor looks for it. Nothing here draws, uploads or stores a background.

## Features/Profile/SCITTProfileBackground.x

**@interface TTKProfileBaseComponentModel : NSObject**


**The profile-background editor is already in TikTok; the app keeps it behind a server-side experiment.**

A small unlicensed tweak (`ProfileBanner`, by Nasser | NoTimeToChill) showed the idea -- four hooks, no code
carried over: this file was written from what TikTok 47.1.0's own binary says, read with
tools/objc-classes.py, a caller scan and `strings`, and the reference's table was only the list of places to look.

What the binary says:

  * The feature is complete -- `TTKProfileBackgroundService`, a coordinator, crop, photo and video preview,
    an education tooltip, an edit request and result -- and `TIKTOKProfileEditMainViewController` carries the
    buttons and the cover view (`p_didTapProfileBackgroundChangeButton`, `p_runProfileBackgroundFlowWithBgInfo:
    sourceView:`, ivars `_hasProfileBackgroundComponent`, `_hasProfileBackground`, `_profileBackgroundInfo`).
  * Whether it is offered is decided by the server. `+[TTKABTest profileBgInAllowList]` and
    `+profileBgEnableConsumptionGroup` (both `q16@0:8`) are read by one caller only,
    `-[TTKProfileComponentDataController getRequestParamsWithParams:isCurrentUser:]`: **they are sent to
    TikTok as parameters of the profile request**, which is what makes the answer the server's and not a local
    switch. Forcing the first to 1 is telling TikTok this device is on the allow list.
  * The editor shows the background controls when `p_resolveProfileBackgroundSnapshot` finds a
    `TTKProfileComponentResponseModel -profileBackground` (a `TTKProfileBaseComponentModel`, whose only field is
    the `bizData` dictionary) in the profile response. When the server did not send one, nothing appears.

So there are two hooks, and **each is a cost somebody should know about**:

  1. The allow-list answer is sent to TikTok. That is something untrue about the device, the same kind of
     thing the region choice is, and the row says so. It is off until somebody turns it on.
  2. While -p_resolveProfileBackgroundSnapshot runs on this thread, and only then, a response with no background
     component answers with an empty one, so the editor's controls exist. If TikTok's servers refuse the upload
     for this account the editor will say so itself; nothing here pretends otherwise.

**Not run on a device.** Every class and encoding below was read from 47.1.0; whether the server accepts the
change for a given account is not something this machine can answer.


**static _Thread_local NSUInteger sciPBGEditorDepth = 0;**

How many editor snapshot resolves are on this thread's stack. Thread-local: a background load of somebody else's
profile must never be handed a stand-in because the editor happens to be resolving on the main thread.

**if (SCITTPBGHas(NSClassFromString(@"TTKABTest"), YES, "profileBgInAllowList", "q16@0:8")) **

The three decide separately: a build without one class must not cost the other two. Class methods are read from the
metaclass, and a hook on a selector the class does not declare would *add* it, so each waits for its encoding.

## Features/Region/SCITTRegion.x

**static NSUInteger sciRegionAnswered = 0;**


**Which country TikTok believes the phone is in -- chosen by the person, never by default.**

The reference this was read from (BHTikTok's family) ships the switch on and a country picked for the person, to
get recommendations from somewhere else. Here nothing is rewritten until somebody picks a country, the row says
what it does, and picking the real one again puts every answer back: **only getters are answered**, so nothing
TikTok stored is ever overwritten with a country the phone is not in (a hook on a setter would leave the lie in
TikTok's own cache after the switch went off).

What it costs, stated where it is chosen: TikTok is told something untrue about the device. That can change what
the app offers, and an account that is moved between regions can be asked to verify itself. It is a choice, not a
repair.

Every class below was read from 46.4.0's MusicallyCore with tools/objc-classes.py before a hook was written
(`TTKPassportAppStoreRegionModel`, which the reference hooks, is NOT in that binary and is left out).

## Features/Region/SCITTRegionTable.h



**NSArray<NSDictionary<NSString \*, NSString \*> \*> \*SCITTRegionTable(void);**

The countries a person may tell TikTok they are in. Each entry: `code` (ISO 3166 alpha-2, upper case), `en`, `ar`, `mcc`, `mnc`
(a real operator of that country, because TikTok reads the pair as a carrier and a made-up one is a tell).

## Features/Region/SCITTRegionTable.m

**NSArray<NSDictionary<NSString \*, NSString \*> \*> \*SCITTRegionTable(void) {**


Written for this tweak from public country and operator codes (ITU E.212), not taken from any
reference tweak's list. One operator per country, chosen because it is a large national one --
the pair is read by TikTok as a carrier, so it has to be a carrier that exists. **Best effort:**
nothing here was checked against a live network, and an operator's own code can change.

## Features/Search/SCITTSearchHistory.x

**static NSString \*sciSearchState = nil;**


**Hiding the search history is not forbidding it, and not erasing it.**

The history keeps being written exactly as before -- turning the switch off brings back everything, including what was searched while
it was on. What changes is what the *readers* are told: `TTKSearchHistoryManager`'s public `fetch…` family and the shop search's
`TTKECSearchHistoryManager -getHistoryKeywords…` answer an empty array, so the search page draws no history and the suggestion
request (`AWESearchSugManager +addHistoryWords:historyTimers:toParams:`, `TTKECSearchSugViewModel -addHistoryWords:toParams:`) is
sent without the person's past queries in it.

**The write path was kept out of it on purpose.** The manager's own `p_…` methods (`p_fetchHistoriesInfoWithKey:filterType:`,
`p_historyListFromFileForKey:filterType:`) are what saving and deleting read, and they are not hooked: an empty answer there would let
a save overwrite the stored list with one entry. The public family is what the callers outside the manager use
(`AWESearchViewController -searchBarTextFieldTouchDown:`, `AWESearchSugViewController`, `TTKECSearchEntryAdapterCache`,
`AWEHotSearchManager`, `TTKGeneralSearchPlaceholderViewController -p_lynxHistoryWords`), measured with `callers.py` on 47.4.0.

The answer is an empty **mutable** array: a caller that appends to what it was handed must not meet an immutable one.

Not hidden: the history of the messages search (`AWEIMSearchHistoryDataManager`), the profile search
(`TTKProfileSearchHistoryManager`) and the inbox search (`TTKInboxSearchHistoryDataManager`). Their getters (`historys`,
`historyModels`, `userRecords`) are also what their own `saveHistory:` merges into, so an empty answer would erase on the next save.

Not run on a device.


**static const struct { const char \*selector; const char \*encoding; } kReads[] = {**

Fifteen reads on one class, declared together or not at all: a half-installed set would hide the history on one surface and not on
the next, which reads as a switch that works sometimes.

## Features/Speed/SCITTSpeed.x

**static NSUInteger sciSpeedSet = 0, sciSpeedTo = 0, sciSpeedChange = 0;**


**A video plays at the speed the person chose, unless TikTok asked for another on purpose.**

`TTKMediaSpeedControlService` is the one object that holds a video's rate. Three of its calls carry a rate in:
`-setPlaybackRate:`, `-changeToSpeed:` and `-changeSpeed:logExtraDict:`. When any of them is handed 1.0 -- TikTok
asking for normal -- the chosen rate goes in instead; every other rate passes untouched, so TikTok's own
hold-to-speed-up still works and still lets go back to the chosen speed. Mapping is idempotent (a chosen rate is
never 1.0), which is why answering all three cannot compound.

Confirmed on 46.4.0 with tools/objc-classes.py: `v24@0:8d16`, `v24@0:8d16`, `v32@0:8d16@24`. **Not confirmed on a
device**: which of the three actually moves the player is not read from the binary, so the report says how often each
one was asked.

## Features/Storage/SCITTCache.h



**void SCITTInstallCache(void);**

Reads the "clean at launch" choice and, when it asks for it, starts one cleaning pass in the background.
Call once, from the constructor, after the per-app gate.

## Features/Storage/SCITTCache.m

**NSNotificationName const SCITTCacheDidChange = @"AlbrhiTTCacheDidChange";**


**What a cache clean should and should not do, written from what NA9 for TikTok does and from where it goes wrong.**

NA9 (closed, unlicensed; its binary was read with REA on 2026-10-29, nothing copied) has a switch "Clear cache at startup" and a button
"Clear cache". The read, in what it actually does:

  * The switch's constructor runs when the dylib loads -- before TikTok's own code -- and, when `na9_autoclear_cache` is on, dispatches
    `+[TTKHelperTools clearCache:NO]` to a global queue. **On a background thread, concurrently with TikTok starting up.**
  * `+cachePaths` is three folders: `Library/Caches`, `Library/Application Support/gurd_cache` and `tmp`.
  * `clearCache:` lists each folder and removes every entry in it (`contentsOfDirectoryAtPath:`, `removeItemAtPath:`). With the flag NO
    (the launch pass) it skips the folder named `gurd_cache`; with YES (the button) it does not.

Three things this file does differently, each for a reason:

  1. **It does not delete in place.** Removing a gigabyte of small files takes seconds, and every file TikTok reaches for in that time is
     a race. Each top-level entry is *renamed* into one trash folder inside `tmp` (instant, on the same volume) and the trash is emptied
     afterwards, on a utility queue. A rename is also what makes a pass that dies half-way harmless: the next one empties what is left.
  2. **It leaves alone what was written after it began.** The launch pass skips an entry modified since the process started; the button
     skips one written in the last twenty seconds. Whatever TikTok is writing *now* is not "cache that has been sitting there".
  3. **It can wait until the cache is worth cleaning.** A cleaning at every launch also throws away the videos TikTok has just preloaded
     for the first swipes, so the first scrolls of every session are slower and use the mobile network again. "Only when over N MB" keeps
     what the cache is for and still ends the growth that fills a phone.

`gurd_cache` is not touched at all: what it holds is not known from here, and a folder somebody else owns is not cleaned on a guess.
Its size is in the report so that the next decision is made on a number.

**Not run on a device.**


**static unsigned long long SCITTSweep(NSDate \*cutoff, NSUInteger \*outEntries) {**

One pass: renames every top-level entry of `Library/Caches` and `tmp` that was not modified after `cutoff` into the trash, then empties it.
Returns the bytes moved. Runs on the cache queue.

## Localization/SCILocalize.h



**NSString \*SCILocalized(NSString \*key);**

The string for `key` in the device's language, English otherwise, or the key itself
if nothing else answers -- so a missing translation is visible instead of blank.

## Localization/SCILocalize.m

**static NSDictionary \*_enTable = nil;**


Every user-facing string, in both languages.

The two tables must hold the same keys; tools/check.py fails the build if they drift, if
a key is used but never defined, or if a stray quote inside a value leaves Objective-C
reading prose as code.


**@"recalled_badge": @"🗑 taken back · ",**

The settings screen's own sections, named by what a person came here to change
rather than by which part of the code owns them.

## Prefs.h

**#define SCIPrefHideAds          @"hide_ads"**


Every preference this tweak has, named once.

String keys spread across feature files is how a typo becomes a feature that silently
never turns on. Here they are constants, so a mistake is a compile error.


**#define SCIPrefPrivacyStory     @"privacy_story"**

Three separate switches, not one -- a story's seen mark, a message's read receipt
and a profile view are three different things reported to three different places,
and turning one off should not silently touch the other two. Never touches what
shows on this device's own screen -- only what gets reported back.

**#define SCIPrefKeepRecalled     @"keep_recalled"**

A direct message the sender took back. TikTok received it and then received an instruction to
hide it; hiding is the client's own doing, and this refuses that instruction. Nothing is
fetched back from a server.

**#define SCIPrefVisitorLog       @"visitor_log"**

A local record of who opened your profile, kept as they arrive — so somebody who blocks you
afterwards does not erase what TikTok had already delivered. Albrhi keeps its own list and
shows it on its own screen; TikTok's list is never modified.

**#define SCIPrefProfileBackground @"profile_background"**

TikTok's own profile-background editor, which ships switched off by a server-side experiment. Turning this on tells TikTok
the device is on that experiment's allow list (the flag is sent with the profile request) and, only while the editor is
resolving its state, supplies an empty background component so its controls exist. Off by default: it says something untrue.

**#define SCIPrefExactCounts      @"exact_counts"**

A profile's follower and like counts written out in full (`1,234,567`) where TikTok abbreviates them (`1.2M`). The number comes from TikTok's own
getters on the same component that draws it (`getFollowerCount` / `p_getLikeCount`, both `q16@0:8`) and is written only when that component has
decided to show a count at all. Off by default.

**#define SCIPrefAudioSave        @"audio_save"**

Two more rows in the menu the download button opens when held: **save the video as an audio file** (its own sound, `.m4a`) and **save the post's sound on
its own** (the music or recording the post uses). Both go to the share sheet -- Photos does not take audio. Off by default. (0.29.0 had this as "use as a
voice message", which swapped a recording; that was not what was asked for and is gone.)

**static inline BOOL SCIPrefEnabled(NSString \*key) {**

Albrhi Panel's per-app switch, asked first. Every feature here reads its setting
through this one function, so turning the app off in the panel stands all of them
down at once -- the hooks stay installed and answer %orig, which is the only stop
that cannot leave the app half-patched.

**#define SCIPrefProgressBar      @"show_progress_bar"**

The playback progress bar, kept visible.

TikTok fades its own bar out a moment after a video starts and only brings it back while
you are scrubbing, so there is normally no way to see how far through a clip you are.
NA9 keeps it up by answering `-setHidden:` and `-setAlpha:` on
`AWEFeedPlayerBottomProgressBar`, which is the same shape of fix as this project's other
"answer the question rather than fight the view" hooks.

**#define SCIPrefPhotoDownload    @"photo_download"**

Saving the pictures from a photo post, not just video.

A TikTok photo post carries `imagePostInfo` / `imageList` / `images`, each confirmed in
the app's own binary. The download button already knows which model it belongs to, so
this is about what it does with a model whose media is pictures.

**#define SCIPrefExternalHD       @"external_hd"**

Fetch HD from tikwm.com, a third-party service, instead of from TikTok.

**Off by default and it stays off unless a person turns it on, deliberately.** This is the
one feature here that sends anything about what you are watching outside the app: the video
id goes to a service with no relationship to TikTok or to this tweak. That is the exact
thing the three privacy switches next to it exist to prevent, which is why it is a separate
switch with the trade written into its own row rather than a quiet quality improvement.

**#define SCIPrefPhotoAudio       @"photo_audio"**

Offer to lay the post's sound over a single saved picture and write it as a short video.

On by default, and it is an *offer* rather than a behaviour: the question only appears when the
post actually has a resolvable sound and only for a single picture, so nothing about saving a
whole album changes. Off means one picture saves as one picture, with no question.

**#define SCIPrefWelcomeEdition   @"welcome_edition_seen"**

The edition of the welcome screen this phone has seen (an integer, zero when none). The screen belongs to an *update*, not
to an install: it carries what that update changed, and it appears once, on the first launch after that update is
installed. `kSCIWelcomeEdition` in SCITTWelcome.m is raised by hand when a release has something worth saying, so an
ordinary patch release stays silent. (It replaced `welcome_seen_version`, a string that only ever recorded the first
install; that key is no longer read.)

**#define SCIPrefConfirmLike      @"confirm_like"**

Ask before a like, and ask before a follow.

**Two switches rather than one, for the same reason privacy is three.** A like is a public act
on a video and a follow is a lasting relationship with an account; somebody who keeps
mis-tapping the heart while scrolling has no reason to be asked about the other.

Off by default, both: a confirmation changes what a tap does, and a tweak that silently puts a
dialog in front of TikTok's own like button is a tweak that broke liking as far as anybody who
did not ask for it is concerned.

**#define SCIPrefHideOnline       @"hide_online"**

Never tell TikTok's servers you are online.

Confirmed on 46.4.0 against `AWEIMActivityStatusReportManager`: `-p_enableReportOnlineStatus`
(`B16@0:8`), `-canFetchAsReportCurrentUserActivityStatus` (`B16@0:8`) and the two report calls
`-p_reportActivityStatusIfNeededWithParams:` / `-p_reportActivityStatusWithParams:`
(`v24@0:8@16`). Four chokepoints on one class, which is what the report layer actually is.

**#define SCIPrefNoLoop           @"no_video_loop"**

Stop a video restarting when it reaches the end.

`AWEFeedCellViewController -playerWillLoopPlaying:` (`v24@0:8@16`) beside `loopTimes` (`q`),
on the class this tweak already holds for the model behind the download button.

**#define SCIPrefRegionCode       @"region_code"**

The country TikTok is told this phone is in. **Absent or empty means the real one**: nothing is rewritten until
somebody picks a country, and picking "real" again puts everything back (only what the app asks is answered
differently; nothing TikTok stored is ever written to).

Answers the region questions TikTok asks about itself and its carrier -- `TTKStoreRegionService -storeRegion`,
`TIKTOKRegionManager +region` and its siblings, `ATSRegionCacheManager -region`, the install-id classes'
`-currentAppRegion` and `CTCarrier`'s country and network codes -- each installed only where the build declares the
selector with the encoding it was written against.

**#define SCIPrefSpeedRate        @"playback_rate"**

The speed a video plays at when TikTok itself asks for normal (1.0). Absent, or 1, means TikTok's own.
A rate TikTok asks for on purpose (its hold-to-speed-up) is left alone.

`TTKMediaSpeedControlService -setPlaybackRate:` (`v24@0:8d16`), `-changeToSpeed:` (`v24@0:8d16`) and
`-changeSpeed:logExtraDict:` (`v32@0:8d16@24`), confirmed on 46.4.0.

**#define SCIPrefGestureOpen      @"settings_gesture"**

Ask for Face ID, Touch ID or the passcode when the app comes back from the background. Built from
notifications and LocalAuthentication alone, so it depends on no TikTok class at all.
Two fingers held anywhere in TikTok open the tweak's settings. Off by default: the row in TikTok's own Settings is the
way in, and a gesture that watches every touch on every window is there only for whoever asks for it.

**#define SCIPrefSkipSuggested    @"skip_suggested"**

Stop TikTok putting suggested accounts into the feed. Refused at the decision, not hidden after: `TTKFeedUserRecommendManager`'s five
`can…RecommendedUsers…` gates answer NO, and a recommend-user card that is built anyway (`-isRecommendUserCard`, `-isUserRecommendBigCard`)
is dropped like an ad. Off by default.

**#define SCIPrefReadAlert        @"read_alert"**

A banner when somebody opens a message you sent. TikTok keeps the other side's read position per conversation
(`AWEIMMessageConversation -uidParticipantReadIndexDict`) and announces a change through `-p_notifyParticipantReadIndexDidUpdate`; this compares
each person's position with the one it saw before and tells you when one moved forward. The first sight of a conversation is a baseline and
says nothing, so opening an old chat never fires it. Off by default.

**#define SCIPrefSortAnyProfile   @"sort_any_profile"**

Offer the profile's sort menu (latest, popular, oldest) on every profile. TikTok decides per profile whether the menu exists:
`TTKProfileTabBarSortManager -shouldShowSort` and `-canRespondSortMethod` (both `B16@0:8`, confirmed on 46.4.0). Both answered YES.
**Whether the server sorts another person's videos is not known**; the report counts the answers. Off by default.

**#define SCIPrefOpenInSafari     @"open_links_safari"**

Open a link to a site that is not TikTok's in Safari instead of TikTok's own in-app browser, at every door the app is known to use (the router,
the web container service, the two browser-or-system services, the Safari-view wrapper, and a web view in a browser asked to load a foreign host),
unwrapping TikTok's link-safety redirect first. TikTok's own addresses stay inside TikTok. See SCITTLinks.x. Off by default.

**#define SCIPrefAutoAdvance      @"auto_advance"**

Scroll to the next video when this one reaches its end instead of starting it again: `TTKMediaPlayerRuntime -playerWillLoopPlaying:` while
the feed (`AWENewFeedTableViewController`) is on screen calls its own `-scrollToNextVideo`. Needs the video to be allowed to end, so it does
not work together with "do not repeat a video". Off by default.

**#define SCIPrefOpenFollowing    @"open_following"**

Start on the Following tab. The tab is found by its class (`TikTokFeedTabItemFollowControl`) in the tab control's item list, its index is
remembered, and it is applied once per launch at `AWEFeedContainerViewController -createTabItemsWithSelectedIndex:`. A launch that did not
reach the feed after applying it is not applied again. Off by default.

**#define SCIPrefHideTako         @"hide_tako"**

Hide TikTok's AI assistant (Tako): its button above the avatars, its prompt bubble and bottom bar and banner in the feed, its entrance
on the search tab bar and its answer card in results, and its place in the comments. Each is a "should this be shown" question answered NO.
Off by default.


**#define SCIPrefHideAds          @"hide_ads"**

Drops a feed item the server itself marked as an ad, before it is ever built into a
cell. On by default: it is why someone installs this.

**#define SCIPrefDownloadButton   @"download_button"**

A download button in the feed itself, beside like/comment/share, rather than only a
list to come back to on the status screen.

**#define SCIPrefButtonStyle      @"button_style"**

The design the download button wears (`SCITTButtonStyle.h`) and the text under it. Both are choices; the first option of each is the default and
removes the key. A value this build does not know is read as the default, so an old preference can never leave the button without a glyph.

**#define SCIPrefHideTyping       @"hide_typing"**

Never tell the other person you are typing: `TIMInputStatusManager -sendInputStatusWithConversationID:inputStatus:` (`v28@0:8@16i24`, confirmed
on 47.1.0) is not called, so nothing is sent. The conversation looks exactly as it did; only the "typing…" on their side is missing. Off by default.

**#define SCIPrefConfirmDelete    @"confirm_delete_message"**

Ask before a message is deleted (`AWEIMMessageDataController -recallMessage:completion:`, `v32@0:8@16@?24`) and, separately, offer to take a
deletion back (`AWEIMMessageListViewController -willDeleteMessage:`, `v24@0:8@16`, then TikTok's own `-undoDeleteMessage:completion:`). Off by default, both.

**#define SCIPrefHideLive         @"hide_live"**

Drop a LIVE item from the feed where the model is built, the same gate and the same moment as the ad filter: `AWEAwemeModel -isLive`
(`B16@0:8`, confirmed on 46.4.0). Off by default: it removes something that works.

**#define SCIPrefVideoStats       @"video_stats"**

The video's country as a flag (`AWEAwemeModel -region`), above the download button. Off by default. The key keeps the name it had when the
switch also showed the like count, so a setting already made carries over.

**#define SCIPrefLongComments     @"long_comments"**

Lift a comment box's length limit to 500 where it was 100 or more (`AWETextInputController -maxLength`, `Q16@0:8`). The server has the last
word: a comment it refuses is refused. Off by default.

**#define SCIPrefDisabledComments @"disabled_comments"**

Open the comment sheet on a video whose comments are closed (`AWEAwemeModel -isForbidComment` answered NO). **Experimental**: the app opens
the sheet, and whether the server then returns comments is not known; the report counts how often the answer was changed. Off by default.

**#define SCIPrefVideoCount       @"video_count"**

A banner with the number of videos when a profile opens: `TTKProfileTabBarSortManager -initWithUserID:awemeCount:` is built with exactly
that number when a profile's tab bar is made. Once per account per ten minutes. Off by default.

**#define SCIPrefHideWarnings     @"hide_warnings"**

Hide the warning label TikTok draws over a video (`AWEPlayInteractionWarningElementView -updateContent:`, `v24@0:8@16`). It is hidden after
TikTok has filled it, never emptied: the video, and whatever the label was about, is untouched. Off by default.

**#define SCIPrefHideTikBot       @"hide_tikbot"**

Remove the TikBot (AI chat) button from the feed's right rail. Refused at the decision, not hidden after:
`TTKPlayInteractionTikBotElement -p_shouldShowtikBotButton` and `-p_shouldShowTikbotButtonStatic` (`B16@0:8`) answer NO. Off by default.

**#define SCIPrefUnmute           @"unmute_videos"**

Play a video's own sound when TikTok would have muted it: `TTKMediaMusicComponent -muteMusicIfNeeded` runs, and a mute asked of
`TTKMediaPlayerRuntime -setMute:` while it runs is answered NO. Off by default.

**#define SCIPrefLongBio          @"long_bio"**

Lift the profile bio's length limit (`TTKEditProfileBioStrategy -maxTextLength`, `q16@0:8`) to 500. TikTok's server has the last word: a bio
it refuses is refused. Off by default.

**#define SCIPrefCopyMenu         @"copy_menu"**

Hold the download button to copy something about the video: the account's name, its bio, the sound's link or the post's link and text.
Reads only what the model already holds. Off by default.

**#define SCIPrefCacheAuto        @"cache_auto_mb"**

Clean `Library/Caches` and `tmp` when the app starts, as a threshold in megabytes: **absent is off**, 1 is every launch, a larger number
cleans only when the two folders together are over it. See SCITTCache.m for what a pass does, what it leaves and why `gurd_cache` is never touched.

**#define SCIPrefNoSurveys        @"no_surveys"**

Refuse the feed surveys: `TIKTOKFeedSurveyManager -canShowSurvey:preModel:playInteractionContext:` and the preload variant, the three
survey configs, and the shop's `TTKCommerceSurveyService -canShowSurvey:` answer NO. Off by default.

**#define SCIPrefHidePendants     @"hide_pendants"**

Refuse every floating promotion badge: `TTKPendantUIManager -tryAddPendantWithController:inContainer:` (both variants) adds nothing and
`TTKCampaignPendantManager -couldShowPendantBubbleWithType:` answers NO. Off by default.

**#define SCIPrefHideBoards       @"hide_boards"**

Hide the bulletin-board card under a video (`TTKFeedBottomBarBulletinBoardViewManager -shouldShowWithData:`) and the "create a board" banner
on a profile. Boards the person follows and the invitations in the inbox are not touched. Off by default.

**#define SCIPrefNoSensitiveMask  @"no_sensitive_mask"**

Do not build the sensitive-content overlay: `AWEPlayInteractionServerDerivedMaskViewManager -updateServerDerivedMaskView` and
`-handleUpdateServerDerivedMaskView:` do nothing. What the server withholds stays withheld. Off by default.

**#define SCIPrefHideSearchHistory @"hide_search_history"**

Hide the search history: `TTKSearchHistoryManager`'s public `fetch…` reads and `TTKECSearchHistoryManager -getHistoryKeywords…` answer an
empty array. Nothing is deleted and saving is untouched. Off by default.

**#define SCIPrefConfirmCommentLike    @"confirm_comment_like"**

Ask before liking / before disliking a comment (`AWECommentPanelBaseCell -onLikeAction:` / `-onDislikeAction:`). A like already on is never
asked about. Off by default, both.

**#define SCIPrefCommentSearch    @"comment_search"**

Turn on TikTok's own comment search icon (`+[TTKABTest searchCommentIconEnabled]` answers YES) and its translate-all button
(`AWECommentsTranslationController -isTranslationButtonDisplayEnabled` answers YES). Whether the server then serves them is TikTok's. Off by default.

**#define SCIPrefCommentCleanCopy @"comment_clean_copy"**

Copy a comment without the commenter's name in front of it: `+[TTKCommentCopyOperation copyContent:tokenText:identifier:]` is handed `@<nickname>: <text>`
while the Copy row of the long-press panel runs, and the prefix is removed when it is exactly the author's known nickname. Off by default.

**#define SCIPrefCommentSaveSticker @"comment_save_sticker"**

A "Save" row in the long-press panel of a comment that carries a **sticker**, saved to Photos (an animated one as a GIF). TikTok's own row for a sticker
adds it to the account's favourites and saves nothing. A comment with a *photo* is not touched. Off by default.

**static inline BOOL SCITTHoldMenuWanted(void) {**

Whether the download button does anything when held. The menu it opens carries two kinds of row -- things to copy (`copy_menu`) and the sound
to save (`audio_save`) -- so a hold is worth following when either is on.

## SCILog.h

**static inline BOOL SCIVerboseLogging(void) {**


Logging, off unless the verbose_logging preference is on.

A copy of the other tweaks' rather than a shared header, for the reason written in the
others': nothing moves into shared/ until a second consumer needs it and the shape it
needs is known.

## Settings/SCITTBadge.h

**static inline UIImage \*SCITTBadgeImage(NSString \*symbolName, UIColor \*color) {**


The small rounded colour badge Settings.app draws beside its own rows.

It lived as a `static` inside the settings screen until the diagnostics moved onto a screen
of their own, at which point one of the two would have had to draw its icons a second way --
and two badge drawers is how two screens in one tweak stop looking like one tweak. Declared
`static inline` in a header rather than compiled once, because that is what every other
shared helper in this project does and there is no state to share.

## Settings/SCITTChoiceList.h



**@interface SCITTChoiceList : UITableViewController**

A plain list of options with a check mark on the current one. Picking stores the value (the first option removes the key)
and goes back. Options are dictionaries `{@"value": NSString or NSNumber, @"title": NSString}`, and may carry `@"image": UIImage` (a template picture shown beside the title).

## Settings/SCITTGesture.h



**void SCITTInstallGesture(void);**

A two-finger hold anywhere in TikTok opens the status screen. Safe to call
unconditionally.

## Settings/SCITTGesture.x

**@interface SCITTGestureTarget : NSObject**


Two fingers, held. The same technique Locket's own gesture uses, for the same
reason: attached to the app's own window rather than to any one screen, since a
window lives for the whole app and every screen sits inside it.


**BOOL wanted = [[NSUserDefaults standardUserDefaults] boolForKey:SCIPrefGestureOpen];**

A choice, off by default. Two exceptions, both so the settings are never unreachable: the row in TikTok's
Settings is not installed in this build, or the tweak is switched off for the app (the panel is where it is
switched back on, and a hold is how this screen is reached from there).

**dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 \* NSEC_PER_SEC)),**

**The welcome screen rides on this hook rather than adding one of its own.** It needs exactly
what the gesture needs -- a real window, once, at launch -- and a second `%hook UIWindow` for
the same moment would be two things to keep in step for no gain.

Delayed, because a window becoming key is the start of TikTok putting its own screen up, not
the end: appearing in the middle of that is how a first-run screen ends up behind a splash.
The screen decides for itself whether it has ever been shown.


**hold.cancelsTouchesInView = NO;**

Without this every touch this watches is delayed while it decides, and it never
cancels TikTok's own gestures underneath it.

## Settings/SCITTReport.h

**@interface SCITTReport : UITableViewController**


The diagnostics, on a screen of their own.

Every row here is engineering: which hook attached, which accessor chain won, what the gears
measured in bytes, what a class's real method list holds. It used to be a third section of the
settings screen, which made two thirds of that screen unreadable to the person it was for --
and made the switches, the only part anybody came to change, look like a preamble to a log.

It is not hidden, because this project's own loop depends on it: the report is how a device
answers a question no class dump can. It is one row away instead of underneath.


**+ (NSString \*)reportText;**

Everything on this screen as plain text -- what the Copy button puts on the pasteboard.

Exposed rather than private because the settings screen offers the same copy from its own row:
somebody sending a report should not have to find the right screen first. **One function, two
callers** -- the alternative is the divergence this file's own comment warns about, where the
copied text and the screen it claims to mirror are built from two lists.

**+ (NSString \*)fullReportText;**

The same, plus the class dumps the ordinary report leaves out.

Two texts rather than one long one: an ordinary report is read by a person and should fit in a
message, while a class's whole method list is only ever wanted when a class list is the actual
question. Both walk the same list of rows, so neither can miss a row the other has.

## Settings/SCITTReport.m

**static NSString \*const kSCIRowTitle = @"title";**


**The screen and the copied text are built from one list now, and that is the whole point of
this file's shape.** CLAUDE.md records what the alternative cost: the gear ladder was added to
the table, the user was asked to send that row, and the report they sent had never contained it
-- a whole round trip spent on a row that did not exist where it was being looked for. Two
methods building two lists cannot be kept in step by discipline; one list read twice can never
drift at all.

So `+sections` is the only place a row is named, and both the table and `+reportText` walk it.


**static NSString \*const kSCIRowHeavy = @"heavy";**


A row whose value is a runtime dump rather than a finding.

**Three of these rows answered their question and then kept answering it.** The feed cell's
accessor list is what proved that cell has no aweme accessor at all; `AWEVideoModel`'s is where
`downloadNoWatermarkURL` was found. Both are settled, and both are still several thousand
characters that every report has to carry — three reports in a row arrived as walls of text
with the four lines that mattered buried inside them.

A diagnostic that is too heavy to read has stopped being a diagnostic. So a heavy row shows how
much it holds and stays out of the ordinary report; **Copy everything** puts the whole thing on
the pasteboard for the day a class list is the question again.


**@property (nonatomic, strong) NSArray<NSDictionary \*> \*snapshot;**

The sections as they were when this screen was last refreshed.

Not rebuilt per cell: a row here can dump a whole class's method list off the live runtime, and
`-tableView:cellForRowAtIndexPath:` runs several times per scroll. Building it once per refresh
is also the honest reading -- every row on screen then belongs to one moment, rather than each
row being a measurement taken whenever iOS happened to ask for it.

**kSCISectionTitle: SCILocalized(@"section_quality"),**

The quality rows, together, because that is how they answer anything: a gear list
says what was offered, the byte counts say what the links actually weigh, and the
player's own signature says whether the two lists are even the same ladder.

**SCIRow(SCILocalized(@"status_photos"), [SCITTMedia photoReport],**

The photo chain, step by step. "saved 1 of 1" on a post of several is two
different bugs -- a short list, or a list whose entries lost their links -- and a
count of what was saved cannot tell them apart.

**SCIHeavyRow(SCILocalized(@"status_cell_accessors"),**

Unfiltered on purpose. The filter here used to be model/aweme/item/data, and
what came back was every UIKit and accessibility category containing "item" or
"data" and nothing about a video -- which was itself the finding: this cell has
no aweme accessor of its own. A filter built from the names I expected is the
last thing that will show me the one I did not.

**SCIHeavyRow(SCILocalized(@"status_video_accessors"),**

The video model's own accessors, asked of the device rather than guessed from a
framework-wide selector dump -- which says a name exists and never says on what
class. Three releases here went to exactly that gap.

**self.navigationItem.rightBarButtonItems = @[**

Two, because they answer two different requests: "send me the report" and "send me the
class list too". One button doing both would put four thousand characters of method names
into every ordinary report, which is what this release is undoing.

**self.tableView.rowHeight = UITableViewAutomaticDimension;**

Every value here is a dynamically-built string -- a comma list of hooks, a whole gear
ladder, a class's method list -- so a fixed row height draws the wrapped lines on top of
the row below rather than pushing it down. That was a real reported bug on this tweak's
own settings screen, and it is the same table style.

**UITableViewCell \*cell =**

Subtitle rather than Value1: Value1 puts its two labels side by side on one line by design,
and a value here can be several hundred characters with nowhere to wrap to except over the
title beside it.

**NSString \*value = row[kSCIRowValue];**

A heavy row is summarised on screen. Its value is a class's whole method list -- drawing it
makes the screen unscrollable and tells nobody anything; the count is the part a person can
act on, and Copy everything is where the list itself lives.


**kSCIRowValue: value ?: @"—",**

A row whose value is nil is a row whose feature never reported, and the screen should
say so in words rather than showing a blank line that reads as "nothing is wrong".

**if (skipped) {**

Named, not silently dropped: a report that quietly omits something is worse than a long
one, because the next person reads its absence as "this build has nothing to say there".

**[self refresh];**

Rebuilt on every appearance: the numbers move while the app is being used, and a screen
showing what they were when it was first opened is the snapshot-versus-tally trap again.

## Settings/SCITTRowIcon.h

**static inline UIImage \*SCITTRowIcon(NSString \*name) {**


The icon every row on the settings and report screens shares: one weight, one size, and the outline variant of a symbol
where there is one. The registry names filled symbols, which are heavy next to TikTok's own line icons and differ in
visual size from one symbol to the next. Colour is left to the caller: it carries meaning on these screens (the accent on
a switch, orange on a warning) and decoration carries none.

## Settings/SCITTSectionRegistry.h

**file header**


 SCITTSectionRegistry.h
 Albrhi for TikTok

 The settings screen, composed from files that register themselves.

 **Why this shape.** `SCITTStatus.m` held every row of every section in one 220-line array
 literal inside one method: adding a feature meant editing the middle of a list, deleting one
 meant counting braces, and reading it meant scrolling past six sections to reach the seventh.
 The Instagram tweak solved this once already — `SCISettingsRegistry`, one file per page, no
 shared file to edit — and this is the same idea at section granularity.

 A section appears because its file registered it. Delete the file and the section is gone, with
 nothing else to change; add one and it slots in at its own order. **No parallel list decides
 what exists**, which is the failure this project met three times in one week — a title array, a
 destination array and a row count that drifted apart.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**extern NSString \*const kSCIKindSwitch;**


**The vocabulary a section is written in, declared once.**

These were file-local `static`s inside SCITTStatus.m, which is exactly why a section could not
live anywhere else: the keys its dictionary is built from were not visible outside that file.
SCITTReport.m keeps its own copies for its own table and is left alone -- one move at a time.


**void SCITTRegisterSection(NSInteger order, NSDictionary \*(^builder)(void));**

Registers one section. Called from a `+load` in the section's own file, so registration happens
before any screen is built and needs no list anywhere else.

@param order  where it sits. Gaps are deliberate: a new section between two others needs a
              number, not a renumbering of everything after it.
@param builder  returns the section dictionary. A block rather than a value because
                `SCILocalized` must run after the language is known, not at load time.


**extern NSString \*const kSCIKindChoice;**

A row that opens a list of values and keeps the one picked (`kSCIRowPref`, `kSCIRowOptions`). The first option is the
default: it removes the key, so "nothing chosen" and "the default chosen" are the same state on disk.

**extern NSString \*const kSCIKindAction;**

A row that does something when tapped and keeps no value: `kSCIRowAction` is a block called on the main thread. Its note is rebuilt every time
the sections are (so it can show a live number), and it takes no part in the section's on/off count.

**extern NSString \*const kSCISectionIcon;**

Optional. What the section's own row looks like on the root screen -- an SF Symbol name and a
tint. A section without them still gets a row; it borrows the icon of its first switch.

**NSArray<NSDictionary \*> \*SCITTSections(void);**

Every registered section, in order. Built fresh on each call: a switch changed on one screen
must not be described by a dictionary built before it moved.

## Settings/SCITTSectionRegistry.m



**NSDictionary \*section = entry.builder();**

**A section that builds nothing is not drawn rather than drawn empty.** A file whose
feature is unavailable on this build should disappear, not leave a titled blank.

## Settings/SCITTSettingsEntry.h



**BOOL SCITTSettingsEntryInstalled(void);**

YES once the row hook is attached. The two-finger hold opens the settings regardless of its switch while this is NO,
so a build where the row cannot be installed still has a way in.

## Settings/SCITTSettingsEntry.x

**static const NSInteger kSCIEntryTag = 0x5C57;**


**Albrhi's settings, as a row on TikTok's own Settings screen -- two ways, one chosen at install.**

*Native (preferred).* TikTok's Settings is an IGListKit-style list: `-[TTKSettingsViewController sectionViewModels]`
(declared by `AWEBaseListViewController`) returns the section view models, each wrapping cell plugins whose
`itemModel` is an `AWESettingItemModel`. A reference tweak (NA9, read by disassembly, nothing copied) adds a section
to that array and catches the tap in `-collectionView:didSelectItemAtIndexPath:` by the item's identifier; the
messages it sends are `AWESettingItemModel` `setTitle:` `setIdentifier:` `setType:` `setCellType:` `setIconImage:`,
a `TTKSettingsBaseCellPlugin` given the item with `setItemModel:`, and an `AWESettingsNormalSectionViewModel` built
with `initWithModelsArray:` and given `setSectionIdentifier:` `setSectionHeaderTitle:` `setSectionHeaderHeight:`.
Every one of those exists with the same encoding in 46.4.0 and 47.1.0 (checked against both dumps, and again at
install). The row is TikTok's own cell, with its own metrics, dark mode and right-to-left layout.

*Inset (fallback, only when the native path cannot be installed).* A view in the screen's collection view, in the
space a top inset makes for it. It scrolls with the list and touches no TikTok data model.

The report says which one is in use.


**static void SCITTAttachEntry(UIViewController \*controller) {**

Puts the row above the list, once, and keeps it there.

The room is made with `contentInset.top`. If TikTok rewrites the inset (it may, when the screen is
rebuilt after a login), the next appearance finds a number that is not the one left behind and adds
the room to TikTok's value, rather than adding the row's height a second time to its own. A scroll position at the very top moves with the new inset so the row is seen
on arrival; a list somebody has scrolled is left where it is.


**static const void \*kSCIEntryExpectedKey = &kSCIEntryExpectedKey;**

The top inset this code left on the collection view, kept on the view itself so a second
appearance of the screen adds nothing and a TikTok rewrite of the inset can be told from our own.

**NSNumber \*expected = objc_getAssociatedObject(list, kSCIEntryExpectedKey);**

The inset this code left behind, or nothing. Whatever is there now that is not that
number is TikTok's own, and the room is added to it -- once.

**__weak UIViewController \*weakSelf = self;**

Once more shortly after: the screen fills its list asynchronously and may reset the inset as
the first sections arrive. The attach is idempotent, so a second pass costs nothing.

**static id SCITTMakeSettingsSection(void) {**

One section of one row, made the way TikTok makes its own. Nothing is retained globally: the section belongs to the
controller that asked, and is built again for the next one.

**NSUInteger at = 0;**

Below the banner at the top (a sign-in or profile card, which is not a settings group), above the first real
group. The banner is recognised by its class name, and if none is recognised the row goes first.

## Settings/SCITTStatus.h

**file header**


 SCITTStatus.h
 Albrhi for TikTok

 The settings screen.

 **Rebuilt from nothing in 0.20.0.** What was here was a grouped table with a header view, a
 footer view and forty rows under seven titles -- correct, and shaped like a form from 2013. The
 screen is a collection view now with a layout per section: an identity card, a grid of
 categories, and a page of option cards behind each one.

 The class name and `+present` are unchanged on purpose. The long-press gesture, the welcome
 screen and the report all call this, and a rename would have been a fourth thing to edit for a
 change none of them care about.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.

## Settings/SCITTStatus.m

**@interface SCITTHeader : UICollectionViewCell**


**The only custom cell on the screen.** Everything else is a plain list cell, so it draws, highlights, separates and
mirrors in right-to-left exactly the way TikTok's own Settings does -- that was the point of the redesign, and the
reason the cards, the two-column grid and the coloured icon wells are gone.

The header is centred and sits on the page rather than in a card: the mark, the name, the versions and one line that
says how much is switched on. When the panel has the tweak switched off for TikTok the line says that instead, in
orange, because a screen of switches that are being ignored is worse than an empty one.


**UIWindow \*key = nil;**

The foreground scene's key window first: 47.1.0 runs on UIScene, where `-[UIApplication windows]` lists
every scene's windows and its key one need not be the one on screen. The application-wide list stays as
the fallback for a build or a moment (launch, a scene being torn down) with no active scene.


**UIImageView \*mark = [[UIImageView alloc] initWithImage:SCITTMarkImage(64, SCIAccent())];**

The mark: a thin ring with a down arrow, drawn in the accent and with no tile behind it (`SCITTMark.h`). The heavy filled tile it
replaced carried all the weight and used the system's own arrow, which is why it read as a placeholder.

**@property (nonatomic, strong, nullable) NSDictionary \*focus;**

The section this page is showing, or nil for the root. One controller does both: the list, the switches and the
navigation are the same either way.

**if ([top isKindOfClass:[UINavigationController class]] &&**

Opened from the row in TikTok's Settings while already open from the hold, or the other way round:
present once.

**- (UICollectionViewLayout \*)buildLayout {**

A plain full-width item for the header, and the system's inset-grouped list for everything else. The list layout is
the system's own, which is the whole reason this screen looks like a Settings screen.

**if (SCIPanelAllowsThisApp()) {**

The gate has the last word over every switch below, so when it is closed the header says so rather than
leaving a screen full of switches that are being ignored.

**if (current.length && current.length <= 16) {**

Short values only: a long one ("My real country (nothing changed)") took the row's width and squeezed the title into
"Re-gio-n" (seen in the simulator); the page behind the row shows it in full.

**NSString \*current = SCITTChoiceCurrentTitle(row[kSCIRowOptions], row[kSCIRowPref]);**

The current value leads the second line, in the label colour: what is chosen is the first thing anybody
opening this row wants to know. (As a trailing label it squeezed the text beside it into a narrow column.)

**NSString \*pref = row[kSCIRowPref];**

A new switch each time the cell is configured, so a recycled cell never carries the previous row's
handler (the old screen kept one switch per cell and re-pointed it by tag).

**[self.navigationController setNavigationBarHidden:NO animated:NO];**

TikTok's own pages hide the navigation bar and the setting can outlive them: opened after a profile, this sheet had no title, no
"Done" and no back chevron (seen in the simulator). It is ours, and it is shown.

**self.sections = SCITTSections();**

Rebuilt on return rather than cached: a switch changed on a section page must be reflected by the count on the
row that opened it.

**[self dismissViewControllerAnimated:YES completion:^{ [SCITTWelcome show]; }];**

Dismissed first: the welcome screen draws into the key window, so leaving this sheet up would put it
behind the settings it was asked for from.

## Settings/Sections/SCITTSectionAdvanced.m

**file header**


 SCITTSectionAdvanced.m
 Albrhi for TikTok

 Diagnostics, and the numbers behind them.

 **One section, one file, registered by itself.** It was a block inside a 220-line array
 literal in SCITTStatus.m; adding a row meant editing the middle of that list and deleting
 a feature meant counting braces. Nothing outside this file knows the section exists --
 see SCITTSectionRegistry.h for why that is the point.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**kSCIRowKind: kSCIKindLink,**

The welcome screen is shown once ever, which makes it easy to lose. This is
the way back to it -- and the only reason it is under Advanced rather than at
the top is that somebody who wants it has already seen it once.

## Settings/Sections/SCITTSectionBrowse.m



**NSDictionary \*(^row)(NSString \*, NSString \*, NSString \*, NSString \*, UIColor \*) =**

Nine switches, all off. None of them tells TikTok anything untrue -- each changes what the app does or draws on this phone only,
which is why none carries a warning row.

## Settings/Sections/SCITTSectionConfirm.m

**file header**


 SCITTSectionConfirm.m
 Albrhi for TikTok

 Actions that ask before they happen.

 **One section, one file, registered by itself.** It was a block inside a 220-line array
 literal in SCITTStatus.m; adding a row meant editing the middle of that list and deleting
 a feature meant counting braces. Nothing outside this file knows the section exists --
 see SCITTSectionRegistry.h for why that is the point.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**kSCISectionIcon: @"checkmark.shield.fill",**

Its own section rather than a row under Watching: these two do not change what TikTok
shows, they change what a tap does -- the only feature here that stands between the
user and an action they are already making.

## Settings/Sections/SCITTSectionDownload.m

**file header**


 SCITTSectionDownload.m
 Albrhi for TikTok

 The download button, quality and where a file goes.

 **One section, one file, registered by itself.** It was a block inside a 220-line array
 literal in SCITTStatus.m; adding a row meant editing the middle of that list and deleting
 a feature meant counting braces. Nothing outside this file knows the section exists --
 see SCITTSectionRegistry.h for why that is the point.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**kSCIRowWarns: @YES,**

**The one row on this screen whose note is drawn in a warning colour, and it
is not decoration.** Turning it on tells a service outside TikTok which video
is being watched -- the exact thing the three privacy switches below exist to
stop. A cost paid by the person using this is a cost they have to be able to
see before they pay it, and a grey note under a switch does not read as a
cost. Nothing else here earns this treatment; if a second row ever does, that
is a reason to re-read what it does, not to reuse the styling.

## Settings/Sections/SCITTSectionExtras.m

**file header**


 SCITTSectionExtras.m
 Albrhi for TikTok

 Things that belong to no other section.

 **One section, one file, registered by itself.** It was a block inside a 220-line array
 literal in SCITTStatus.m; adding a row meant editing the middle of that list and deleting
 a feature meant counting braces. Nothing outside this file knows the section exists --
 see SCITTSectionRegistry.h for why that is the point.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**kSCISectionIcon: @"sparkles",**

**Three features that share nothing but where they were found.** Each was confirmed
against the real 46.4.0 binary before a hook was written, and each installs on its
own -- a build missing one class must not cost the other two.

## Settings/Sections/SCITTSectionPrivacy.m

**file header**


 SCITTSectionPrivacy.m
 Albrhi for TikTok

 Reports withheld from leaving the device.

 **One section, one file, registered by itself.** It was a block inside a 220-line array
 literal in SCITTStatus.m; adding a row meant editing the middle of that list and deleting
 a feature meant counting braces. Nothing outside this file knows the section exists --
 see SCITTSectionRegistry.h for why that is the point.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**kSCISectionIcon: @"hand.raised.fill",**

Three switches, not one. A story's seen mark, a message's read receipt and a profile
view are three reports to three different places, and one switch bundling them could
never be turned off for just one.

## Settings/Sections/SCITTSectionStorage.m

**kSCIRowKind: kSCIKindChoice,**

A threshold, not a switch. Cleaning at every launch also throws away what TikTok has just preloaded for the first swipes, so the
first scrolls of every session are slower and use the mobile network again; "when over" keeps what a cache is for and still
stops it growing without end.

## Settings/Sections/SCITTSectionWatching.m

**file header**


 SCITTSectionWatching.m
 Albrhi for TikTok

 What the feed does while it is being watched.

 **One section, one file, registered by itself.** It was a block inside a 220-line array
 literal in SCITTStatus.m; adding a row meant editing the middle of that list and deleting
 a feature meant counting braces. Nothing outside this file knows the section exists --
 see SCITTSectionRegistry.h for why that is the point.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.

## TikTokHeaders.h

**file header**


 TikTokHeaders.h
 Albrhi for TikTok

 Every TikTok class this tweak touches, declared once.

 Confirmed real on TikTok 46.4.0 by reading MusicallyCore.framework's own Mach-O
 sections directly (class and selector name strings), and cross-checked against the
 exact `_ungrouped$Class$selector` Logos symbols two independent debug builds
 actually shipped -- NA9 For TikTok and VibeTok, both compiled with debug info
 intact. Where both agree on a class-and-selector pair, that pair is trusted more
 than either alone. Read for architecture only; no code is taken from either.

 Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.


**@interface AWEAwemeModel : NSObject**

The feed/detail model for one video. `-isAds` is the server's own mark for a
promoted item, confirmed as a real property name in this build's own binary.

`-videoModel` was never more than circumstantial -- string-table proximity to
`playAddr`/`bitratePlayAddr`, not a hooked selector either reference tweak
overrides -- and a live device report has since confirmed it outright wrong on a
real 46.4.0 install: `-respondsToSelector:@selector(videoModel)` answers NO.
`SCITTMedia.m` no longer sends it as the only path; it tries several candidate
chains in turn (including `-video`, `-playURL`, `-url` -- real selectors read from
NA9's own `_objc_msgSend$…` message-send stubs, not guessed names) and records
which one, if any, actually resolves on the device this tweak is running on.
`isAd`, `isAdItem` and `isAdsOrPseudoAds` sit beside `isAds` in the same run of the
binary's own string table -- the same circumstantial standard `-videoModel` is held
to below, not a hooked selector either reference tweak overrides. `SCITTAdBlock.x`
checks `-respondsToSelector:` before reading any of the four, and drops a model on
any one of them answering YES rather than requiring all four to exist.

**@interface AWEURLModel : NSObject**

The URL container `AWEAwemeModel.videoModel.playAddr` resolves to.
`-bestURLtoDownload` is confirmed twice over: present as a string in this build's
own binary, and the exact selector both NA9 and VibeTok call to get a downloadable
link (via `_ungrouped$AWEURLModel$bestURLtoDownload` in NA9's own symbol table).

## Tweak.h

**static inline UIColor \*SCIAccent(void) {**


This tweak's accent, in one place -- the same reason every other tweak in this
repository keeps one rather than writing the same three floats out per screen.

TikTok red, not any other tweak's colour, so a screen using it reads as belonging to
this tweak specifically.


**extern NSString \*SCIVersionString;**

The version this build was made from, defined once in Tweak.x and kept in step with
`control` by tools/check.py.

## Tweak.x

**%ctor {**


TESTED ON TikTok 46.4.0. Every class here was confirmed present in that build's own
MusicallyCore.framework binary before being hooked -- read directly, not carried
over from BHTikTok's own source, which this was read for architecture only. See
CLAUDE.md and this tweak's own CHANGELOG.md for what that reading found.


**SCIPrefProgressBar: @YES,**

The progress bar and photo saving, both on.

Unlike the two YouTube overlay switches, these act on classes confirmed in TikTok
46.4.0's own binary rather than on names read from another tweak, so there is no
"ask before assuming" reason to default them off -- and a progress bar nobody can
find is a feature nobody has.

**SCITTInstallGesture();**

The gesture goes on even when every feature below it is off, so the status
screen that explains why nothing is happening is always reachable -- the same
rule the other tweaks in this repository follow.


**SCIPrefExternalHD: @NO,**

Off, and it is the one default here that is a decision rather than a taste: turning
it on sends the post id to a service outside TikTok.

**SCIPrefConfirmLike: @NO,**

Off, both: a confirmation changes what a tap does, and nobody asked for a dialog in
front of TikTok's own like button until they turn one on.

**SCIPrefAppLock: @NO,**

The lock is a question asked on every return: off until somebody wants it. The country and the speed have no
default on disk at all -- absent means the real country and TikTok's own speed.

**SCIPrefNoSurveys: @NO,**

The ten things this release adds are all off: each refuses a question TikTok asks or turns on something TikTok keeps behind a flag,
and nobody asked for any of it until they turn it on.

## UI/SCITTMark.h

**static inline UIImage \*SCITTMarkImageWeighted(CGFloat side, UIColor \*color, CGFloat weight**


The mark: the letter A drawn as one thin line, with its crossbar bent down into the head of a download arrow.

It replaced a heavy filled accent tile holding the system's bold arrow, which read as a placeholder: the tile carried all the weight and the
arrow was the same one every app uses. This is drawn here (so it is ours), as a line (so it is light), with nothing behind it, and in whatever
colour it is asked for (so it sits on the settings page and on the dark welcome card without a second asset). The A is the name; the bent
crossbar is what the tool does; neither is decoration. Proportions are fractions of the side, so any size is the same drawing.

`weight` is the stroke as a fraction of the side: 0.075 on the settings page, heavier where it must sit among TikTok's solid icons.


**CGFloat barY = 0.58;**

The crossbar, bent down: it leaves each leg at the height where a crossbar would, and meets in the middle below it, so it is also the
open head of a down arrow. The legs are straight lines, so the two ends are on them by arithmetic, not by eye.

## UI/SCITTSheet.h

**@interface SCITTSheet : NSObject**


The tweak's own dialog, in the tweak's own material.

**Why not `UIAlertController`.** Three of this tweak's questions are asked mid-scroll, over
TikTok's black feed: a like confirmation, which picture of a post to save, and how much of the
sound to keep. A system alert in that place is a bright grey rectangle with no relationship to
anything else the tweak draws — the saving banner is a dark blurred capsule and the feed button
is a dark blurred disc — so the one moment the tweak has to look deliberate is the one moment it
looked like a system error. This is the same material, the same corner curve and the same accent
as both of those, so all three read as one hand.

**It is a view in the key window rather than a presented view controller, and that is not a
shortcut.** TikTok frequently has something presented already — a comment sheet, a profile, its
own alerts — and presenting onto a controller that is mid-transition either fails silently or
throws. A view added to the window has no presentation state to conflict with, which is also why
the confirmations can be asked from inside a tap handler without knowing what is on screen.


**+ (BOOL)canPresent;**

Whether there is a window to draw in. A caller that cannot ask has to decide what to do instead,
and that decision belongs to the caller -- the download path answers it by saving the picture the
user was looking at rather than by refusing.


**@property (nonatomic, assign) BOOL primary;**

The accent-filled row. At most one per sheet -- two things that both look like the answer is
the same as none.

**+ (void)showTitle:(NSString \*)title**

Shows the sheet. `cancel` may be nil for a sheet with no way out but an answer -- though every
caller here passes one, since a question with no cancel is a demand.

## UI/SCITTSheet.m

**static NSMutableDictionary<NSNumber \*, SCITTSheetAction \*> \*sciSheetActions = nil;**

The handlers, kept alive for as long as the buttons that call them exist.

A `UIButton` target-action carries no block, and this file has no view controller to hang
properties on -- so the actions are held here, keyed by the tag on the button that runs them, and
dropped the moment the sheet goes away.

**[self dismiss];**

Dismissed first, then run: a handler that presents anything of its own -- and the photo
question's own answer leads straight to a second sheet -- would otherwise be putting it up
behind a backdrop that is about to be torn down.

**[card.widthAnchor constraintLessThanOrEqualToConstant:340],**

Wide enough to read, never wider than the phone: a card pinned to both margins on a
small screen and centred on a large one, which is one constraint pair rather than two
layouts.


**static UIView \*sciSheetOverlay = nil;**

The one sheet on screen, if any. A second question asked while the first is still up would stack
two dimmed backdrops and leave the darker one behind when the top one closed.

**button.imageEdgeInsets = UIEdgeInsetsMake(0, -5, 0, 5);**

A little air between glyph and text, and the same on the other side so the pair stays
centred rather than drifting by the width of the gap.

## UI/SCITTToast.h

**@interface SCITTToast : NSObject**


A banner at the top of the screen that never takes a touch.

It replaces the centred progress HUD, for three reasons the owner named in one sentence: it
sat in the middle of the video, it swallowed scrolling, and it looked like a system alert
rather than part of this tweak.

**Nothing here is modal, and exactly one thing takes a touch.** A download in progress cannot
stop a scroll — a progress indicator is a *report*, and a report that blocks the app is
charging the user for information they did not ask to wait for. The one exception is the
cancel button on a progress banner: the banner's own hit test answers for that button's
circle and for nothing else, so a finger anywhere on the rest of the banner still reaches the
feed underneath.

**+ (void)setCancelHandler:(nullable void (^)(void))handler;**

What the cancel button on a progress banner does. While a handler is set, every banner shown by
`-showText:…` carries the button; a finished state, a notice and a cancelled state never do.
Cleared with nil.

**+ (void)noticeWithText:(NSString \*)text symbol:(NSString \*)symbol;**

An information banner: an icon and a line, **no progress bar and no green check.** The banner a download ends with is a
check mark and a full green bar, so using it to say "this account has 124 videos" read as "something was saved"; a notice
that only informs must not look like a transfer finishing.


**+ (void)showText:(NSString \*)text symbol:(NSString \*)symbol progress:(CGFloat)progress;**

Shows the banner, or updates the one already on screen. `progress` below zero means the work
has no measurable fraction yet and the bar animates instead of filling.

**+ (void)finishCancelledWithText:(NSString \*)text;**

The final state of a download the person cancelled: neutral, no bar and no button, so it reads
as "done as asked" and not as a failure or a success.

## UI/SCITTToast.m

**@interface SCITTBannerView : UIVisualEffectView**

**The banner takes a touch in one place only.** Everything else on it answers "not me" so the feed's scroll and taps go through to
where they were aimed; the cancel button answers inside its circle plus a thumb's worth of slop, because a 30-point target is
precise to hit and a download started by mistake is a moment to be forgiving about.

**+ (UIWindow \*)window {**


The window to hang it on.

Taken from the foreground scene rather than from `-keyWindow`, which is deprecated and, in an
app with more than one window, answers whichever one asked last.

**UIBlurEffect \*effect = [UIBlurEffect effectWithStyle:UIBlurEffectStyleSystemThinMaterialDa**

Dark blur rather than a flat colour: the thing behind it is an arbitrary video frame, and
a material keeps the text legible over a white one without painting a black slab over the
picture.

**sciBanner.userInteractionEnabled = YES;**

**The whole point.** Nothing on the banner takes a touch except the cancel button, and the
banner's hit test makes sure of that (see SCITTBannerView), so the feed keeps scrolling under
it while a download runs.


**sciLabel.textAlignment = NSTextAlignmentNatural;**

Follows the phone's own language direction rather than assuming a side, since every string
in this tweak exists in Arabic and English.

**sciCancel = [UIButton buttonWithType:UIButtonTypeCustom];**

The cancel button: a small glass disc with an x, the same material as the banner one step lighter, so it reads as part of it and
as the one thing on it that answers a finger.

**CGFloat top = window.safeAreaInsets.top + 8;**

Under the safe area at the top, which is where a notification belongs and where it covers
none of the video's subject.

**sciFill.frame = CGRectMake(0, 0, full \* 0.25, 3);**

Nothing measurable yet — a quarter-width bar sliding across says "working" without
claiming a fraction it does not have. A bar frozen at 0% reads as stuck.

**sciIcon.tintColor = [UIColor colorWithWhite:1 alpha:0.7];**

Neutral: the person asked for this, so it is neither the green of a save nor the orange of a failure, and there is no bar to
fill because nothing is left running.

## UI/SCITTWelcome.h

**@interface SCITTWelcome : NSObject**


The update screen: what this release changed, said lightly, once.

**It appears on the first launch after an update is installed, and then never again until an update that has something
to say.** The stored value is an *edition*, an integer raised by hand in SCITTWelcome.m, not the version string: a patch
release that only mends something keeps the edition and stays silent, because a screen that returns after every update
is a screen people learn to dismiss without reading, which costs the one time it mattered. A first install counts as an
update (nothing seen yet), so it gets the screen too.


**+ (void)showIfNeeded;**

Shows it if this edition has not been seen, and records that it was **when it is actually drawn**. Safe to call on
every launch and from any thread. It waits for the app to be active with a key window and tries again for about half a
minute, because the first seconds of a launch are TikTok putting its own screens up; the old version recorded "seen"
before it knew whether anything had been drawn, so a launch with no window used the one showing up for nothing.

## UI/SCITTWelcome.m

**static const NSInteger kSCIWelcomeEdition = 2;**


Built from the same material as everything else this tweak draws: a dark blurred card with a hairline edge, the accent
mark, the same corner curve. The saving banner, the feed button, the confirmation sheet and this screen are one family,
which is the whole reason the tweak looks deliberate rather than assembled.

**A view in the key window rather than a presented view controller**, for the reason `SCITTSheet` documents: TikTok often
has something presented already, and presenting onto a controller mid-transition either fails silently or throws. Here it
matters more than usual -- this runs seconds after launch, which is exactly when TikTok is putting its own things up.

**The edition.** Raise this when a release has something worth telling people; leave it alone when it only mends things.
Everyone whose stored edition is lower sees the screen once on their next launch.


**UIView \*last = rows;**

**The panel gate, said here or nowhere.** A fresh install of the suite patches nothing until the app is switched on in
Settings › Albrhi -- that is deliberate, since one install carries four tweaks -- and somebody meeting this screen for
the first time is exactly the person who would otherwise conclude the tweak is broken. Shown only when it is off.


**+ (void)attempt:(NSInteger)count {**

Up to twelve tries, two and a half seconds apart. It gives up silently after that and tries again at the next launch,
because the edition is only recorded when the card is really drawn.

**[[NSUserDefaults standardUserDefaults] setInteger:kSCIWelcomeEdition forKey:SCIPrefWelcome**

Recorded at the moment it is drawn: a launch that is killed a second later would otherwise show it again forever
on a device that keeps doing that, and a launch with no window would have used it up for nothing.

**[[NSUserDefaults standardUserDefaults] synchronize];**

Pushed to disk now: a launch that is killed within seconds of the card appearing must not lose the record (seen in the
simulator, where a relaunch two seconds later showed the card again).

**+ (void)burstConfettiOver:(UIView \*)overlay {**

A short burst of confetti behind the card, once. Small rounded pieces in the tweak's own colours; it ends by itself, and
it is skipped entirely when the phone asks for reduced motion.

**subtitle.text = [NSString stringWithFormat:SCILocalized(@"welcome_subtitle"),**

The version number is isolated left-to-right (U+2066 ... U+2069): inside an Arabic sentence the bidi algorithm would
otherwise move the "v" and the dots around the line.

**[card.topAnchor constraintGreaterThanOrEqualToAnchor:overlay.safeAreaLayoutGuide.topAnchor**

Never taller than the screen it is drawn on: the card grows with its text, and a long translation on a small phone
would otherwise run off both ends with no way to reach the button.
