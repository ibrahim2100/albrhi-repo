#import "../../Utils.h"
#import "../../InstagramHeaders.h"
#import "../../Compat/SCIResolve.h"

// Disable story data source
%group SCIgIGMainStoryTrayDataSource

%hook IGMainStoryTrayDataSource
- (id)initWithUserSession:(id)arg1 {
    // Not on the Swift rewrite, whose caller may not take nil; see SCIIsSwiftObject.
    if ([SCIUtils getBoolPref:@"hide_stories_tray"] && !SCIIsSwiftObject(self)) {
        SCILogV(@"[SCInsta] Hiding story tray");

        return nil;
    }
    
    return %orig;
}
%end

%end

%ctor {
    Class mainStoryTrayDataSource = SCIResolveClass(@"IGMainStoryTrayDataSource");
    if (mainStoryTrayDataSource) %init(SCIgIGMainStoryTrayDataSource, IGMainStoryTrayDataSource = mainStoryTrayDataSource);
}
