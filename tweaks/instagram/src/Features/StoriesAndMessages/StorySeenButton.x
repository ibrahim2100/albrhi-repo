#import "../../InstagramHeaders.h"
#import "shared/src/SCIKVC.h"
#import <objc/message.h>

extern NSString * const SCIStorySeenSentNotification;
#import "../../Utils.h"
#import "../../Localization/SCILocalize.h"
#import "../../Downloader/SCIMediaDownloader.h"
#import "../../Settings/SCIDiagnosticsViewController.h"
#import "../../Compat/SCIResolve.h"
#import <objc/runtime.h>
#import "../../UI/SCIShield.h"

///
/// Floating controls over the story viewer.
///
/// **There are two viewers.** 457 presents `IGStoryViewerViewControllerSwift`, a rewrite of
/// `IGStoryViewerViewController` with the same accessors, and moved the "about to display this story"
/// delegate off the view controller onto `IGStoryViewerStoryPresentationHandler`. Hooks on the old
/// controller alone attached without a complaint and drew nothing, so the controls live in an object of
/// our own and each viewer only asks for them.
///
/// - Mark-as-seen (eye): `no_seen_receipt` blocks the receipt entirely; this eye
///   toggle lets you opt a specific story back in. Flag lives here, read by
///   DisableStorySeen.x. Bottom-leading.
/// - Download: a visible download button so stories can be saved without knowing
///   the long-press gesture. Bottom-trailing.
///

BOOL storySeenOverrideEnabled = NO;

/// In DisableStorySeen.x: puts each uploader's networker back or takes it out, to match the
/// flag above. The flag alone changes nothing an uploader reads -- it reads its own field.
extern void SCIStorySeenSyncUploaders(void);

static const NSInteger SCIStorySeenButtonTag = 0x5CE7E;
static const NSInteger SCIStoryDownloadButtonTag = 0x5C00D;

/// The section controller for the story on screen right now.
///
/// The older Instagram exposes no accessor for it, so it is caught as it goes past
/// instead: the viewer is told which controller is about to display a story, and
/// that controller is the one that knows how to move to the next item *within* this
/// person's stories.
///
/// Weak, because it belongs to Instagram and outliving it here would be a leak at
/// best. A stale one simply fails the check below.
static __weak id sciCurrentStorySection = nil;

/// The section controller to advance with, or nil when none can be reached.
///
/// Paging the story scroll view used to be the fallback here. It is gone: a page is
/// the *next account*, so skipping jumped over the rest of the person's stories
/// instead of moving one along, which is not what the eye means.
static id SCICurrentStorySection(UIViewController *viewer) {
    if ([sciCurrentStorySection respondsToSelector:@selector(advanceToNextItemWithNavigationAction:)]) {
        return sciCurrentStorySection;
    }

    for (NSString *key in @[@"currentlyDisplayedSectionController",
                            @"currentSectionController",
                            @"focusedSectionController",
                            @"_currentFullscreenSectionController"]) {
        @try {
            id candidate = SCISafeValueForKey(viewer, key);
            if ([candidate respondsToSelector:@selector(advanceToNextItemWithNavigationAction:)]) {
                return candidate;
            }
        } @catch (__unused id error) {}
    }
    return nil;
}

/// The controller a control on the viewer belongs to.
static UIViewController *SCIStoryViewerOf(UIView *view) {
    UIResponder *responder = view;
    for (NSInteger step = 0; responder && step < 12; step++, responder = responder.nextResponder) {
        if ([responder isKindOfClass:[UIViewController class]]) return (UIViewController *)responder;
    }
    return nil;
}

static UIButton *SCIStoryControl(NSInteger tag, NSString *glyph, NSString *label) {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    button.tag = tag;
    SCIShieldFromCapture(button);
    button.translatesAutoresizingMaskIntoConstraints = NO;

    // Dark circular backdrop so the glyph stays legible over any story content.
    button.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.35];
    button.layer.cornerRadius = 17.0;
    button.tintColor = [UIColor whiteColor];
    button.accessibilityLabel = label;

    UIImageSymbolConfiguration *config =
        [UIImageSymbolConfiguration configurationWithPointSize:15.0 weight:UIImageSymbolWeightSemibold];
    [button setImage:[UIImage systemImageNamed:glyph withConfiguration:config] forState:UIControlStateNormal];
    return button;
}

@interface SCIStoryControls : NSObject
@property (nonatomic, weak) UIButton *eye;
@property (nonatomic, weak) UIViewController *viewer;
+ (instancetype)shared;
- (void)attachTo:(UIViewController *)viewer;
@end

@implementation SCIStoryControls

+ (instancetype)shared {
    static SCIStoryControls *shared;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        shared = [[SCIStoryControls alloc] init];
        [[NSNotificationCenter defaultCenter] addObserver:shared
                                                 selector:@selector(receiptSent:)
                                                     name:SCIStorySeenSentNotification
                                                   object:nil];
    });
    return shared;
}

/// Adds what is switched on and not there yet, and keeps it above the story.
- (void)attachTo:(UIViewController *)viewer {
    UIView *view = viewer.view;
    if (!view) return;
    self.viewer = viewer;

    // Bottom-leading, clear of the reply bar and the progress bars up top. Nothing to override
    // unless receipts are being withheld, so without that there is no eye.
    if ([SCIUtils getBoolPref:@"story_seen_button"] && [SCIUtils getBoolPref:@"no_seen_receipt"]) {
        UIButton *eye = (UIButton *)[view viewWithTag:SCIStorySeenButtonTag];
        if (!eye) {
            eye = SCIStoryControl(SCIStorySeenButtonTag, @"eye.fill", SCILocalized(@"story_seen_mark_skip"));
            [eye addTarget:self action:@selector(markSeen:) forControlEvents:UIControlEventTouchUpInside];
            [view addSubview:eye];
            [self place:eye in:view leading:YES];
        }
        self.eye = eye;
        [view bringSubviewToFront:eye];
    }

    // Bottom-trailing, mirroring it.
    if ([SCIUtils getBoolPref:@"story_download_button"]) {
        UIButton *save = (UIButton *)[view viewWithTag:SCIStoryDownloadButtonTag];
        if (!save) {
            save = SCIStoryControl(SCIStoryDownloadButtonTag, @"arrow.down.to.line", SCILocalized(@"p_story_dl_title"));
            [save addTarget:self action:@selector(save:) forControlEvents:UIControlEventTouchUpInside];
            [view addSubview:save];
            [self place:save in:view leading:NO];
        }
        [view bringSubviewToFront:save];
    }
}

- (void)place:(UIButton *)button in:(UIView *)view leading:(BOOL)leading {
    UILayoutGuide *safe = view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        leading ? [button.leadingAnchor constraintEqualToAnchor:safe.leadingAnchor constant:14.0]
                : [button.trailingAnchor constraintEqualToAnchor:safe.trailingAnchor constant:-14.0],
        [button.bottomAnchor constraintEqualToAnchor:safe.bottomAnchor constant:-72.0],
        [button.widthAnchor constraintEqualToConstant:34.0],
        [button.heightAnchor constraintEqualToConstant:34.0]
    ]];
}

- (void)receiptSent:(NSNotification *)note {
    // Green means the author has been told -- not merely that the button was pressed. It is
    // posted from the uploader, so it cannot appear unless a receipt really went out.
    dispatch_async(dispatch_get_main_queue(), ^{
        UIButton *button = self.eye;
        button.tintColor = [UIColor systemGreenColor];

        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.0 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            button.tintColor = [UIColor whiteColor];
        });
    });
}

- (void)markSeen:(UIButton *)sender {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];

    UIViewController *viewer = SCIStoryViewerOf(sender.superview);

    // Let the receipt for the story on screen through, then move on. The flag is
    // global and momentary: it is put back shortly afterwards so the stories that
    // follow stay private, which is the whole point of the setting.
    storySeenOverrideEnabled = YES;
    SCIStorySeenSyncUploaders();

    [SCIUtils showToastForDuration:1.4 title:SCILocalized(@"story_seen_marked_toast")];

    // Given a moment so the receipt for this story is on its way before the view
    // moves on; advancing instantly can cut it off.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.35 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        id section = SCICurrentStorySection(viewer);

        // Reported, not only logged: whether the eye button could advance at all.
        [SCIDiagnostics recordStoryAdvanceFound:(section != nil)];

        if (section) {
            ((void (*)(id, SEL, NSInteger))objc_msgSend)(section, @selector(advanceToNextItemWithNavigationAction:), 0);
            return;
        }

        SCILogV(@"[Albrhi] No story section controller to advance with");
    });

    // Long enough for the receipt to have been built and sent for this story, short
    // enough that the next one is still covered.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(2.5 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
        storySeenOverrideEnabled = NO;
        SCIStorySeenSyncUploaders();
    });
}

- (void)save:(UIButton *)sender {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];

    [SCIMediaDownloader downloadVisibleStoryInView:sender.superview anchor:sender];
}

@end

/// The story about to be shown: the one object the eye needs to move on, and the answer to the
/// download button's "which story is on screen". Handed to the downloader rather than searched
/// for -- a delegate argument cannot be renamed out from under a hook.
static void SCINoteStory(id controller, id model) {
    sciCurrentStorySection = controller;
    [SCIMediaDownloader noteStorySection:controller model:model];

    // A new story can put views over ours, so they are brought forward again once it is in.
    dispatch_async(dispatch_get_main_queue(), ^{
        UIViewController *viewer = [SCIStoryControls shared].viewer;
        if (viewer) [[SCIStoryControls shared] attachTo:viewer];
    });
}

// The controller 410 to 441 present.
%group SCIgStoryViewer

%hook IGStoryViewerViewController

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [[SCIStoryControls shared] attachTo:(UIViewController *)self];
}

%end

%end

// Those builds send this to the controller itself. 457 does not declare it there, so it is only
// installed where it exists.
%group SCIgStoryViewerDelegate

%hook IGStoryViewerViewController

- (void)fullscreenSectionController:(id)controller willDisplayStoryModel:(id)model {
    %orig;
    SCINoteStory(controller, model);
}

%end

%end

// The rewrite 457 presents.
%group SCIgStoryViewerSwift

%hook IGStoryViewerViewControllerSwift

- (void)viewDidAppear:(BOOL)animated {
    %orig;
    [[SCIStoryControls shared] attachTo:(UIViewController *)self];
}

%end

%end

%group SCIgStoryPresentation

%hook IGStoryViewerStoryPresentationHandler

- (void)fullscreenSectionController:(id)controller willDisplayStoryModel:(id)model {
    %orig;
    SCINoteStory(controller, model);
}

%end

%end

%ctor {
    Class viewer = SCIResolveClass(@"IGStoryViewerViewController");
    if (viewer) {
        %init(SCIgStoryViewer, IGStoryViewerViewController = viewer);
        if (class_getInstanceMethod(viewer, @selector(fullscreenSectionController:willDisplayStoryModel:))) {
            %init(SCIgStoryViewerDelegate, IGStoryViewerViewController = viewer);
        }
    }

    Class swiftViewer = SCIResolveClass(@"IGStoryViewerViewControllerSwift");
    if (swiftViewer) %init(SCIgStoryViewerSwift, IGStoryViewerViewControllerSwift = swiftViewer);

    Class presentation = SCIResolveClass(@"IGStoryViewerStoryPresentationHandler");
    if (presentation) %init(SCIgStoryPresentation, IGStoryViewerStoryPresentationHandler = presentation);
}
