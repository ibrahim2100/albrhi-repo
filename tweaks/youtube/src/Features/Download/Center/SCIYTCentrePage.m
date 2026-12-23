#import "SCIYTCentrePage.h"
#import "../../../Tweak.h"
#import "SCIYTDownloadList.h"
#import "SCIYTMiniPlayer.h"
#import "SCIYTPlayer.h"
#import "SCIYTJob.h"
#import "SCIYTLibrary.h"
#import "SCIYTPlaylistSheet.h"
#import "../../../Localization/SCILocalize.h"


@interface SCIYTCentrePage () <UISearchResultsUpdating>
@property (nonatomic, strong) NSArray<SCIYTDownloadList *> *lists;
@property (nonatomic, strong) SCIYTDownloadList *showing;
@property (nonatomic, strong) UISegmentedControl *sections;
@property (nonatomic, strong) UILabel *summary;
@property (nonatomic, strong) UIBarButtonItem *sortItem;
@property (nonatomic) BOOL dismissable;
@property (nonatomic, strong) SCIYTMiniPlayer *mini;
@property (nonatomic, strong) NSLayoutConstraint *miniHeight;
@property (nonatomic, strong) NSArray<NSLayoutConstraint *> *listConstraints;
@end

@implementation SCIYTCentrePage

- (instancetype)initWithDismissButton:(BOOL)dismissable {
    if ((self = [super initWithNibName:nil bundle:nil])) {
        _dismissable = dismissable;
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = SCILocalized(@"dl_centre_title");

    // Dark like the player it opens, whatever YouTube is set to; the colours below are the
    // system's own dark ones rather than hand-picked greys.
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.navigationController.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.view.backgroundColor = UIColor.systemBackgroundColor;
    self.view.tintColor = SCIAccent();
    self.navigationController.navigationBar.tintColor = SCIAccent();

    self.navigationController.navigationBar.prefersLargeTitles = NO;
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;

    // Video, Shorts, Audio -- video and Shorts are the same SCIYTJobKind and split only by
    // the isShort flag set at the moment a download starts, see SCIYTJob.h. Audio has no
    // Shorts split of its own.
    self.lists = @[[[SCIYTDownloadList alloc] initWithKind:SCIYTJobKindVideo shorts:NO],
                   [[SCIYTDownloadList alloc] initWithKind:SCIYTJobKindVideo shorts:YES],
                   [[SCIYTDownloadList alloc] initWithKind:SCIYTJobKindAudio shorts:NO]];

    [self buildHeader];

    UISearchController *search = [[UISearchController alloc] initWithSearchResultsController:nil];
    search.searchResultsUpdater = self;
    search.obscuresBackgroundDuringPresentation = NO;
    search.searchBar.placeholder = SCILocalized(@"dl_search_field");
    self.navigationItem.searchController = search;
    self.navigationItem.hidesSearchBarWhenScrolling = NO;
    // At the top, where it cannot end up under the tab bar.
    if (@available(iOS 16.0, *)) self.navigationItem.preferredSearchBarPlacement = UINavigationItemSearchBarPlacementStacked;
    self.definesPresentationContext = YES;

    // A playlist, downloaded whole: its own button, because the video's download button
    // belongs to a video and a playlist is not one.
    UIBarButtonItem *playlist =
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"text.badge.plus"]
                                         style:UIBarButtonItemStylePlain
                                        target:self
                                        action:@selector(addPlaylist)];
    playlist.accessibilityLabel = SCILocalized(@"pl_title");

    self.sortItem = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"arrow.up.arrow.down"]
                                                      menu:[self sortMenu:SCIYTListSortNewest]];
    self.sortItem.accessibilityLabel = SCILocalized(@"dl_sort");

    if (self.dismissable) {
        self.navigationItem.leftBarButtonItem =
            [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemClose
                                                          target:self
                                                          action:@selector(close)];
    }
    self.navigationItem.rightBarButtonItems = @[playlist, self.sortItem];

    [self buildMiniPlayer];
    [self show:self.lists.firstObject];

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(recount)
                                                 name:SCIYTLibraryDidChangeNotification
                                               object:nil];
    [self recount];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)addPlaylist {
    [SCIYTPlaylistSheet presentFrom:self];
}

/// Which kind, and underneath it how much is there.
- (void)buildHeader {
    self.sections = [[UISegmentedControl alloc] initWithItems:@[SCILocalized(@"dl_kind_video"),
                                                                SCILocalized(@"dl_kind_shorts"),
                                                                SCILocalized(@"dl_kind_audio")]];
    self.sections.selectedSegmentIndex = 0;
    [self.sections addTarget:self action:@selector(sectionChanged) forControlEvents:UIControlEventValueChanged];

    self.summary = [[UILabel alloc] init];
    self.summary.font = [UIFont preferredFontForTextStyle:UIFontTextStyleFootnote];
    self.summary.textColor = UIColor.secondaryLabelColor;
    self.summary.textAlignment = NSTextAlignmentNatural;

    for (UIView *view in @[self.sections, self.summary]) {
        view.translatesAutoresizingMaskIntoConstraints = NO;
        [self.view addSubview:view];
    }

    [NSLayoutConstraint activateConstraints:@[
        [self.sections.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor constant:8],
        [self.sections.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:16],
        [self.sections.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-16],
        [self.summary.topAnchor constraintEqualToAnchor:self.sections.bottomAnchor constant:10],
        [self.summary.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor constant:18],
        [self.summary.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor constant:-18],
    ]];
}

- (void)sectionChanged {
    NSInteger index = self.sections.selectedSegmentIndex;
    if (index < 0 || index >= (NSInteger)self.lists.count) return;
    [[[UISelectionFeedbackGenerator alloc] init] selectionChanged];
    [self show:self.lists[(NSUInteger)index]];
    [self recount];
}

/// The line under the switcher: how many of this kind, and the room they take.
- (void)recount {
    long long bytes = 0;
    NSArray<SCIYTJob *> *jobs = [self.showing everything];
    for (SCIYTJob *job in jobs) bytes += job.bytes;

    self.summary.text = !jobs.count ? @"" : [NSString stringWithFormat:SCILocalized(@"dl_summary"), (unsigned long)jobs.count,
        [NSByteCountFormatter stringFromByteCount:bytes countStyle:NSByteCountFormatterCountStyleFile]];
}

- (UIMenu *)sortMenu:(SCIYTListSort)chosen {
    NSArray<NSString *> *keys = @[@"dl_sort_newest", @"dl_sort_largest", @"dl_sort_name"];
    NSMutableArray<UIAction *> *actions = [NSMutableArray array];

    __weak __typeof(self) weakSelf = self;
    for (NSUInteger i = 0; i < keys.count; i++) {
        UIAction *action = [UIAction actionWithTitle:SCILocalized(keys[i]) image:nil identifier:nil
                                             handler:^(__unused UIAction *picked) {
            for (SCIYTDownloadList *list in weakSelf.lists) list.sort = (SCIYTListSort)i;
            weakSelf.sortItem.menu = [weakSelf sortMenu:(SCIYTListSort)i];
        }];
        action.state = (SCIYTListSort)i == chosen ? UIMenuElementStateOn : UIMenuElementStateOff;
        [actions addObject:action];
    }
    return [UIMenu menuWithTitle:SCILocalized(@"dl_sort") children:actions];
}

- (void)updateSearchResultsForSearchController:(UISearchController *)search {
    for (SCIYTDownloadList *list in self.lists) list.filter = search.searchBar.text;
}

/// What the tab bar covers, given to the safe area so the lists scroll under the glass and the
/// mini player and everything else sit above it.
- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];

    UIView *bar = self.barView;
    UIViewController *host = self.navigationController ?: self;
    if (!bar.window || !host.view.window) return;

    CGRect over = [bar convertRect:bar.bounds toView:host.view];
    CGFloat covered = CGRectGetMaxY(host.view.bounds) - CGRectGetMinY(over);
    // The device's own inset is already counted.
    CGFloat extra = MAX(0, covered - host.view.window.safeAreaInsets.bottom);

    // Only when it changes: this runs on every layout pass, and setting it asks for another.
    if (fabs(host.additionalSafeAreaInsets.bottom - extra) > 0.5) {
        host.additionalSafeAreaInsets = UIEdgeInsetsMake(0, 0, extra, 0);
    }
}

/// The strip along the bottom, and the room it takes from the list.
///
/// Added to the page rather than to each list, because the lists are swapped and a bar that
/// belonged to one would vanish on switching to the other while its music kept playing.
- (void)buildMiniPlayer {
    self.mini = [[SCIYTMiniPlayer alloc] initWithFrame:CGRectZero];
    self.mini.translatesAutoresizingMaskIntoConstraints = NO;
    [self.view addSubview:self.mini];

    self.miniHeight = [self.mini.heightAnchor constraintEqualToConstant:0];

    [NSLayoutConstraint activateConstraints:@[
        [self.mini.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.mini.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.mini.bottomAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.bottomAnchor],
        self.miniHeight,
    ]];

    // The list gets its last rows back when the bar goes away. A strip overlapping the final
    // row is the sort of thing that is invisible until the row you want is the last one.
    __weak __typeof(self) weakSelf = self;
    self.mini.miniPlayerVisibilityChanged = ^(BOOL visible) {
        weakSelf.miniHeight.constant = visible ? 62 : 0;
        [weakSelf inset:visible ? 62 : 0];
    };

    // Applied once here as well. The bar decides whether to show itself while it is being
    // built, which is before this block exists to be told -- so opening the Centre with
    // something already playing would leave a bar of no height with music coming out of it.
    BOOL playing = [SCIYTPlayer isActive];
    self.miniHeight.constant = playing ? 62 : 0;
    [self inset:playing ? 62 : 0];
}

- (void)inset:(CGFloat)bottom {
    for (SCIYTDownloadList *list in self.lists) {
        UIEdgeInsets insets = list.tableView.contentInset;
        insets.bottom = bottom;
        list.tableView.contentInset = insets;
        list.tableView.verticalScrollIndicatorInsets = insets;
    }
}

- (void)close {
    [self dismissViewControllerAnimated:YES completion:nil];
}

/// Swaps which list is on screen, as a proper child.
///
/// Containment and not just -addSubview:, because a list is a view controller with a table
/// that wants to know when it appeared -- added as a bare view it never receives that, and
/// the rows come back stale after the first switch.
- (void)show:(SCIYTDownloadList *)list {
    if (self.showing == list) return;

    if (self.showing) {
        [self.showing willMoveToParentViewController:nil];
        [self.showing.view removeFromSuperview];
        [self.showing removeFromParentViewController];
    }

    if (self.listConstraints) [NSLayoutConstraint deactivateConstraints:self.listConstraints];

    [self addChildViewController:list];
    list.view.translatesAutoresizingMaskIntoConstraints = NO;

    // Under the mini bar, which was added first and would otherwise end up behind every list
    // swapped in after it -- playing, tappable in theory, and invisible.
    if (self.mini) {
        [self.view insertSubview:list.view belowSubview:self.mini];
    } else {
        [self.view addSubview:list.view];
    }

    self.listConstraints = @[
        [list.view.topAnchor constraintEqualToAnchor:self.summary.bottomAnchor constant:6],
        [list.view.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [list.view.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [list.view.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
    ];
    [NSLayoutConstraint activateConstraints:self.listConstraints];

    [list didMoveToParentViewController:self];

    self.showing = list;
}

@end
