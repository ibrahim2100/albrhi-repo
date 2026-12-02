//
//  SCITTReport.m
//  Albrhi for TikTok
//
//  The Status report: the screen and the copied text from one list.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTReport.h"
#import "SCITTBadge.h"
#import "../Tweak.h"
#import "../Prefs.h"
#import "../Localization/SCILocalize.h"
#import "../Diagnostics/SCITTDiagnostics.h"
#import "../Features/Extras/SCITTExtras.h"
#import "../Features/Region/SCITTRegion.h"
#import "../Features/Profile/SCITTProfileBackground.h"
#import "../Features/Profile/SCITTAvatarSave.h"
#import "../Features/Browse/SCITTBrowse.h"
#import "../Features/Browse/SCITTLinks.h"
#import "../Features/Clean/SCITTClean.h"
#import "../Features/Search/SCITTSearchHistory.h"
#import "../Features/Comments/SCITTComments.h"
#import "../Features/Copy/SCITTCopyMenu.h"
#import "../Features/Copy/SCITTHold.h"
#import "../Features/Storage/SCITTCache.h"
#import "../Features/Speed/SCITTSpeed.h"
#import "../Features/Lock/SCITTAppLock.h"
#import "../Features/Feed/SCITTFeedFilters.h"
#import "../Features/Messages/SCITTReadAlert.h"
#import "../Features/Messages/SCITTMessages.h"
#import "../Features/Audio/SCITTAudioSave.h"
#import "../Features/Budget/SCITTBudget.h"
#import "shared/src/SCISafeLaunch.h"
#import "../Features/Profile/SCITTExactCounts.h"
#import "../Features/Interface/SCITTKeyboard.h"
#import "SCITTSettingsEntry.h"
#import "SCITTRowIcon.h"
#import "../Features/Media/SCITTMedia.h"
#import "../Features/Download/SCITTWatermark.h"
#import "../Features/Download/SCITTPlaybackProbe.h"
#import "../Features/Download/SCITTDownload.h"
#import "../Features/Button/SCITTButton.h"
#import "../Features/Interface/SCITTProgressBar.h"
#import "../Features/Confirm/SCITTConfirm.h"

static NSString *const kSCIRowTitle = @"title";
static NSString *const kSCIRowValue = @"value";
static NSString *const kSCIRowIcon = @"icon";
static NSString *const kSCIRowColor = @"color";

/// A row whose value is a runtime dump rather than a finding.
static NSString *const kSCIRowHeavy = @"heavy";
static NSString *const kSCISectionTitle = @"section";
static NSString *const kSCISectionRows = @"rows";

@interface SCITTReport ()
/// The sections as they were when this screen was last refreshed.
@property (nonatomic, strong) NSArray<NSDictionary *> *snapshot;
@end

@implementation SCITTReport

static NSDictionary *SCIRow(NSString *title, NSString *value, NSString *icon, UIColor *color) {
    return @{
        kSCIRowTitle: title ?: @"?",
        kSCIRowValue: value ?: @"—",
        kSCIRowIcon: icon ?: @"circle",
        kSCIRowColor: color ?: [UIColor systemGrayColor],
    };
}

static NSDictionary *SCIHeavyRow(NSString *title, NSString *value, NSString *icon, UIColor *color) {
    NSMutableDictionary *row = [SCIRow(title, value, icon, color) mutableCopy];
    row[kSCIRowHeavy] = @YES;
    return row;
}

/// Read live, every time, so nothing on this screen can be a value from an earlier launch.
+ (NSArray<NSDictionary *> *)sections {
    return @[
        @{
            kSCISectionTitle: SCILocalized(@"section_overview"),
            kSCISectionRows: @[
                SCIRow(SCILocalized(@"status_gate"),
                       [NSString stringWithFormat:@"%@ | safe launch: %@", SCIPanelAllowsThisApp() ? SCILocalized(@"gate_on") : SCILocalized(@"gate_off"), SCISafeLaunchReport()],
                       @"switch.2", [UIColor systemGrayColor]),
                SCIRow(SCILocalized(@"diag_ads"), [SCITTDiagnostics adFilterState],
                       @"nosign", [UIColor systemRedColor]),
                SCIRow(SCILocalized(@"status_button"), SCITTButtonReport(),
                       @"arrow.down.circle.fill", SCIAccent()),
                SCIRow(SCILocalized(@"status_download"), SCITTDownloadReport(),
                       @"square.and.arrow.down", SCIAccent()),
                SCIRow(SCILocalized(@"status_progress_bar"), SCITTProgressBarReport(),
                       @"slider.horizontal.below.rectangle", [UIColor systemBlueColor]),
                SCIRow(SCILocalized(@"status_confirm"), SCITTConfirmReport(),
                       @"hand.raised.fill", [UIColor systemRedColor]),
            ],
        },
        @{
            kSCISectionTitle: SCILocalized(@"section_quality"),
            kSCISectionRows: @[
                SCIRow(SCILocalized(@"status_gears"), [SCITTMedia gearLadder],
                       @"square.stack.3d.up", [UIColor systemOrangeColor]),
                SCIRow(SCILocalized(@"status_measured"), SCITTMeasuredReport(),
                       @"ruler", [UIColor systemGreenColor]),
                SCIRow(SCILocalized(@"status_video_date"), SCITTDateReport(),
                       @"calendar", [UIColor systemIndigoColor]),
                SCIRow(SCILocalized(@"status_extras"), SCITTExtrasReport(),
                       @"square.grid.2x2", [UIColor systemIndigoColor]),
                SCIRow(SCILocalized(@"status_region"), SCITTRegionReport(),
                       @"globe", [UIColor systemTealColor]),
                SCIRow(SCILocalized(@"status_profile_bg"), SCITTProfileBackgroundReport(),
                       @"photo.on.rectangle", [UIColor systemTealColor]),
                SCIRow(SCILocalized(@"status_browse"), SCITTBrowseReport(),
                       @"safari", [UIColor systemBlueColor]),
                SCIRow(SCILocalized(@"status_clean"), SCITTCleanReport(),
                       @"sparkles", [UIColor systemPurpleColor]),
                SCIRow(SCILocalized(@"status_search_history"), SCITTSearchHistoryReport(),
                       @"magnifyingglass", [UIColor systemIndigoColor]),
                SCIRow(SCILocalized(@"status_comments"), SCITTCommentsReport(),
                       @"text.bubble", [UIColor systemTealColor]),
                SCIRow(SCILocalized(@"status_cache"), SCITTCacheReport(),
                       @"internaldrive", [UIColor systemGreenColor]),
                SCIRow(SCILocalized(@"status_links"), SCITTLinksReport(),
                       @"safari", [UIColor systemBlueColor]),
                SCIRow(SCILocalized(@"status_copy"), [NSString stringWithFormat:@"%@ | %@", SCITTCopyReport(), SCITTHoldReport()],
                       @"doc.on.doc", [UIColor systemBlueColor]),
                SCIRow(SCILocalized(@"status_avatar"), SCITTAvatarSaveReport(),
                       @"person.crop.circle", [UIColor systemBlueColor]),
                SCIRow(SCILocalized(@"status_speed"), SCITTSpeedReport(),
                       @"speedometer", [UIColor systemIndigoColor]),
                SCIRow(SCILocalized(@"status_lock"), SCITTAppLockReport(),
                       @"lock.fill", [UIColor systemIndigoColor]),
                SCIRow(SCILocalized(@"status_feed_filters"), SCITTFeedFiltersReport(),
                       @"line.3.horizontal.decrease.circle", [UIColor systemRedColor]),
                SCIRow(SCILocalized(@"status_read_alert"), SCITTReadAlertReport(),
                       @"bell.badge.fill", [UIColor systemTealColor]),
                SCIRow(SCILocalized(@"status_messages"), SCITTMessagesReport(),
                       @"message.fill", [UIColor systemTealColor]),
                SCIRow(SCILocalized(@"status_budget"), SCITTBudgetReport(),
                       @"hourglass", [UIColor systemOrangeColor]),
                SCIRow(SCILocalized(@"status_audio"), SCITTAudioReport(),
                       @"waveform", [UIColor systemIndigoColor]),
                SCIRow(SCILocalized(@"status_exact_counts"), SCITTExactCountsReport(),
                       @"number.circle.fill", [UIColor systemIndigoColor]),
                SCIRow(SCILocalized(@"status_keyboard"), SCITTKeyboardReport(),
                       @"keyboard.fill", [UIColor systemGrayColor]),
                SCIRow(SCILocalized(@"status_settings_entry"), SCITTSettingsEntryReport(),
                       @"gearshape.fill", [UIColor systemGrayColor]),
                SCIRow(SCILocalized(@"status_watermark"), SCITTWatermarkReport(),
                       @"drop.fill", [UIColor systemCyanColor]),
                SCIRow(SCILocalized(@"status_playback"), SCITTPlaybackReport(),
                       @"waveform", [UIColor systemPurpleColor]),
            ],
        },
        @{
            kSCISectionTitle: SCILocalized(@"section_resolution"),
            kSCISectionRows: @[
                SCIRow(SCILocalized(@"status_media_resolve"), [SCITTMedia lastAttemptState],
                       @"link", [UIColor systemPurpleColor]),
                SCIRow(SCILocalized(@"status_photos"), [SCITTMedia photoReport],
                       @"photo.stack", [UIColor systemPinkColor]),
                SCIHeavyRow(SCILocalized(@"status_cell_accessors"),
                       [SCITTMedia accessorsOnClassNamed:@"AWEFeedViewTemplateCell" matching:@[]],
                       @"rectangle.on.rectangle", [UIColor systemPurpleColor]),
                SCIHeavyRow(SCILocalized(@"status_media_candidates"),
                       [SCITTMedia candidateAccessorsOnAwemeModel],
                       @"magnifyingglass", [UIColor systemPurpleColor]),
                SCIHeavyRow(SCILocalized(@"status_video_accessors"),
                       [SCITTMedia accessorsOnClassNamed:@"AWEVideoModel"
                                                matching:@[@"url", @"URL", @"addr", @"Addr",
                                                           @"bitrate", @"bitRate", @"uri", @"URI",
                                                           @"play", @"download"]],
                       @"film", [UIColor systemPurpleColor]),
            ],
        },
        @{
            kSCISectionTitle: SCILocalized(@"section_protection"),
            kSCISectionRows: @[
                SCIRow(SCILocalized(@"diag_bypass"), [SCITTDiagnostics bypassState],
                       @"shield.lefthalf.filled", [UIColor systemIndigoColor]),
                SCIRow(SCILocalized(@"diag_privacy"), [SCITTDiagnostics privacyState],
                       @"eye.slash.fill", [UIColor systemTealColor]),
            ],
        },
    ];
}

+ (NSString *)reportText {
    NSMutableString *report = [NSMutableString string];
    [report appendFormat:@"Albrhi for TikTok %@\n", SCIVersionString];
    [report appendFormat:@"app %@\n",
        [[NSBundle mainBundle] objectForInfoDictionaryKey:@"CFBundleShortVersionString"] ?: @"?"];

    NSUInteger skipped = 0;
    for (NSDictionary *section in [self sections]) {
        [report appendFormat:@"\n== %@ ==\n", section[kSCISectionTitle]];
        for (NSDictionary *row in section[kSCISectionRows]) {
            if ([row[kSCIRowHeavy] boolValue]) { skipped++; continue; }
            [report appendFormat:@"%@: %@\n", row[kSCIRowTitle], row[kSCIRowValue]];
        }
    }

    if (skipped) {
        [report appendFormat:@"\n(%lu class dump(s) left out — Copy everything includes them)\n",
            (unsigned long)skipped];
    }

    return report;
}

/// Everything, class dumps included. What the second Copy button sends.
+ (NSString *)fullReportText {
    NSMutableString *report = [NSMutableString stringWithString:[self reportText]];

    for (NSDictionary *section in [self sections]) {
        for (NSDictionary *row in section[kSCISectionRows]) {
            if (![row[kSCIRowHeavy] boolValue]) continue;
            [report appendFormat:@"\n== %@ ==\n%@\n", row[kSCIRowTitle], row[kSCIRowValue]];
        }
    }

    return report;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    self.title = SCILocalized(@"report_title");
    self.navigationItem.rightBarButtonItems = @[
        [[UIBarButtonItem alloc] initWithTitle:SCILocalized(@"copy_report")
                                         style:UIBarButtonItemStyleDone
                                        target:self
                                        action:@selector(copyReport)],
        [[UIBarButtonItem alloc] initWithTitle:SCILocalized(@"copy_report_all")
                                         style:UIBarButtonItemStylePlain
                                        target:self
                                        action:@selector(copyFullReport)],
    ];

    self.tableView.rowHeight = UITableViewAutomaticDimension;
    self.tableView.estimatedRowHeight = 72;
    self.tableView.sectionHeaderTopPadding = 0;

    UIRefreshControl *refresh = [[UIRefreshControl alloc] init];
    [refresh addTarget:self action:@selector(pulled) forControlEvents:UIControlEventValueChanged];
    self.refreshControl = refresh;
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self refresh];
}

- (void)refresh {
    self.snapshot = [SCITTReport sections];
    [self.tableView reloadData];
}

- (void)pulled {
    [self refresh];
    [self.refreshControl endRefreshing];
}

- (void)copyFullReport {
    [UIPasteboard generalPasteboard].string = [SCITTReport fullReportText];
    [self confirmCopied];
}

- (void)copyReport {
    [UIPasteboard generalPasteboard].string = [SCITTReport reportText];
    [self confirmCopied];
}

- (void)confirmCopied {

    UIImpactFeedbackGenerator *haptic =
        [[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleMedium];
    [haptic impactOccurred];

    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:nil
                                           message:SCILocalized(@"report_copied")
                                    preferredStyle:UIAlertControllerStyleAlert];
    [self presentViewController:alert animated:YES completion:nil];

    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(0.9 * NSEC_PER_SEC)),
                   dispatch_get_main_queue(), ^{
        [alert dismissViewControllerAnimated:YES completion:nil];
    });
}

#pragma mark - Table

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return (NSInteger)self.snapshot.count;
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section < 0 || section >= (NSInteger)self.snapshot.count) return 0;
    return (NSInteger)[self.snapshot[(NSUInteger)section][kSCISectionRows] count];
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section < 0 || section >= (NSInteger)self.snapshot.count) return nil;
    return self.snapshot[(NSUInteger)section][kSCISectionTitle];
}

- (UITableViewCell *)tableView:(UITableView *)tableView
         cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell =
        [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.selectionStyle = UITableViewCellSelectionStyleNone;

    if (indexPath.section >= (NSInteger)self.snapshot.count) return cell;
    NSArray *rows = self.snapshot[(NSUInteger)indexPath.section][kSCISectionRows];
    if (indexPath.row >= (NSInteger)rows.count) return cell;

    NSDictionary *row = rows[(NSUInteger)indexPath.row];

    NSString *value = row[kSCIRowValue];
    if ([row[kSCIRowHeavy] boolValue]) {
        NSUInteger count = [[value componentsSeparatedByString:@", "] count];
        value = [NSString stringWithFormat:SCILocalized(@"status_heavy_summary"),
                 (unsigned long)count];
    }

    cell.textLabel.text = row[kSCIRowTitle];
    cell.textLabel.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];
    cell.detailTextLabel.text = value;
    cell.detailTextLabel.numberOfLines = 0;
    cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    cell.imageView.image = SCITTRowIcon(row[kSCIRowIcon]);
    cell.imageView.tintColor = [UIColor labelColor];

    return cell;
}

@end
