#import "../../Utils.h"
#import "../../Compat/SCIAvailability.h"
#import <objc/runtime.h>

%hook IGSundialPlaybackControlsTestConfiguration
- (id)initWithLauncherSet:(id)set
                     tapToPauseEnabled:(_Bool)tapPauseEnabled
      combineSingleTapPlaybackControls:(_Bool)controls
        isVideoPreviewThumbnailEnabled:(_Bool)previewThumbEnabled
                minScrubberDurationSec:(long long)minSec
         seekResumeScrubberCooldownSec:(double)seekSec
          tapResumeScrubberCooldownSec:(double)tapSec
    persistentScrubberMinVideoDuration:(long long)duration
        isScrubberForShortVideoEnabled:(_Bool)shortScrubberEnabled
{
    _Bool userTapPauseEnabled = tapPauseEnabled;
    if ([[SCIUtils getStringPref:@"reels_tap_control"] isEqualToString:@"pause"]) userTapPauseEnabled = true;
    else if ([[SCIUtils getStringPref:@"reels_tap_control"] isEqualToString:@"mute"]) userTapPauseEnabled = false;

    long long userMinSec = minSec;
    long long userDuration = duration;
    _Bool userShortScrubberEnabled = shortScrubberEnabled;
    if ([SCIUtils getBoolPref:@"reels_show_scrubber"]) {
        userMinSec = 0;
        userDuration = 0;
        userShortScrubberEnabled = true;
    }

    return %orig(set, userTapPauseEnabled, controls, previewThumbEnabled, userMinSec, seekSec, tapSec, userDuration, userShortScrubberEnabled);
}
%end

// Installed only where the method exists: without it Logos has nothing to attach to, and the
// switch would be one that asks before a refresh it never hears about.
%group SCIgReelsRefresh

%hook IGSundialFeedViewController
- (void)_refreshReelsWithParamsForNetworkRequest:(NSInteger)arg1 userDidPullToRefresh:(BOOL)arg2 {
    if ([SCIUtils getBoolPref:@"refresh_reel_confirm"]) {
        SCILogV(@"[SCInsta] Reel refresh triggered");

        [SCIUtils showConfirmation:^(void) {
            %orig(arg1, arg2);
        }
                     cancelHandler:^(void) {
            IGRefreshControl *_refreshControl = MSHookIvar<IGRefreshControl *>(self, "_refreshControl");
            [self refreshControlDidEndFinishLoadingAnimation:_refreshControl];
        }
                             title:SCILocalized(@"confirm_refresh_reels")];
    } else {
        return %orig;
    }
}
%end

%end

// * Sound: always on, or never unmuting by itself. "Always" wins when both switches are on.
static BOOL SCIAlwaysSound(void) {
    return [SCIUtils getBoolPref:@"always_play_sound"];
}

static BOOL SCIKeepsMuted(void) {
    return !SCIAlwaysSound() && [SCIUtils getBoolPref:@"disable_auto_unmuting_reels"];
}

%hook IGAudioStatusAnnouncer

// The two questions every player asks, and the announcement the listeners get. The first reads the
// silent switch and the volume; the second also remembers a tap on the speaker.
- (BOOL)_deviceStateSuggestsAudioEnabled {
    if (SCIAlwaysSound()) return YES;
    return %orig;
}
- (BOOL)isAudioEnabledForSoundBehavior:(NSInteger)behavior {
    if (SCIAlwaysSound()) return YES;
    return %orig;
}
- (void)_announceForDeviceStateChangesIfNeededForAudioEnabled:(BOOL)enabled reason:(NSInteger)reason {
    if (SCIAlwaysSound()) enabled = YES;
    %orig(enabled, reason);
}

- (void)_muteSwitchStateChanged:(id)changed {
    if (!SCIKeepsMuted()) {
        %orig(changed);
    }
}
- (void)_didPressVolumeButton:(id)button {
    if (!SCIKeepsMuted()) {
        %orig(button);
    }
}
- (void)_didUnplugHeadphones:(id)headphones {
    if (!SCIKeepsMuted()) {
        %orig(headphones);
    }
}
// 457 dropped the argument.
- (void)_didUnplugHeadphones {
    if (!SCIKeepsMuted()) {
        %orig;
    }
}
%end

%ctor {
    // The ungrouped hooks above; Logos stops writing this call once a file has a %ctor.
    %init;

    Class feed = objc_getClass("IGSundialFeedViewController");
    if (feed && class_getInstanceMethod(feed, NSSelectorFromString(@"_refreshReelsWithParamsForNetworkRequest:userDidPullToRefresh:"))) {
        %init(SCIgReelsRefresh);
    } else {
        SCIMarkUnavailable(@"refresh_reel_confirm");
    }
}
