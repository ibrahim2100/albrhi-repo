#import "SCIDownloadMenu.h"
#import "../Localization/SCILocalize.h"

static UIAction *SCIMenuRow(NSString *title, NSString *symbol, SCIDownloadChoice choice,
                            void (^chosen)(SCIDownloadChoice)) {
    return [UIAction actionWithTitle:title
                               image:[UIImage systemImageNamed:symbol]
                          identifier:nil
                             handler:^(__kindof UIAction *action) {
        chosen(choice);
    }];
}

NSArray<UIMenuElement *> *SCIDownloadMenuRows(BOOL isVideo, BOOL hasAudio, NSInteger slides, BOOL hasLink,
                                              void (^chosen)(SCIDownloadChoice)) {
    NSMutableArray<UIMenuElement *> *rows = [NSMutableArray array];

    [rows addObject:SCIMenuRow([SCILocalize stringForKey:(isVideo ? @"dm_save_video" : @"dm_save_photo")],
                               (isVideo ? @"arrow.down.circle" : @"photo"), SCIDownloadChoiceSave, chosen)];
    if (slides > 1) {
        NSString *all = [NSString stringWithFormat:[SCILocalize stringForKey:@"dm_save_all"], (long)slides];
        [rows addObject:SCIMenuRow(all, @"square.stack.3d.down.right", SCIDownloadChoiceSaveAll, chosen)];
    }
    if (hasAudio) {
        [rows addObject:SCIMenuRow([SCILocalize stringForKey:@"dm_audio"], @"waveform", SCIDownloadChoiceAudio, chosen)];
    }
    if (isVideo) {
        [rows addObject:SCIMenuRow([SCILocalize stringForKey:@"dm_cover"], @"photo.on.rectangle", SCIDownloadChoiceCover, chosen)];
    }
    if (hasLink) {
        [rows addObject:SCIMenuRow([SCILocalize stringForKey:@"dm_copy_link"], @"link", SCIDownloadChoiceCopyLink, chosen)];
    }
    return rows;
}
