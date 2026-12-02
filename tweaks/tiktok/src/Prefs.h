#import <Foundation/Foundation.h>
#import "shared/src/SCIPanelGate.h"

/// Drops a feed item the server itself marked as an ad, before it is ever built into a cell.
#define SCIPrefHideAds          @"hide_ads"

/// A download button in the feed itself, beside like/comment/share, rather than only a list to come back to on the status screen.
#define SCIPrefDownloadButton   @"download_button"

/// The design the download button wears (`SCITTButtonStyle.h`) and the text under it.
#define SCIPrefButtonStyle      @"button_style"
#define SCIPrefButtonLabel      @"button_label"

/// Three separate switches, not one -- a story's seen mark, a message's read receipt and a profile view are three different things reported to three.
#define SCIPrefPrivacyStory     @"privacy_story"
#define SCIPrefPrivacyMessages  @"privacy_messages"
#define SCIPrefPrivacyProfile   @"privacy_profile"

/// The logged-in account limit TikTok enforces in the client. Raised, not removed.
#define SCIPrefUnlimitedAccounts @"unlimited_accounts"

/// A direct message the sender took back.
#define SCIPrefKeepRecalled     @"keep_recalled"

/// A local record of who opened your profile, kept as they arrive.
#define SCIPrefVisitorLog       @"visitor_log"

/// The publish date, drawn under Albrhi's own button.
#define SCIPrefVideoDate        @"video_date"

/// TikTok's own profile-background editor, which ships switched off by a server-side experiment.
#define SCIPrefProfileBackground @"profile_background"

/// Never tell the other person you are typing: `TIMInputStatusManager -sendInputStatusWithConversationID:inputStatus:` (`v28@0:8@16i24`.
#define SCIPrefHideTyping       @"hide_typing"

/// Ask before a message is deleted (`AWEIMMessageDataController -recallMessage:completion:`, `v32@0:8@16@?24`) and, separately.
#define SCIPrefConfirmDelete    @"confirm_delete_message"
#define SCIPrefUndoDelete       @"undo_delete_message"

/// A profile's follower and like counts written out in full (`1,234,567`) where TikTok abbreviates them (`1.2M`).
#define SCIPrefExactCounts      @"exact_counts"

/// Pure black behind the keyboard while the system is dark (`UIKBBackdropView -setBackgroundColor:`). Off by default.
#define SCIPrefOLEDKeyboard     @"oled_keyboard"

/// Two more rows in the menu the download button opens when held: save the video as an audio file (its own sound.
#define SCIPrefAudioSave        @"audio_save"
#define SCIPrefBudgetVideos     @"budget_videos"    // a choice: 0 off, else the most videos a day before the card
#define SCIPrefBudgetMinutes    @"budget_minutes"   // a choice: 0 off, else the most minutes a day before the card

#define SCIPrefVerboseLogging   @"verbose_logging"

/// Albrhi Panel's per-app switch, asked first.
static inline BOOL SCIPrefEnabled(NSString *key) {
    if (!SCIPanelAllowsThisApp()) return NO;
    return [[NSUserDefaults standardUserDefaults] boolForKey:key];
}

/// The playback progress bar, kept visible.
#define SCIPrefProgressBar      @"show_progress_bar"

/// Saving the pictures from a photo post, not just video.
#define SCIPrefPhotoDownload    @"photo_download"

/// Fetch HD from tikwm.com, a third-party service, instead of from TikTok.
#define SCIPrefExternalHD       @"external_hd"

/// Offer to lay the post's sound over a single saved picture and write it as a short video.
#define SCIPrefPhotoAudio       @"photo_audio"

/// The edition of the welcome screen this phone has seen (an integer, zero when none).
#define SCIPrefWelcomeEdition   @"welcome_edition_seen"

/// Ask before a like, and ask before a follow.
#define SCIPrefConfirmLike      @"confirm_like"
#define SCIPrefConfirmFollow    @"confirm_follow"

/// Never tell TikTok's servers you are online.
#define SCIPrefHideOnline       @"hide_online"

/// Stop a video restarting when it reaches the end.
#define SCIPrefNoLoop           @"no_video_loop"

/// The country TikTok is told this phone is in.
#define SCIPrefRegionCode       @"region_code"

/// The speed a video plays at when TikTok itself asks for normal (1.0).
#define SCIPrefSpeedRate        @"playback_rate"

/// Ask for Face ID, Touch ID or the passcode when the app comes back from the background.
#define SCIPrefGestureOpen      @"settings_gesture"

#define SCIPrefAppLock          @"app_lock"

/// Drop a LIVE item from the feed where the model is built, the same gate and the same moment as the ad filter: `AWEAwemeModel -isLive` (`B16@0:8`.
#define SCIPrefHideLive         @"hide_live"

/// Stop TikTok putting suggested accounts into the feed.
#define SCIPrefSkipSuggested    @"skip_suggested"

/// A banner when somebody opens a message you sent.
#define SCIPrefReadAlert        @"read_alert"


/// The video's country as a flag (`AWEAwemeModel -region`), above the download button.
#define SCIPrefVideoStats       @"video_stats"

/// Lift a comment box's length limit to 500 where it was 100 or more (`AWETextInputController -maxLength`, `Q16@0:8`).
#define SCIPrefLongComments     @"long_comments"

/// Open the comment sheet on a video whose comments are closed (`AWEAwemeModel -isForbidComment` answered NO).
#define SCIPrefDisabledComments @"disabled_comments"

/// Offer the profile's sort menu (latest, popular, oldest) on every profile.
#define SCIPrefSortAnyProfile   @"sort_any_profile"

/// A banner with the number of videos when a profile opens: `TTKProfileTabBarSortManager -initWithUserID:awemeCount:` is built with exactly that number.
#define SCIPrefVideoCount       @"video_count"

/// Open a link to a site that is not TikTok's in Safari instead of TikTok's own in-app browser, at every door the app is known to use (the router.
#define SCIPrefOpenInSafari     @"open_links_safari"

/// Hide the warning label TikTok draws over a video (`AWEPlayInteractionWarningElementView -updateContent:`, `v24@0:8@16`).
#define SCIPrefHideWarnings     @"hide_warnings"

/// Remove the TikBot (AI chat) button from the feed's right rail.
#define SCIPrefHideTikBot       @"hide_tikbot"

/// Play a video's own sound when TikTok would have muted it: `TTKMediaMusicComponent -muteMusicIfNeeded` runs.
#define SCIPrefUnmute           @"unmute_videos"

/// Scroll to the next video when this one reaches its end instead of starting it again: `TTKMediaPlayerRuntime -playerWillLoopPlaying:` while the feed.
#define SCIPrefAutoAdvance      @"auto_advance"

/// Start on the Following tab.
#define SCIPrefOpenFollowing    @"open_following"

/// Lift the profile bio's length limit (`TTKEditProfileBioStrategy -maxTextLength`, `q16@0:8`) to 500.
#define SCIPrefLongBio          @"long_bio"

/// Hold the download button to copy something about the video: the account's name, its bio, the sound's link or the post's link and text.
#define SCIPrefCopyMenu         @"copy_menu"

/// Clean `Library/Caches` and `tmp` when the app starts, as a threshold in megabytes: absent is off, 1 is every launch.
#define SCIPrefCacheAuto        @"cache_auto_mb"

/// A Save button on the enlarged profile picture (`TTKEnlargeAvatarViewController`). Off by default.
#define SCIPrefSaveAvatar       @"save_avatar"

/// Refuse the feed surveys: `TIKTOKFeedSurveyManager -canShowSurvey:preModel:playInteractionContext:` and the preload variant, the three survey configs.
#define SCIPrefNoSurveys        @"no_surveys"

/// Hide TikTok's AI assistant (Tako): its button above the avatars, its prompt bubble and bottom bar and banner in the feed.
#define SCIPrefHideTako         @"hide_tako"

/// Refuse every floating promotion badge: `TTKPendantUIManager -tryAddPendantWithController:inContainer:`.
#define SCIPrefHidePendants     @"hide_pendants"

/// Hide the bulletin-board card under a video (`TTKFeedBottomBarBulletinBoardViewManager -shouldShowWithData:`) and the "create a board" banner on a.
#define SCIPrefHideBoards       @"hide_boards"

/// Do not build the sensitive-content overlay: `AWEPlayInteractionServerDerivedMaskViewManager -updateServerDerivedMaskView` and.
#define SCIPrefNoSensitiveMask  @"no_sensitive_mask"

/// Hide the search history: `TTKSearchHistoryManager`'s public `fetch…` reads and `TTKECSearchHistoryManager -getHistoryKeywords…` answer an empty array.
#define SCIPrefHideSearchHistory @"hide_search_history"

/// Ask before liking / before disliking a comment (`AWECommentPanelBaseCell -onLikeAction:` / `-onDislikeAction:`).
#define SCIPrefConfirmCommentLike    @"confirm_comment_like"
#define SCIPrefConfirmCommentDislike @"confirm_comment_dislike"

/// Turn on TikTok's own comment search icon (`+[TTKABTest searchCommentIconEnabled]` answers YES) and its translate-all button.
#define SCIPrefCommentSearch    @"comment_search"
#define SCIPrefCommentTranslate @"comment_translate"

/// Copy a comment without the commenter's name in front of it: `+[TTKCommentCopyOperation copyContent:tokenText:identifier:]` is handed `@<nickname>.
#define SCIPrefCommentCleanCopy @"comment_clean_copy"

/// A "Save" row in the long-press panel of a comment that carries a sticker, saved to Photos (an animated one as a GIF).
#define SCIPrefCommentSaveSticker @"comment_save_sticker"

/// Whether the download button does anything when held.
static inline BOOL SCITTHoldMenuWanted(void) {
    return SCIPrefEnabled(SCIPrefCopyMenu) || SCIPrefEnabled(SCIPrefAudioSave);
}
