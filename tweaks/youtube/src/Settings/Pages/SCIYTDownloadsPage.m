#import "../SCIYTSettingsRegistry.h"
#import "../SCIYTChecklistRow.h"
#import "../../Prefs.h"
#import "../../Localization/SCILocalize.h"
#import "../../Features/Download/Center/SCIYTDownloadCenter.h"
#import "../../Features/Download/SCIYTDownload.h"

///
/// Downloads.
///
/// Four groups, in the order somebody meets them: how a save starts (the Centre and the
/// buttons), how big and how good it is, what happens when it finishes, and how the saved
/// videos play. The Centre is the first row rather than a setting, because it is the thing
/// someone opening this screen after saving a video came looking for.
///
/// 1.37.0 rebuilt this page. It had fourteen rows in one list, two of which (the 4K pair) were
/// really one question, one of which (the tab bar) belonged to the tab bar page, and two of
/// which (a hold on the picture; the cover written into songs) were features this project had
/// already retreated from and kept a switch for.
///
@interface SCIYTDownloadsPage : NSObject
@end

/// Four, six or eight simultaneous segment downloads, or automatic.
///
/// **The right value is a fact about somebody's network, not about this source.** More connections
/// finish a few-hundred-segment playlist sooner, and Google may throttle a client that opens too
/// many -- which cannot be measured from a build machine. So the question is asked, and an
/// untouched preference behaves exactly as every previous release did: the count is learned from
/// how fast the last downloads went (SCIYTConcurrency). A fixed number overrides that.
static SCIRow *SCIParallelRow(SCIYTSettingsHostController *host) {
    NSArray<NSNumber *> *values = @[@0, @4, @6, @8];
    NSUInteger current = [values indexOfObject:@(SCIPrefNumber(SCIPrefParallel))];

    return [SCIRow choiceRow:SCILocalized(@"set_parallel")
                      symbol:@"square.stack.3d.down.right"
                     options:@[SCILocalized(@"set_parallel_auto"), @"4", @"6", @"8"]
                    selected:current == NSNotFound ? 0 : current
                      footer:SCILocalized(@"set_parallel_note")
                        host:host
                      choose:^(NSUInteger index) {
        NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
        if (index == 0) [defaults removeObjectForKey:SCIPrefParallel];
        else [defaults setInteger:values[index].integerValue forKey:SCIPrefParallel];
    }];
}

@implementation SCIYTDownloadsPage

/// What the 1440p / 4K row says about itself, from the two switches behind it.
///
/// One question with three answers is one row. Two switches meant the second only made sense when
/// the first was on, and a screen that lets you set "convert" while "offer" is off is a screen
/// that lets you configure something that will never happen.
typedef NS_ENUM(NSInteger, SCIHiRes) { SCIHiResOff = 0, SCIHiResAV1, SCIHiResHEVC };

static SCIHiRes SCICurrentHiRes(void) {
    if (!SCIPrefEnabled(SCIPrefOffer4K)) return SCIHiResOff;
    return SCIPrefEnabled(SCIPrefConvertAV1) ? SCIHiResHEVC : SCIHiResAV1;
}

static NSString *SCIHiResLabel(SCIHiRes value) {
    switch (value) {
        case SCIHiResOff:  return SCILocalized(@"hires_off");
        case SCIHiResAV1:  return SCILocalized(@"hires_av1");
        case SCIHiResHEVC: return SCILocalized(@"hires_hevc");
    }
    return @"";
}

+ (void)load {
    [SCIYTSettingsRegistry registerPageWithOrder:10
                                     titleKey:@"page_downloads"
                                    detailKey:@"page_downloads_note"
                                       symbol:@"arrow.down"
                                        color:UIColor.systemRedColor
                                      builder:^NSArray<SCISection *> *(SCIYTSettingsHostController *host) {
        // How a save starts.
        SCISection *start = [[SCISection alloc] init];
        start.title = SCILocalized(@"section_dl_start");
        start.footer = SCILocalized(@"section_dl_start_note");
        start.rows = @[
            [SCIRow disclosureRow:SCILocalized(@"set_open_centre")
                           detail:nil
                           symbol:@"arrow.down.circle.fill"
                           action:^{ [SCIYTDownloadCenter present]; }],
            // The way in that does not depend on any button being where it was: settings.
            [SCIRow disclosureRow:SCILocalized(@"dl_row")
                           detail:SCILocalized(@"dl_row_note")
                           symbol:@"play.rectangle"
                           action:^{ [SCIYTDownload presentFrom:host]; }],
            [SCIRow switchRow:SCILocalized(@"set_native_download")
                       detail:SCILocalized(@"set_native_download_note")
                       symbol:@"arrow.down.circle"
                      prefKey:SCIPrefNativeDownload],
            [SCIRow switchRow:SCILocalized(@"set_action_row")
                       detail:SCILocalized(@"set_action_row_note")
                       symbol:@"square.and.arrow.down.on.square"
                      prefKey:SCIPrefActionRowButton],
            [SCIRow switchRow:SCILocalized(@"overlay_button_title")
                       detail:SCILocalized(@"overlay_button_note")
                       symbol:@"arrow.down.to.line"
                      prefKey:SCIPrefOverlayButton],
            [SCIRow switchRow:SCILocalized(@"set_shorts_button")
                       detail:SCILocalized(@"set_shorts_button_note")
                       symbol:@"play.rectangle.on.rectangle"
                      prefKey:SCIPrefShortsButton],
        ];

        // How big and how good.
        SCISection *size = [[SCISection alloc] init];
        size.title = SCILocalized(@"section_dl_size");
        size.rows = @[
            [SCIRow choiceRow:SCILocalized(@"set_hires")
                       symbol:@"4k.tv"
                      options:@[SCIHiResLabel(SCIHiResOff), SCIHiResLabel(SCIHiResAV1), SCIHiResLabel(SCIHiResHEVC)]
                     selected:(NSUInteger)SCICurrentHiRes()
                       footer:SCILocalized(@"set_hires_note")
                         host:host
                       choose:^(NSUInteger index) {
                           NSUserDefaults *defaults = [NSUserDefaults standardUserDefaults];
                           [defaults setBool:(index != SCIHiResOff) forKey:SCIPrefOffer4K];
                           [defaults setBool:(index == SCIHiResHEVC) forKey:SCIPrefConvertAV1];
                       }],
            SCIParallelRow(host),
        ];

        // When it finishes.
        SCISection *after = [[SCISection alloc] init];
        after.title = SCILocalized(@"section_dl_after");
        after.rows = @[
            [SCIRow switchRow:SCILocalized(@"set_auto_photos")
                       detail:SCILocalized(@"set_auto_photos_note")
                       symbol:@"photo.on.rectangle"
                      prefKey:SCIPrefAutoPhotos],
            [SCIRow switchRow:SCILocalized(@"set_tidy_photos")
                       detail:SCILocalized(@"set_tidy_photos_note")
                       symbol:@"tray.and.arrow.up"
                      prefKey:SCIPrefTidyAfterPhotos],
            [SCIRow switchRow:SCILocalized(@"set_finish_notice")
                       detail:SCILocalized(@"set_finish_notice_note")
                       symbol:@"bell.badge"
                      prefKey:SCIPrefFinishNotice],
        ];

        // Saved videos, once they are saved.
        SCISection *library = [[SCISection alloc] init];
        library.title = SCILocalized(@"section_dl_library");
        library.rows = @[
            [SCIRow switchRow:SCILocalized(@"set_lock_skip")
                       detail:SCILocalized(@"set_lock_skip_note")
                       symbol:@"lock.iphone"
                      prefKey:SCIPrefLockScreenSkip],
            [SCIRow switchRow:SCILocalized(@"set_player_gestures")
                       detail:SCILocalized(@"set_player_gestures_note")
                       symbol:@"hand.draw"
                      prefKey:SCIPrefPlayerGestures],
            [SCIRow switchRow:SCILocalized(@"set_one_player")
                       detail:SCILocalized(@"set_one_player_note")
                       symbol:@"speaker.slash"
                      prefKey:SCIPrefOnePlayer],
        ];

        return @[start, size, after, library];
    }];
}

@end
