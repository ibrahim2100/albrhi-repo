//
//  SCITTConfirm.x
//  Albrhi for TikTok
//
//  Asks before a like and before a follow.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <UIKit/UIKit.h>
#import <objc/runtime.h>
#import "SCITTConfirm.h"
#import "../../Prefs.h"
#import "../../SCILog.h"
#import "../../Localization/SCILocalize.h"
#import "../../UI/SCITTSheet.h"

@interface TTKFeedInteractionLikeManager : NSObject
- (void)onLikeButtonClicked;
- (void)doubleTapLikeWithAnimation:(id)animation;
@end

@interface AWEPlayInteractionUserAvatarElement : NSObject
- (void)onFollowViewClicked:(id)sender;
@end

@interface AWEIMProfileRelationView : UIView
- (void)p_didTapFollowButton;
@end

@interface AWECommentModel : NSObject
- (BOOL)userDigged;
@end

@interface AWECommentPanelBaseCell : UITableViewCell
- (void)onLikeAction:(id)sender;
- (void)onDislikeAction:(id)sender;
- (id)commentModel;
@end

/// Raised only while a confirmed action is being replayed.
static BOOL sciReplaying = NO;

static NSUInteger sciAsked = 0;
static NSUInteger sciAllowed = 0;

/// There is no third counter, and that is deliberate: a refusal is `asked - allowed`.

/// Which of the four attached, recorded at install so "it never asks" is not four silent causes.
static NSMutableArray<NSString *> *sciAttached = nil;

/// Asks, and calls `proceed` only on yes.
static void SCITTAsk(NSString *title, NSString *symbol, void (^proceed)(void)) {
    if (![SCITTSheet canPresent]) {
        SCILogV(@"confirm: nowhere to present, letting it through");
        proceed();
        return;
    }

    sciAsked++;

    [SCITTSheet showTitle:title
                  message:nil
                   symbol:symbol
                  actions:@[
        [SCITTSheetAction title:SCILocalized(@"confirm_yes")
                         symbol:@"checkmark"
                        primary:YES
                        handler:^{
            sciAllowed++;
            proceed();
        }],
    ]
                   cancel:SCILocalized(@"photos_cancel")];
}


%group Confirm

%hook TTKFeedInteractionLikeManager

- (void)onLikeButtonClicked {
    if (sciReplaying || !SCIPrefEnabled(SCIPrefConfirmLike)) {
        %orig;
        return;
    }

    SCITTAsk(SCILocalized(@"confirm_like_title"), @"heart.fill", ^{
        sciReplaying = YES;
        [self onLikeButtonClicked];
        sciReplaying = NO;
    });
}

- (void)doubleTapLikeWithAnimation:(id)animation {
    if (sciReplaying || !SCIPrefEnabled(SCIPrefConfirmLike)) {
        %orig;
        return;
    }

    SCITTAsk(SCILocalized(@"confirm_like_title"), @"heart.fill", ^{
        sciReplaying = YES;
        [self doubleTapLikeWithAnimation:animation];
        sciReplaying = NO;
    });
}

%end

%hook AWEPlayInteractionUserAvatarElement

// The follow button on the feed's own rail, beside the avatar.
- (void)onFollowViewClicked:(id)sender {
    if (sciReplaying || !SCIPrefEnabled(SCIPrefConfirmFollow)) {
        %orig;
        return;
    }

    SCITTAsk(SCILocalized(@"confirm_follow_title"), @"person.badge.plus", ^{
        sciReplaying = YES;
        [self onFollowViewClicked:sender];
        sciReplaying = NO;
    });
}

%end

%hook AWEIMProfileRelationView

- (void)p_didTapFollowButton {
    if (sciReplaying || !SCIPrefEnabled(SCIPrefConfirmFollow)) {
        %orig;
        return;
    }

    SCITTAsk(SCILocalized(@"confirm_follow_title"), @"person.badge.plus", ^{
        sciReplaying = YES;
        [self p_didTapFollowButton];
        sciReplaying = NO;
    });
}

%end

%end


%group ConfirmComments

%hook AWECommentPanelBaseCell

- (void)onLikeAction:(id)sender {
    if (sciReplaying || !SCIPrefEnabled(SCIPrefConfirmCommentLike)) {
        %orig;
        return;
    }

    id model = [self respondsToSelector:@selector(commentModel)] ? [self commentModel] : nil;
    BOOL alreadyLiked = model && [model respondsToSelector:@selector(userDigged)] && [(AWECommentModel *)model userDigged];
    if (alreadyLiked) {
        %orig;
        return;
    }

    SCITTAsk(SCILocalized(@"confirm_comment_like_title"), @"heart.fill", ^{
        sciReplaying = YES;
        [self onLikeAction:sender];
        sciReplaying = NO;
    });
}

- (void)onDislikeAction:(id)sender {
    if (sciReplaying || !SCIPrefEnabled(SCIPrefConfirmCommentDislike)) {
        %orig;
        return;
    }

    SCITTAsk(SCILocalized(@"confirm_comment_dislike_title"), @"hand.thumbsdown.fill", ^{
        sciReplaying = YES;
        [self onDislikeAction:sender];
        sciReplaying = NO;
    });
}

%end
%end


void SCITTInstallConfirm(void) {
    sciAttached = [NSMutableArray array];

    if (NSClassFromString(@"TTKFeedInteractionLikeManager")) [sciAttached addObject:@"like"];
    if (NSClassFromString(@"AWEPlayInteractionUserAvatarElement")) [sciAttached addObject:@"follow (feed)"];
    if (NSClassFromString(@"AWEIMProfileRelationView")) [sciAttached addObject:@"follow (profile)"];

    // The comment cell is its own group: a build whose cell lacks either action must not cost the video's like and follow.
    Class cell = NSClassFromString(@"AWECommentPanelBaseCell");
    Method like = cell ? class_getInstanceMethod(cell, sel_registerName("onLikeAction:")) : NULL;
    Method dislike = cell ? class_getInstanceMethod(cell, sel_registerName("onDislikeAction:")) : NULL;
    const char *likeTypes = like ? method_getTypeEncoding(like) : NULL;
    const char *dislikeTypes = dislike ? method_getTypeEncoding(dislike) : NULL;
    if (likeTypes && dislikeTypes && strcmp(likeTypes, "v24@0:8@16") == 0 && strcmp(dislikeTypes, "v24@0:8@16") == 0) {
        %init(ConfirmComments);
        [sciAttached addObject:@"comment like/dislike"];
    }

    %init(Confirm);
    SCILogV(@"confirmations installed: %@", [sciAttached componentsJoinedByString:@", "]);
}

NSString *SCITTConfirmReport(void) {
    NSString *where = sciAttached.count
        ? [sciAttached componentsJoinedByString:@", "]
        : @"no confirmation class in this build";

    NSString *on = [NSString stringWithFormat:@"like %@ · follow %@ · comment like %@ · comment dislike %@",
        SCIPrefEnabled(SCIPrefConfirmLike) ? @"on" : @"off",
        SCIPrefEnabled(SCIPrefConfirmFollow) ? @"on" : @"off",
        SCIPrefEnabled(SCIPrefConfirmCommentLike) ? @"on" : @"off",
        SCIPrefEnabled(SCIPrefConfirmCommentDislike) ? @"on" : @"off"];

    return [NSString stringWithFormat:@"%@ | %@ | asked %lu, allowed %lu, refused %lu",
        on, where, (unsigned long)sciAsked, (unsigned long)sciAllowed,
        (unsigned long)(sciAsked - sciAllowed)];
}
