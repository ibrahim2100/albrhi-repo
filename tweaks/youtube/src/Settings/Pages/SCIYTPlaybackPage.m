#import "../SCIYTSettingsRegistry.h"
#import "../SCIYTChecklistRow.h"
#import "../../Prefs.h"
#import "../../Localization/SCILocalize.h"

///
/// The player: what keeps going, how far a tap jumps, how fast it may run, and the highest
/// quality it may ask for.
///
/// Quality used to be a page of its own with three rows. A page is a place to go to, and three
/// rows are not worth the trip -- they sit under Player now, where somebody changing how a video
/// plays already is. The caps stay two rows and not one "data saver" switch because the two
/// connections are not one decision: a phone on home Wi-Fi and the same phone on a metered plan
/// abroad want different answers, and a single switch makes you choose which to be wrong about.
///
@interface SCIYTPlaybackPage : NSObject
@end

/// The intervals offered, with zero meaning "whatever YouTube does".
///
/// Seconds and not menu positions, for the same reason the quality caps are resolutions:
/// reordering this list must never quietly change what somebody chose.
static NSArray<NSNumber *> *SCISeekChoices(void) {
    return @[@0, @5, @10, @15, @30, @45, @60];
}

static NSString *SCISeekLabel(NSInteger seconds) {
    if (seconds <= 0) return SCILocalized(@"seek_default");
    return [NSString stringWithFormat:SCILocalized(@"seek_seconds_format"), (long)seconds];
}

/// The ceilings offered, highest first, with "no limit" as the default.
///
/// Real resolutions, not menu positions: the stored value is 1080 rather than "the third one
/// down", so reordering this list can never quietly change what someone chose.
static NSArray<NSNumber *> *SCIQualityCaps(void) {
    return @[@0, @2160, @1440, @1080, @720, @480, @360, @144];
}

static NSString *SCIQualityLabel(NSInteger cap) {
    if (cap <= 0) return SCILocalized(@"quality_auto");
    return [NSString stringWithFormat:SCILocalized(@"quality_cap_format"), (long)cap];
}

/// A row showing one stored number, opening the list to choose it from.
static SCIRow *SCINumberChoice(NSString *title, NSString *symbol, NSString *footer, NSString *key,
                               NSArray<NSNumber *> *values, NSString *(*label)(NSInteger),
                               SCIYTSettingsHostController *host) {
    NSMutableArray<NSString *> *titles = [NSMutableArray array];
    for (NSNumber *value in values) [titles addObject:label(value.integerValue)];

    NSUInteger current = [values indexOfObject:@(SCIPrefNumber(key))];
    return [SCIRow choiceRow:title
                      symbol:symbol
                     options:titles
                    selected:current == NSNotFound ? 0 : current
                      footer:footer
                        host:host
                      choose:^(NSUInteger index) {
        [[NSUserDefaults standardUserDefaults] setInteger:values[index].integerValue forKey:key];
    }];
}

@implementation SCIYTPlaybackPage

+ (void)load {
    [SCIYTSettingsRegistry registerPageWithOrder:20
                                     titleKey:@"page_playback"
                                    detailKey:@"page_playback_note"
                                       symbol:@"play.fill"
                                        color:UIColor.systemBlueColor
                                      builder:^NSArray<SCISection *> *(SCIYTSettingsHostController *host) {
        SCISection *player = [[SCISection alloc] init];
        player.title = SCILocalized(@"section_player");
        player.rows = @[
            [SCIRow switchRow:SCILocalized(@"background_playback")
                       detail:SCILocalized(@"background_playback_note")
                       symbol:@"speaker.wave.2.fill"
                      prefKey:SCIPrefBackgroundPlay],
            [SCIRow switchRow:SCILocalized(@"fix_playback_errors")
                       detail:SCILocalized(@"fix_playback_errors_note")
                       symbol:@"arrow.clockwise.circle.fill"
                      prefKey:SCIPrefFixPlaybackErrors],
            [SCIRow switchRow:SCILocalized(@"offer_watch_on_error")
                       detail:SCILocalized(@"offer_watch_on_error_note")
                       symbol:@"play.rectangle.on.rectangle.fill"
                      prefKey:SCIPrefOfferWatch],
            [SCIRow switchRow:SCILocalized(@"native_pip")
                       detail:SCILocalized(@"native_pip_note")
                       symbol:@"pip.fill"
                      prefKey:SCIPrefNativePIP],
            SCINumberChoice(SCILocalized(@"seek_seconds"), @"goforward", SCILocalized(@"seek_seconds_note"),
                            SCIPrefSeekSeconds, SCISeekChoices(), SCISeekLabel, host),
            [SCIRow switchRow:SCILocalized(@"extra_speeds")
                       detail:SCILocalized(@"extra_speeds_note")
                       symbol:@"gauge.high"
                      prefKey:SCIPrefExtraSpeeds],
        ];

        SCISection *quality = [[SCISection alloc] init];
        quality.title = SCILocalized(@"section_quality");
        quality.footer = SCILocalized(@"set_cap_note");
        quality.rows = @[
            SCINumberChoice(SCILocalized(@"set_cap_wifi"), @"wifi", SCILocalized(@"set_cap_note"),
                            SCIPrefCapWiFi, SCIQualityCaps(), SCIQualityLabel, host),
            SCINumberChoice(SCILocalized(@"set_cap_cellular"), @"antenna.radiowaves.left.and.right", SCILocalized(@"set_cap_note"),
                            SCIPrefCapCellular, SCIQualityCaps(), SCIQualityLabel, host),
            [SCIRow switchRow:SCILocalized(@"set_classic_quality")
                       detail:SCILocalized(@"set_classic_quality_note")
                       symbol:@"list.bullet"
                      prefKey:SCIPrefClassicQuality],
        ];

        // The one thing added to the picture rather than to the app around it.
        SCISection *over = [[SCISection alloc] init];
        over.title = SCILocalized(@"section_over_video");
        over.rows = @[
            [SCIRow switchRow:SCILocalized(@"overlay_endtime_title")
                       detail:SCILocalized(@"overlay_endtime_note")
                       symbol:@"clock"
                      prefKey:SCIPrefOverlayEndTime],
            [SCIRow switchRow:SCILocalized(@"overlay_quality_title")
                       detail:SCILocalized(@"overlay_quality_note")
                       symbol:@"slider.horizontal.3"
                      prefKey:SCIPrefOverlayQuality],
            [SCIRow switchRow:SCILocalized(@"overlay_pip_title")
                       detail:SCILocalized(@"overlay_pip_note")
                       symbol:@"pip.enter"
                      prefKey:SCIPrefOverlayPiP],
            [SCIRow switchRow:SCILocalized(@"overlay_dislikes_title")
                       detail:SCILocalized(@"overlay_dislikes_note")
                       symbol:@"hand.thumbsdown"
                      prefKey:SCIPrefOverlayDislikes],
        ];

        // The experimental section is gone, and deliberately not left switched off.
        //
        // "Ask for plain streams" was measured to the end on 21.30.5: the getter forced, then
        // the stored value written through the class's own setter until the getter answered
        // YES on its own. Every one of the twenty-two formats still came back with an empty
        // ?cpn= URL, and the HLS manifest -- the one thing the downloader actually uses --
        // stopped arriving. No gain, and a real loss.
        //
        // A switch that provably does nothing is a switch that lies, so it is not shipped
        // dark. See CLAUDE.md before considering it again.
        return @[player, quality, over];
    }];
}

@end
