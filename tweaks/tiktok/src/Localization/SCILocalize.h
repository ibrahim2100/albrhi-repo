#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// The string for `key` in the device's language, English otherwise.
NSString *SCILocalized(NSString *key);

/// "ar", "en", or nil for whatever the phone prefers. Chosen at the top of the settings screen.
NSString *_Nullable SCILanguageOverride(void);
void SCISetLanguageOverride(NSString *_Nullable code);
BOOL SCIInterfaceIsArabic(void);

NS_ASSUME_NONNULL_END
