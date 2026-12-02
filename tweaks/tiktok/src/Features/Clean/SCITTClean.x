//
//  SCITTClean.x
//  Albrhi for TikTok
//
//  Switches that refuse the questions behind surveys, the AI assistant, promotions, cards and overlays.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "SCITTClean.h"
#import "../../Prefs.h"
#import "../../SCILog.h"
#import "Runtime/SCITTInstallLog.h"
#import "Runtime/SCITTRuntime.h"

static NSString *sciCleanState = nil;

// Tallies, one per switch, on the path that executes.
static NSUInteger sciSurveys = 0, sciTakoFeed = 0, sciTakoSearch = 0, sciTakoComment = 0;
static NSUInteger sciPendants = 0, sciBubbles = 0, sciBoards = 0, sciMask = 0;

#pragma mark - Surveys

// The manager every feed survey is asked through. Two doors: the live question and the one asked while the next video preloads.
%group SCITTCleanSurveyManager
%hook TIKTOKFeedSurveyManager

- (BOOL)canShowSurvey:(id)survey preModel:(id)previous playInteractionContext:(id)context {
    if (!SCIPrefEnabled(SCIPrefNoSurveys)) return %orig;
    sciSurveys++;
    return NO;
}

- (BOOL)canShowSurveyForPreloadModel:(id)model playInteractionContext:(id)context {
    if (!SCIPrefEnabled(SCIPrefNoSurveys)) return %orig;
    sciSurveys++;
    return NO;
}

%end
%end

// The same question one level down. The base and the feed config both declare it (the feed one overrides), so each is answered on its own.
%group SCITTCleanSurveyFeedConfig
%hook TTKFeedSurveyFeedConfig

- (BOOL)canShowSurveyForModel:(id)model previousModel:(id)previous playInteractionContext:(id)context currentIndex:(long long)index {
    if (!SCIPrefEnabled(SCIPrefNoSurveys)) return %orig;
    sciSurveys++;
    return NO;
}

%end
%end

%group SCITTCleanSurveyBaseConfig
%hook TTKFeedSurveyBaseConfig

- (BOOL)canShowSurveyForModel:(id)model previousModel:(id)previous playInteractionContext:(id)context currentIndex:(long long)index {
    if (!SCIPrefEnabled(SCIPrefNoSurveys)) return %orig;
    sciSurveys++;
    return NO;
}

%end
%end

%group SCITTCleanSurveyMultiConfig
%hook TTKFeedSurveyMultiConfig

- (BOOL)canShowSurveyForModel:(id)model previousModel:(id)previous playInteractionContext:(id)context {
    if (!SCIPrefEnabled(SCIPrefNoSurveys)) return %orig;
    sciSurveys++;
    return NO;
}

- (BOOL)canShowSurveyForPreloadModel:(id)model playInteractionContext:(id)context {
    if (!SCIPrefEnabled(SCIPrefNoSurveys)) return %orig;
    sciSurveys++;
    return NO;
}

%end
%end

// The shop's own survey, a separate service with a separate question.
%group SCITTCleanSurveyCommerce
%hook TTKCommerceSurveyService

- (BOOL)canShowSurvey:(id)model {
    if (!SCIPrefEnabled(SCIPrefNoSurveys)) return %orig;
    sciSurveys++;
    return NO;
}

%end
%end

#pragma mark - Tako, TikTok's AI assistant

// The button above the avatars. Declared by three classes with the same encoding.
%group SCITTCleanTakoElement
%hook TTKFeedRightTakoElement

- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

%end
%end

%group SCITTCleanTakoComponent
%hook TTKFeedFYPBottomRightTakoEntranceComponent

- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

%end
%end

// The Swift plugin the layout code and the TikBot helper really read. Its prompt bubble ("ask Tako about this") is a second question.
%group SCITTCleanTakoPlugin
%hook _TtC31TikTokFeedInteractionBizImplExt34FeedInteractionTakoEntryPluginImpl

- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

- (BOOL)shouldShowTakoPromptBubble {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

%end
%end

%group SCITTCleanTakoFeedPlugin
%hook _TtC17TikTokFeedImplExt23FeedTakoEntryPluginImpl

- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

- (BOOL)shouldShowFYPTabOrSearchInflowTakoEntrance {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

%end
%end

%group SCITTCleanTakoTabPlugin
%hook _TtC26TikTokTabDataCenterImplExt32TabDataCenterTakoEntryPluginImpl

- (BOOL)shouldShowFYPTabOrSearchInflowTakoEntrance {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

%end
%end

%group SCITTCleanTakoInnerService
%hook TikTokTakoEntryInnerService

- (BOOL)shouldShowTakoEntranceWithAwemeModel:(id)model referString:(id)refer playlistPreviousPage:(id)page {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

- (BOOL)shouldShowFYPTabOrSearchInflowTakoEntrance {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

%end
%end

// The bar under a video and the banner above it.
%group SCITTCleanTakoBottomBar
%hook TTKFeedBottomBarTakoManager

- (BOOL)shouldShowTakoBottomBarWith:(id)data {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

- (BOOL)shouldShowWithData:(id)data {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

%end
%end

%group SCITTCleanTakoBanner
%hook TTKFeedBannerTakoAppearHandler

- (BOOL)canDisplayBanner {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoFeed++;
    return NO;
}

%end
%end

// Search: the entrance on the tab bar, and the answer card inside the results.
%group SCITTCleanTakoSearchTabBar
%hook TTKSearchTabBar

- (BOOL)p_isTakoAllow {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoSearch++;
    return NO;
}

%end
%end

%group SCITTCleanTakoSearchCard
%hook TTKSearchInnerAskTakoService

// The one inverted question: "should the card be disabled?"
- (BOOL)shouldDisableAskTakoCard {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoSearch++;
    return YES;
}

%end
%end

// Comments: a class method, so the metaclass is hooked.
%group SCITTCleanTakoComments
%hook TTKCommentTakoGateHelper

+ (BOOL)shouldShowTakoInCommentWithAweme:(id)aweme {
    if (!SCIPrefEnabled(SCIPrefHideTako)) return %orig;
    sciTakoComment++;
    return NO;
}

%end
%end

#pragma mark - Floating promotions

%group SCITTCleanPendants
%hook TTKPendantUIManager

- (CGRect)tryAddPendantWithController:(id)controller inContainer:(id)container {
    if (!SCIPrefEnabled(SCIPrefHidePendants)) return %orig;
    sciPendants++;
    return CGRectZero;
}

- (CGRect)tryAddPendantWithController:(id)controller inContainer:(id)container adjustPosition:(BOOL)adjust {
    if (!SCIPrefEnabled(SCIPrefHidePendants)) return %orig;
    sciPendants++;
    return CGRectZero;
}

%end
%end

// The speech bubble a campaign pendant shows beside itself.
%group SCITTCleanPendantBubbles
%hook TTKCampaignPendantManager

- (BOOL)couldShowPendantBubbleWithType:(unsigned long long)type {
    if (!SCIPrefEnabled(SCIPrefHidePendants)) return %orig;
    sciBubbles++;
    return NO;
}

%end
%end

#pragma mark - Bulletin board cards

// The card under a video that points at a bulletin board.
%group SCITTCleanBoardFeed
%hook TTKFeedBottomBarBulletinBoardViewManager

- (BOOL)shouldShowWithData:(id)data {
    if (!SCIPrefEnabled(SCIPrefHideBoards)) return %orig;
    sciBoards++;
    return NO;
}

%end
%end

%group SCITTCleanBoardProfile
%hook TTKInboxBulletinBoardManager

- (BOOL)canShowBulletinBoardCreateGuideBannerInProfile {
    if (!SCIPrefEnabled(SCIPrefHideBoards)) return %orig;
    sciBoards++;
    return NO;
}

%end
%end

#pragma mark - The sensitive-content mask

%group SCITTCleanMask
%hook AWEPlayInteractionServerDerivedMaskViewManager

- (void)updateServerDerivedMaskView {
    if (!SCIPrefEnabled(SCIPrefNoSensitiveMask)) {
        %orig;
        return;
    }
    sciMask++;
}

- (void)handleUpdateServerDerivedMaskView:(id)update {
    if (!SCIPrefEnabled(SCIPrefNoSensitiveMask)) {
        %orig;
        return;
    }
    sciMask++;
}

%end
%end

NSString *SCITTCleanReport(void) {
    return [NSString stringWithFormat:
        @"%@; surveys refused %lu; Tako refused: feed %lu, search %lu, comments %lu; pendants refused %lu (bubbles %lu); "
        @"board cards refused %lu; mask not built %lu",
        sciCleanState ?: @"not installed",
        (unsigned long)sciSurveys, (unsigned long)sciTakoFeed, (unsigned long)sciTakoSearch, (unsigned long)sciTakoComment,
        (unsigned long)sciPendants, (unsigned long)sciBubbles, (unsigned long)sciBoards, (unsigned long)sciMask];
}

void SCITTInstallClean(void) {
    SCITTInstallLog *log = [[SCITTInstallLog alloc] init];

    Class survey = NSClassFromString(@"TIKTOKFeedSurveyManager");
    if ([log record:SCITTInstanceMethodIs(survey, "canShowSurvey:preModel:playInteractionContext:", "B40@0:8@16@24@32")
        && SCITTInstanceMethodIs(survey, "canShowSurveyForPreloadModel:playInteractionContext:", "B32@0:8@16@24") installed:@"survey manager" skipped:@"TIKTOKFeedSurveyManager -canShowSurvey…"]) {
        %init(SCITTCleanSurveyManager);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKFeedSurveyFeedConfig"), "canShowSurveyForModel:previousModel:playInteractionContext:currentIndex:", "B48@0:8@16@24@32q40") installed:@"survey feed config" skipped:@"TTKFeedSurveyFeedConfig"]) {
        %init(SCITTCleanSurveyFeedConfig);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKFeedSurveyBaseConfig"), "canShowSurveyForModel:previousModel:playInteractionContext:currentIndex:", "B48@0:8@16@24@32q40") installed:@"survey base config" skipped:@"TTKFeedSurveyBaseConfig"]) {
        %init(SCITTCleanSurveyBaseConfig);
    }
    Class multi = NSClassFromString(@"TTKFeedSurveyMultiConfig");
    if ([log record:SCITTInstanceMethodIs(multi, "canShowSurveyForModel:previousModel:playInteractionContext:", "B40@0:8@16@24@32")
        && SCITTInstanceMethodIs(multi, "canShowSurveyForPreloadModel:playInteractionContext:", "B32@0:8@16@24") installed:@"survey multi config" skipped:@"TTKFeedSurveyMultiConfig"]) {
        %init(SCITTCleanSurveyMultiConfig);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKCommerceSurveyService"), "canShowSurvey:", "B24@0:8@16") installed:@"shop survey" skipped:@"TTKCommerceSurveyService"]) {
        %init(SCITTCleanSurveyCommerce);
    }

    static const char *kTakoEntrance = "shouldShowTakoEntranceWithAwemeModel:referString:playlistPreviousPage:";
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKFeedRightTakoElement"), kTakoEntrance, "B40@0:8@16@24@32") installed:@"tako element" skipped:@"TTKFeedRightTakoElement"]) {
        %init(SCITTCleanTakoElement);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKFeedFYPBottomRightTakoEntranceComponent"), kTakoEntrance, "B40@0:8@16@24@32") installed:@"tako component" skipped:@"TTKFeedFYPBottomRightTakoEntranceComponent"]) {
        %init(SCITTCleanTakoComponent);
    }
    Class plugin = NSClassFromString(@"_TtC31TikTokFeedInteractionBizImplExt34FeedInteractionTakoEntryPluginImpl");
    if ([log record:SCITTInstanceMethodIs(plugin, kTakoEntrance, "B40@0:8@16@24@32") && SCITTInstanceMethodIs(plugin, "shouldShowTakoPromptBubble", "B16@0:8") installed:@"tako plugin" skipped:@"FeedInteractionTakoEntryPluginImpl"]) {
        %init(SCITTCleanTakoPlugin);
    }
    Class feedPlugin = NSClassFromString(@"_TtC17TikTokFeedImplExt23FeedTakoEntryPluginImpl");
    if ([log record:SCITTInstanceMethodIs(feedPlugin, kTakoEntrance, "B40@0:8@16@24@32") && SCITTInstanceMethodIs(feedPlugin, "shouldShowFYPTabOrSearchInflowTakoEntrance", "B16@0:8") installed:@"tako feed plugin" skipped:@"FeedTakoEntryPluginImpl"]) {
        %init(SCITTCleanTakoFeedPlugin);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"_TtC26TikTokTabDataCenterImplExt32TabDataCenterTakoEntryPluginImpl"), "shouldShowFYPTabOrSearchInflowTakoEntrance", "B16@0:8") installed:@"tako tab plugin" skipped:@"TabDataCenterTakoEntryPluginImpl"]) {
        %init(SCITTCleanTakoTabPlugin);
    }
    Class innerService = NSClassFromString(@"TikTokTakoEntryInnerService");
    if ([log record:SCITTInstanceMethodIs(innerService, kTakoEntrance, "B40@0:8@16@24@32") && SCITTInstanceMethodIs(innerService, "shouldShowFYPTabOrSearchInflowTakoEntrance", "B16@0:8") installed:@"tako inner service" skipped:@"TikTokTakoEntryInnerService"]) {
        %init(SCITTCleanTakoInnerService);
    }
    Class bar = NSClassFromString(@"TTKFeedBottomBarTakoManager");
    if ([log record:SCITTInstanceMethodIs(bar, "shouldShowTakoBottomBarWith:", "B24@0:8@16") && SCITTInstanceMethodIs(bar, "shouldShowWithData:", "B24@0:8@16") installed:@"tako bottom bar" skipped:@"TTKFeedBottomBarTakoManager"]) {
        %init(SCITTCleanTakoBottomBar);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKFeedBannerTakoAppearHandler"), "canDisplayBanner", "B16@0:8") installed:@"tako banner" skipped:@"TTKFeedBannerTakoAppearHandler"]) {
        %init(SCITTCleanTakoBanner);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKSearchTabBar"), "p_isTakoAllow", "B16@0:8") installed:@"tako search tab" skipped:@"TTKSearchTabBar"]) {
        %init(SCITTCleanTakoSearchTabBar);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKSearchInnerAskTakoService"), "shouldDisableAskTakoCard", "B16@0:8") installed:@"tako search card" skipped:@"TTKSearchInnerAskTakoService"]) {
        %init(SCITTCleanTakoSearchCard);
    }
    if ([log record:SCITTClassMethodIs(NSClassFromString(@"TTKCommentTakoGateHelper"), "shouldShowTakoInCommentWithAweme:", "B24@0:8@16") installed:@"tako comments" skipped:@"TTKCommentTakoGateHelper"]) {
        %init(SCITTCleanTakoComments);
    }

    Class pendants = NSClassFromString(@"TTKPendantUIManager");
    if (SCITTInstanceMethodIs(pendants, "tryAddPendantWithController:inContainer:", "{CGRect={CGPoint=dd}{CGSize=dd}}32@0:8@16@24")
        && SCITTInstanceMethodIs(pendants, "tryAddPendantWithController:inContainer:adjustPosition:", "{CGRect={CGPoint=dd}{CGSize=dd}}36@0:8@16@24B32")) {
        %init(SCITTCleanPendants);
        [log installed:@"pendants"];
    } else {
        [log skipped:@"TTKPendantUIManager"];
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKCampaignPendantManager"), "couldShowPendantBubbleWithType:", "B24@0:8Q16") installed:@"pendant bubbles" skipped:@"TTKCampaignPendantManager"]) {
        %init(SCITTCleanPendantBubbles);
    }

    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKFeedBottomBarBulletinBoardViewManager"), "shouldShowWithData:", "B24@0:8@16") installed:@"board card" skipped:@"TTKFeedBottomBarBulletinBoardViewManager"]) {
        %init(SCITTCleanBoardFeed);
    }
    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"TTKInboxBulletinBoardManager"), "canShowBulletinBoardCreateGuideBannerInProfile", "B16@0:8") installed:@"board profile banner" skipped:@"TTKInboxBulletinBoardManager"]) {
        %init(SCITTCleanBoardProfile);
    }

    Class mask = NSClassFromString(@"AWEPlayInteractionServerDerivedMaskViewManager");
    if ([log record:SCITTInstanceMethodIs(mask, "updateServerDerivedMaskView", "v16@0:8")
        && SCITTInstanceMethodIs(mask, "handleUpdateServerDerivedMaskView:", "v24@0:8@16") installed:@"mask" skipped:@"AWEPlayInteractionServerDerivedMaskViewManager"]) {
        %init(SCITTCleanMask);
    }

    sciCleanState = log.summary;
    SCILogV(@"[Clean] %@", sciCleanState);
}
