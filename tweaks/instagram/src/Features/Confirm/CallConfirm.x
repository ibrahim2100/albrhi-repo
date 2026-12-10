#import "../../Utils.h"

%hook IGDirectThreadCallButtonsCoordinator

// 450 and later dropped the sender of both taps (`v16@0:8`).
- (void)_didTapAudioButton {
    if ([SCIUtils getBoolPref:@"call_confirm"]) {
        [SCIUtils showConfirmation:^(void) {
            %orig;
        }];
    } else {
        %orig;
    }
}

- (void)_didTapVideoButton {
    if ([SCIUtils getBoolPref:@"call_confirm"]) {
        [SCIUtils showConfirmation:^(void) {
            %orig;
        }];
    } else {
        %orig;
    }
}

// Voice Call
- (void)_didTapAudioButton:(id)arg1 {
    if ([SCIUtils getBoolPref:@"call_confirm"]) {
        SCILogV(@"[SCInsta] Call confirm triggered");

        [SCIUtils showConfirmation:^(void) {
            %orig;
        }];
    } else {
        return %orig;
    }
}

// Video Call
- (void)_didTapVideoButton:(id)arg1 {
    if ([SCIUtils getBoolPref:@"call_confirm"]) {
        SCILogV(@"[SCInsta] Call confirm triggered");
        
        [SCIUtils showConfirmation:^(void) {
            %orig;
        }];
    } else {
        return %orig;
    }
}
%end