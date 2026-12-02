//
//  SCITTAdBlock.x
//  Albrhi for TikTok
//
//  Drops a feed item the server marked as an ad, as the model is built.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import "SCITTAdBlock.h"
#import "../../TikTokHeaders.h"
#import "../../Prefs.h"
#import "../../SCILog.h"
#import "../../Diagnostics/SCITTDiagnostics.h"
#import "../Media/SCITTMedia.h"
#import "../Feed/SCITTFeedFilters.h"

static BOOL SCITTModelIsAd(id built) {
    if (!built) return NO;
    if ([built respondsToSelector:@selector(isAds)] && [built isAds]) return YES;
    if ([built respondsToSelector:@selector(isAd)] && [built isAd]) return YES;
    if ([built respondsToSelector:@selector(isAdItem)] && [built isAdItem]) return YES;
    if ([built respondsToSelector:@selector(isAdsOrPseudoAds)] && [built isAdsOrPseudoAds]) return YES;
    return NO;
}

%group AdBlock

%hook AWEAwemeModel

- (instancetype)initWithDictionary:(NSDictionary *)dictionary error:(NSError **)error {
    id built = %orig;
    [SCITTDiagnostics recordModelsSeen:1 droppedAsAds:0];

    if (SCIPrefEnabled(SCIPrefHideAds) && SCITTModelIsAd(built)) {
        [SCITTDiagnostics recordModelsSeen:0 droppedAsAds:1];
        return nil;
    }
    if (SCITTModelIsFilteredOut(built)) return nil;

    return built;
}


%end

%end


/// There is no launch-ad suppression here, and the code that claimed there was is gone.

void SCITTInstallAdBlock(void) {
    if (NSClassFromString(@"AWEAwemeModel")) {
        %init(AdBlock);
        SCILogV(@"ad filter attached to AWEAwemeModel");
    } else {
        SCILogV(@"AWEAwemeModel is not in this build — no ad filter");
    }
}
