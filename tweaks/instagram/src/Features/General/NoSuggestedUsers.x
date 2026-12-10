#import "../../Utils.h"
#import "../../Compat/SCITitleMatch.h"
#import "shared/src/SCIKVC.h"
#import "../../InstagramHeaders.h"
#import "../../Compat/SCIResolve.h"

// "Welcome to instagram" suggested users in feed
%hook IGSuggestedUnitViewModel
- (id)initWithAYMFModel:(id)arg1 headerViewModel:(id)arg2 {
    if ([SCIUtils getBoolPref:@"no_suggested_users"]) {
        SCILogV(@"[SCInsta] Hiding suggested users: main feed welcome section");

        return nil;
    }

    return %orig;
}
%end
%group SCIgIGSuggestionsUnitViewModel

%hook IGSuggestionsUnitViewModel
- (id)initWithAYMFModel:(id)arg1 headerViewModel:(id)arg2 {
    if ([SCIUtils getBoolPref:@"no_suggested_users"]) {
        SCILogV(@"[SCInsta] Hiding suggested users: main feed welcome section");

        return nil;
    }

    return %orig;
} 
%end

%end


// Suggested users in profile header
%group SCIgIGProfileHeaderView

%hook IGProfileHeaderView
- (id)objectsForListAdapter:(id)arg1 {
    NSArray *originalObjs = %orig();
    NSMutableArray *filteredObjs = [NSMutableArray arrayWithCapacity:[originalObjs count]];

    for (id obj in originalObjs) {
        BOOL shouldHide = NO;

        if ([SCIUtils getBoolPref:@"no_suggested_users"]) {
            if ([obj isKindOfClass:%c(IGProfileChainingModel)]) {
                SCILogV(@"[SCInsta] Hiding suggested users: profile header");

                shouldHide = YES;
            }
        }

        // Populate new objs array
        if (!shouldHide) {
            [filteredObjs addObject:obj];
        }
    }

    return [filteredObjs copy];
}
%end

%end


// Notifications/activity feed
%hook IGActivityFeedViewController
- (id)objectsForListAdapter:(id)arg1 {
    NSArray *originalObjs = %orig();
    NSMutableArray *filteredObjs = [NSMutableArray arrayWithCapacity:[originalObjs count]];

    for (id obj in originalObjs) {
        BOOL shouldHide = NO;

        // Section header 
        if ([obj isKindOfClass:%c(IGLabelItemViewModel)]) {
            // Suggested for you
            if (SCIMatchesEnglishTitle([obj labelTitle], @[@"Suggested for you"], @"suggested header")) {
                if ([SCIUtils getBoolPref:@"no_suggested_users"]) {
                    SCILogV(@"[SCInsta] Hiding suggested users (header: activity feed)");

                    shouldHide = YES;
                }
            }
        }

        // Suggested user
        else if ([obj isKindOfClass:%c(IGDiscoverPeopleItemConfiguration)]) {
            if ([SCIUtils getBoolPref:@"no_suggested_users"]) {
                SCILogV(@"[SCInsta] Hiding suggested users: (user: activity feed)");

                shouldHide = YES;
            }
        }

        // "See all" button
        else if ([obj isKindOfClass:%c(IGSeeAllItemConfiguration)]) {
            if ([SCIUtils getBoolPref:@"no_suggested_users"]) {
                SCILogV(@"[SCInsta] Hiding suggested users: (see all: activity feed)");

                shouldHide = YES;
            }
        }

        // Populate new objs array
        if (!shouldHide) {
            [filteredObjs addObject:obj];
        }
    }

    return [filteredObjs copy];
}
%end

// Profile "following" and "followers" tabs
%hook IGFollowListViewController
- (id)objectsForListAdapter:(id)arg1 {
    NSArray *originalObjs = %orig(arg1);
    NSMutableArray *filteredObjs = [NSMutableArray arrayWithCapacity:[originalObjs count]];

    for (IGStoryTrayViewModel *obj in originalObjs) {
        BOOL shouldHide = NO;

        if ([SCIUtils getBoolPref:@"no_suggested_users"]) {

            // Suggested user
            if ([obj isKindOfClass:%c(IGDiscoverPeopleItemConfiguration)]) {
                SCILogV(@"[SCInsta] Hiding suggested users: follow list suggested user");

                shouldHide = YES;
            }

            // Section header 
            else if ([obj isKindOfClass:%c(IGLabelItemViewModel)]) {

                // "Suggested for you" search results header
                if (SCIMatchesEnglishTitle(SCISafeValueForKey(obj, @"labelTitle"), @[@"Suggested for you"], @"suggested in search")) {
                    shouldHide = YES;
                }

            }

            // See all suggested users
            else if ([obj isKindOfClass:%c(IGSeeAllItemConfiguration)] && ((IGSeeAllItemConfiguration *)obj).destination == 4) {
                SCILogV(@"[SCInsta] Hiding suggested users: follow list suggested user");

                shouldHide = YES;
            }

        }

        // Populate new objs array
        if (!shouldHide) {
            [filteredObjs addObject:obj];
        }
    }

    return [filteredObjs copy];
}
%end
    
%hook IGSegmentedTabControl
- (void)setSegments:(id)segments {
    NSArray *originalObjs = segments;
    NSMutableArray *filteredObjs = [NSMutableArray arrayWithCapacity:[originalObjs count]];

    for (IGStoryTrayViewModel *obj in originalObjs) {
        BOOL shouldHide = NO;

        if ([SCIUtils getBoolPref:@"no_suggested_users"]) {
            if ([obj isKindOfClass:%c(IGFindUsersViewController)]) {
                SCILogV(@"[SCInsta] Hiding suggested users: find users segmented tab");

                shouldHide = YES;
            }
        }

        // Populate new objs array
        if (!shouldHide) {
            [filteredObjs addObject:obj];
        }
    }

    return %orig([filteredObjs copy]);
}
%end

// Suggested subscriptions
%hook IGFanClubSuggestedUsersDataSource
- (id)initWithUserSession:(id)arg1 delegate:(id)arg2 {
    if ([SCIUtils getBoolPref:@"no_suggested_users"]) {
        return nil;
    }

    return %orig(arg1, arg2);
}
%end

// Follow request/discover section (accessed through notifications page)
// Demangled name: IGFriendingCenter.IGFriendingCenterViewController
%hook _TtC17IGFriendingCenter31IGFriendingCenterViewController
- (id)objectsForListAdapter:(id)arg1 {
    NSArray *originalObjs = %orig(arg1);
    NSMutableArray *filteredObjs = [NSMutableArray arrayWithCapacity:[originalObjs count]];

    for (IGStoryTrayViewModel *obj in originalObjs) {
        BOOL shouldHide = NO;

        if ([SCIUtils getBoolPref:@"no_suggested_users"]) {

            // Suggested user
            if ([obj isKindOfClass:%c(IGDiscoverPeopleItemConfiguration)]) {
                SCILogV(@"[SCInsta] Hiding suggested users: follow list suggested user");

                shouldHide = YES;
            }

            // Section header 
            else if ([obj isKindOfClass:%c(IGLabelItemViewModel)]) {

                // "Suggested for you" search results header
                if (SCIMatchesEnglishTitle(SCISafeValueForKey(obj, @"labelTitle"), @[@"Suggested for you"], @"suggested in search")) {
                    shouldHide = YES;
                }

            }

        }

        // Populate new objs array
        if (!shouldHide) {
            [filteredObjs addObject:obj];
        }
    }

    return [filteredObjs copy];
}
%end

// Profile action 3 is "suggested accounts". Anything that is not the expected collection passes untouched.
static id SCIWithoutSuggestAction(id actions) {
    if (![SCIUtils getBoolPref:@"no_suggested_users"] || ![actions isKindOfClass:[NSOrderedSet class]]) return actions;
    NSPredicate *predicate = [NSPredicate predicateWithFormat:@"NOT (SELF IN %@)", @[ @(3) ]];
    return [actions filteredOrderedSetUsingPredicate:predicate];
}

static id SCIWithoutSuggestRows(id rows) {
    if (![rows isKindOfClass:[NSArray class]]) return rows;
    NSMutableArray *filtered = [NSMutableArray new];
    for (id set in rows) [filtered addObject:SCIWithoutSuggestAction(set)];
    return [filtered copy];
}

%hook IGProfileActionBarViewModel
- (id)initWithIdentifier:(id)arg1
                    rows:(id)arg2
     allActionsToDisplay:(id)arg3
         overflowActions:(id)arg4
    actionToBadgeInfoMap:(id)arg5
      allBusinessActions:(id)arg6
 overflowBusinessActions:(id)arg7
     contactSheetActions:(id)arg8
                    user:(id)arg9
   sponsoredInfoProvider:(id)arg10
  profileBackgroundColor:(id)arg11
{
    return %orig(arg1, SCIWithoutSuggestRows(arg2), SCIWithoutSuggestAction(arg3), SCIWithoutSuggestAction(arg4),
                 arg5, arg6, arg7, arg8, arg9, arg10, arg11);
}

// 457 added `isYourToolsEnabled:`.
- (id)initWithIdentifier:(id)arg1
                    rows:(id)arg2
     allActionsToDisplay:(id)arg3
         overflowActions:(id)arg4
    actionToBadgeInfoMap:(id)arg5
      allBusinessActions:(id)arg6
 overflowBusinessActions:(id)arg7
     contactSheetActions:(id)arg8
                    user:(id)arg9
   sponsoredInfoProvider:(id)arg10
  profileBackgroundColor:(id)arg11
      isYourToolsEnabled:(_Bool)arg12
{
    return %orig(arg1, SCIWithoutSuggestRows(arg2), SCIWithoutSuggestAction(arg3), SCIWithoutSuggestAction(arg4),
                 arg5, arg6, arg7, arg8, arg9, arg10, arg11, arg12);
}
%end

%ctor {
    // The hooks outside the groups below. Logos writes this call itself for
    // a file with no %ctor -- and stops the moment there is one, so leaving
    // it out would silence every hook this file did not need to convert.
    %init;

    Class suggestionsUnitViewModel = SCIResolveClass(@"IGSuggestionsUnitViewModel");
    if (suggestionsUnitViewModel) %init(SCIgIGSuggestionsUnitViewModel, IGSuggestionsUnitViewModel = suggestionsUnitViewModel);
    Class profileHeaderView = SCIResolveClass(@"IGProfileHeaderView");
    if (profileHeaderView) %init(SCIgIGProfileHeaderView, IGProfileHeaderView = profileHeaderView);
}
