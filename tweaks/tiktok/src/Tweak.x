//
//  Tweak.x
//  Albrhi for TikTok
//
//  Entry point: installs every feature behind the panel gate.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "Tweak.h"
#import "Prefs.h"
#import "SCILog.h"
#import "Features/Ads/SCITTAdBlock.h"
#import "Features/Bypass/SCITTBypass.h"
#import "Features/Privacy/SCITTPrivacy.h"
#import "Features/Button/SCITTButton.h"
#import "Features/Interface/SCITTProgressBar.h"
#import "Features/Download/SCITTWatermark.h"
#import "Features/Confirm/SCITTConfirm.h"
#import "Features/Download/SCITTPlaybackProbe.h"
#import "Features/Extras/SCITTExtras.h"
#import "Features/Region/SCITTRegion.h"
#import "Features/Profile/SCITTProfileBackground.h"
#import "Features/Profile/SCITTAvatarSave.h"
#import "Features/Browse/SCITTBrowse.h"
#import "Features/Clean/SCITTClean.h"
#import "Features/Search/SCITTSearchHistory.h"
#import "Features/Comments/SCITTComments.h"
#import "Features/Browse/SCITTLinks.h"
#import "Features/Copy/SCITTHold.h"
#import "Features/Storage/SCITTCache.h"
#import "Features/Speed/SCITTSpeed.h"
#import "Features/Lock/SCITTAppLock.h"
#import "Features/Feed/SCITTFeedFilters.h"
#import "Features/Messages/SCITTReadAlert.h"
#import "Features/Messages/SCITTMessages.h"
#import "Features/Profile/SCITTExactCounts.h"
#import "Features/Interface/SCITTKeyboard.h"
#import "Features/Budget/SCITTBudget.h"
#import "Settings/SCITTSettingsEntry.h"
#import "Settings/SCITTGesture.h"

NSString *SCIVersionString = @"v0.32.1";  // AlbrhiTT

%ctor {
    [[NSUserDefaults standardUserDefaults] registerDefaults:@{
        SCIPrefHideAds: @YES,
        SCIPrefDownloadButton: @YES,

        SCIPrefProgressBar: @YES,
        SCIPrefPhotoDownload: @YES,
        SCIPrefPhotoAudio: @YES,
        SCIPrefExternalHD: @NO,
        SCIPrefConfirmLike: @NO,
        SCIPrefConfirmFollow: @NO,
        SCIPrefPrivacyStory: @YES,
        SCIPrefPrivacyMessages: @YES,
        SCIPrefPrivacyProfile: @YES,
        SCIPrefVerboseLogging: @NO,
        SCIPrefAppLock: @NO,
        SCIPrefGestureOpen: @NO,
        SCIPrefHideLive: @NO,
        SCIPrefSkipSuggested: @NO,
        SCIPrefReadAlert: @NO,
        SCIPrefVideoStats: @NO,
        SCIPrefLongComments: @NO,
        SCIPrefDisabledComments: @NO,
        SCIPrefSortAnyProfile: @NO,
        SCIPrefVideoCount: @NO,
        SCIPrefProfileBackground: @NO,
        // The nine things this release adds are all off: each changes what the app does or draws, and nobody asked for it until they turn it on.
        SCIPrefOpenInSafari: @NO,
        SCIPrefHideWarnings: @NO,
        SCIPrefHideTikBot: @NO,
        SCIPrefUnmute: @NO,
        SCIPrefAutoAdvance: @NO,
        SCIPrefOpenFollowing: @NO,
        SCIPrefLongBio: @NO,
        SCIPrefCopyMenu: @NO,
        SCIPrefSaveAvatar: @NO,
        SCIPrefNoSurveys: @NO,
        SCIPrefHideTako: @NO,
        SCIPrefHidePendants: @NO,
        SCIPrefHideBoards: @NO,
        SCIPrefNoSensitiveMask: @NO,
        SCIPrefHideSearchHistory: @NO,
        SCIPrefConfirmCommentLike: @NO,
        SCIPrefConfirmCommentDislike: @NO,
        SCIPrefCommentSearch: @NO,
        SCIPrefCommentCleanCopy: @NO,
        SCIPrefCommentSaveSticker: @NO,
        SCIPrefCommentTranslate: @NO,
        // The six things 0.29.0 added (the sixth became "save audio" in 0.29.1) are all off: each changes what a message, a count, the keyboard or a recording does.
        SCIPrefHideTyping: @NO,
        SCIPrefConfirmDelete: @NO,
        SCIPrefUndoDelete: @NO,
        SCIPrefExactCounts: @NO,
        SCIPrefOLEDKeyboard: @NO,
        SCIPrefAudioSave: @NO,
        SCIPrefBudgetVideos: @0,
        SCIPrefBudgetMinutes: @0,
    }];

    SCILogV(@"%@ loaded into %@", SCIVersionString, [[NSBundle mainBundle] bundleIdentifier]);

    SCITTInstallGesture();

    if (!SCIPanelAllowsThisApp()) {
        SCILogV(@"switched off for this app: %@", SCIPanelGateReport());
        return;
    }

    SCITTInstallAdBlock();
    SCITTInstallBypass();
    SCITTInstallPrivacy();
    SCITTInstallButton();
    SCITTInstallProgressBar();
    SCITTInstallConfirm();
    SCITTInstallWatermarkHooks();
    SCITTInstallPlaybackProbe();
    SCITTInstallExtras();
    SCITTInstallRegion();
    SCITTInstallProfileBackground();
    SCITTInstallCache();
    SCITTInstallBrowse();
    SCITTInstallClean();
    SCITTInstallSearchHistory();
    SCITTInstallComments();
    SCITTInstallLinks();
    SCITTInstallHold();
    SCITTInstallAvatarSave();
    SCITTInstallSpeed();
    SCITTInstallAppLock();
    SCITTInstallFeedFilters();
    SCITTInstallReadAlert();
    SCITTInstallMessages();
    SCITTInstallExactCounts();
    SCITTInstallKeyboard();
    SCITTInstallBudget();
    SCITTInstallSettingsEntry();
}
