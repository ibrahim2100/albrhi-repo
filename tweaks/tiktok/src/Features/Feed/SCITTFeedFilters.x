//
//  SCITTFeedFilters.x
//  Albrhi for TikTok
//
//  Four decisions TikTok takes about what to show, answered where it takes them.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>
#import <objc/runtime.h>
#import <objc/message.h>
#import "SCITTFeedFilters.h"
#import "../../Prefs.h"
#import "../../SCILog.h"
#import "../../Localization/SCILocalize.h"
#import "../../UI/SCITTToast.h"
#import "Runtime/SCITTInstallLog.h"
#import "Runtime/SCITTRuntime.h"

static NSUInteger sciSuggestedRefused = 0, sciLongCommentLifted = 0, sciCommentsOpened = 0;
static NSUInteger sciModelsLive = 0, sciModelsSuggested = 0, sciLiveSurfaces = 0;
static NSUInteger sciSortForced = 0, sciCountsSeen = 0, sciCountsShown = 0;
static NSMutableDictionary<NSString *, NSDate *> *sciCountShown = nil;
static NSString *sciFeedFiltersState = nil;

BOOL SCITTModelIsFilteredOut(id model) {
    if (!model) return NO;

    if (SCIPrefEnabled(SCIPrefHideLive) && [model respondsToSelector:@selector(isLive)] && ((BOOL (*)(id, SEL))objc_msgSend)(model, @selector(isLive))) {
        sciModelsLive++;
        return YES;
    }

    if (SCIPrefEnabled(SCIPrefSkipSuggested)) {
        if (([model respondsToSelector:@selector(isRecommendUserCard)] && ((BOOL (*)(id, SEL))objc_msgSend)(model, @selector(isRecommendUserCard))) ||
            ([model respondsToSelector:@selector(isUserRecommendBigCard)] && ((BOOL (*)(id, SEL))objc_msgSend)(model, @selector(isUserRecommendBigCard)))) {
            sciModelsSuggested++;
            return YES;
        }
    }
    return NO;
}

%group SCITTSuggestedGates
%hook TTKFeedUserRecommendManager

- (BOOL)canInsertRecommendedUsersInFYPAwemeList:(id)list loadMoreTimes:(long long)times pullType:(long long)pull offset:(long long)offset {
    if (!SCIPrefEnabled(SCIPrefSkipSuggested)) return %orig;
    sciSuggestedRefused++;
    return NO;
}

- (BOOL)canFetchRecommendedUsersForFYPWithLoadMoreTimes:(long long)times {
    if (!SCIPrefEnabled(SCIPrefSkipSuggested)) return %orig;
    sciSuggestedRefused++;
    return NO;
}

- (BOOL)canInsertRecommendedUsersInFriendsTabAwemeList:(id)list pullType:(long long)pull offset:(long long)offset {
    if (!SCIPrefEnabled(SCIPrefSkipSuggested)) return %orig;
    sciSuggestedRefused++;
    return NO;
}

- (BOOL)canFetchRecommendedUsersForFriendsTab {
    if (!SCIPrefEnabled(SCIPrefSkipSuggested)) return %orig;
    sciSuggestedRefused++;
    return NO;
}

- (BOOL)canInsertRecommendedUsersInFCPWithLoadMoreTimes:(long long)times {
    if (!SCIPrefEnabled(SCIPrefSkipSuggested)) return %orig;
    sciSuggestedRefused++;
    return NO;
}

%end
%end

%group SCITTLongCommentsGroup
%hook AWETextInputController

- (unsigned long long)maxLength {
    unsigned long long limit = %orig;
    if (!SCIPrefEnabled(SCIPrefLongComments)) return limit;

    if (limit >= 100 && limit < 500) {
        sciLongCommentLifted++;
        return 500;
    }
    return limit;
}

%end
%end

%group SCITTClosedCommentsGroup
%hook AWEAwemeModel

- (BOOL)isForbidComment {
    BOOL closed = %orig;
    if (!closed || !SCIPrefEnabled(SCIPrefDisabledComments)) return closed;
    sciCommentsOpened++;
    return NO;
}

%end
%end

%group SCITTProfileSortGroup
%hook TTKProfileTabBarSortManager

- (BOOL)shouldShowSort {
    if (!SCIPrefEnabled(SCIPrefSortAnyProfile)) return %orig;
    sciSortForced++;
    return YES;
}

- (BOOL)canRespondSortMethod {
    if (!SCIPrefEnabled(SCIPrefSortAnyProfile)) return %orig;
    sciSortForced++;
    return YES;
}

%end
%end

%group SCITTProfileCountGroup
%hook TTKProfileTabBarSortManager

- (instancetype)initWithUserID:(id)userID awemeCount:(long long)count {
    id built = %orig;
    sciCountsSeen++;
    if (!SCIPrefEnabled(SCIPrefVideoCount) || count < 0) return built;

    // Once per account every ten minutes: a profile's tab bar is rebuilt when its page reloads, and a banner each time would be noise.
    NSString *key = [userID description] ?: @"";
    if (!sciCountShown) sciCountShown = [NSMutableDictionary dictionary];
    NSDate *last = sciCountShown[key];
    if (last && [[NSDate date] timeIntervalSinceDate:last] < 600) return built;
    sciCountShown[key] = [NSDate date];

    sciCountsShown++;
    NSString *text = [NSString stringWithFormat:SCILocalized(@"video_count_text"), (long long)count];
    dispatch_async(dispatch_get_main_queue(), ^{ [SCITTToast noticeWithText:text symbol:@"person.crop.circle"]; });
    return built;
}

%end
%end

%group SCITTLiveSurfacesGroup

/// The LIVE the eye sees is not the LIVE item in the list.
%hook AWEFeedContainerViewController

- (BOOL)_shouldShowMTLiveEntranceView {
    if (!SCIPrefEnabled(SCIPrefHideLive)) return %orig;
    sciLiveSurfaces++;
    return NO;
}

- (BOOL)_shouldShowMTLiveEntranceViewOnLeft {
    if (!SCIPrefEnabled(SCIPrefHideLive)) return %orig;
    sciLiveSurfaces++;
    return NO;
}

- (BOOL)_shouldShowMTLiveEntranceViewOnRight {
    if (!SCIPrefEnabled(SCIPrefHideLive)) return %orig;
    sciLiveSurfaces++;
    return NO;
}

- (BOOL)shouldShowLiveBadge {
    if (!SCIPrefEnabled(SCIPrefHideLive)) return %orig;
    sciLiveSurfaces++;
    return NO;
}

%end
%end

%group SCITTLiveBubbleGroup
%hook AWETopLiveBubbleManager

- (BOOL)canShow {
    if (!SCIPrefEnabled(SCIPrefHideLive)) return %orig;
    sciLiveSurfaces++;
    return NO;
}

%end
%end

NSString *SCITTFeedFiltersReport(void) {
    return [NSString stringWithFormat:@"%@; suggested: %lu gate answers refused, %lu cards dropped at construction; LIVE dropped: %lu items + %lu surface answers; comment limit lifted: %lu; closed comments opened: %lu; profile sort forced: %lu; video counts: %lu seen, %lu shown",
            sciFeedFiltersState ?: @"not installed",
            (unsigned long)sciSuggestedRefused, (unsigned long)sciModelsSuggested, (unsigned long)sciModelsLive, (unsigned long)sciLiveSurfaces,
            (unsigned long)sciLongCommentLifted, (unsigned long)sciCommentsOpened,
            (unsigned long)sciSortForced, (unsigned long)sciCountsSeen, (unsigned long)sciCountsShown];
}

void SCITTInstallFeedFilters(void) {
    SCITTInstallLog *log = [[SCITTInstallLog alloc] init];

    Class manager = NSClassFromString(@"TTKFeedUserRecommendManager");
    if ([log record:SCITTInstanceMethodIs(manager, "canInsertRecommendedUsersInFYPAwemeList:loadMoreTimes:pullType:offset:", "B48@0:8@16q24q32q40")
        && SCITTInstanceMethodIs(manager, "canFetchRecommendedUsersForFYPWithLoadMoreTimes:", "B24@0:8q16")
        && SCITTInstanceMethodIs(manager, "canInsertRecommendedUsersInFriendsTabAwemeList:pullType:offset:", "B40@0:8@16q24q32")
        && SCITTInstanceMethodIs(manager, "canFetchRecommendedUsersForFriendsTab", "B16@0:8")
        && SCITTInstanceMethodIs(manager, "canInsertRecommendedUsersInFCPWithLoadMoreTimes:", "B24@0:8q16") installed:@"suggested gates" skipped:@"TTKFeedUserRecommendManager gates"]) {
        %init(SCITTSuggestedGates);
    }

    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"AWETextInputController"), "maxLength", "Q16@0:8") installed:@"comment length" skipped:@"AWETextInputController -maxLength"]) {
        %init(SCITTLongCommentsGroup);
    }

    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"AWEAwemeModel"), "isForbidComment", "B16@0:8") installed:@"closed comments" skipped:@"AWEAwemeModel -isForbidComment"]) {
        %init(SCITTClosedCommentsGroup);
    }

    Class sorter = NSClassFromString(@"TTKProfileTabBarSortManager");
    if ([log record:SCITTInstanceMethodIs(sorter, "shouldShowSort", "B16@0:8") && SCITTInstanceMethodIs(sorter, "canRespondSortMethod", "B16@0:8") installed:@"profile sort" skipped:@"TTKProfileTabBarSortManager sort gates"]) {
        %init(SCITTProfileSortGroup);
    }

    if ([log record:SCITTInstanceMethodIs(sorter, "initWithUserID:awemeCount:", "@32@0:8@16q24") installed:@"video count" skipped:@"TTKProfileTabBarSortManager -initWithUserID:awemeCount:"]) {
        %init(SCITTProfileCountGroup);
    }

    Class container = NSClassFromString(@"AWEFeedContainerViewController");
    if ([log record:SCITTInstanceMethodIs(container, "_shouldShowMTLiveEntranceView", "B16@0:8")
        && SCITTInstanceMethodIs(container, "_shouldShowMTLiveEntranceViewOnLeft", "B16@0:8")
        && SCITTInstanceMethodIs(container, "_shouldShowMTLiveEntranceViewOnRight", "B16@0:8")
        && SCITTInstanceMethodIs(container, "shouldShowLiveBadge", "B16@0:8") installed:@"LIVE badge" skipped:@"AWEFeedContainerViewController LIVE gates"]) {
        %init(SCITTLiveSurfacesGroup);
    }

    if ([log record:SCITTInstanceMethodIs(NSClassFromString(@"AWETopLiveBubbleManager"), "canShow", "B16@0:8") installed:@"LIVE bubble" skipped:@"AWETopLiveBubbleManager -canShow"]) {
        %init(SCITTLiveBubbleGroup);
    }

    sciFeedFiltersState = log.summary;
    SCILogV(@"[FeedFilters] %@", sciFeedFiltersState);
}
