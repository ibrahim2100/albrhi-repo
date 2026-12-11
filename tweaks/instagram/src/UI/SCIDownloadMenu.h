#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, SCIDownloadChoice) {
    SCIDownloadChoiceSave,
    SCIDownloadChoiceSaveAll,
    SCIDownloadChoiceAudio,
    SCIDownloadChoiceCover,
    SCIDownloadChoiceCopyLink,
};

/// The rows of the download button's hold menu, for the post in front of it. Only what that post
/// can give is listed. Drawing only: what a choice does belongs to the caller.
#ifdef __cplusplus
extern "C" {
#endif

NSArray<UIMenuElement *> *SCIDownloadMenuRows(BOOL isVideo, BOOL hasAudio, NSInteger slides, BOOL hasLink,
                                              void (^chosen)(SCIDownloadChoice choice));

#ifdef __cplusplus
}
#endif
