#import "SCIYTDownloadList.h"
#import <AVFoundation/AVFoundation.h>
#import <VideoToolbox/VideoToolbox.h>
#import "../../../Tweak.h"
#import "SCIYTLibrary.h"
#import "../SCIYTAlbum.h"
#import "SCIYTPlayer.h"
#import "SCIYTThumbnails.h"
#import "SCIYTRowCell.h"
#import "../../../SCILog.h"
#import "../../../Prefs.h"
#import "../../../Localization/SCILocalize.h"


@interface SCIYTDownloadList ()
@property (nonatomic) SCIYTJobKind kind;
@property (nonatomic) BOOL shorts;
@property (nonatomic, strong) NSArray<SCIYTJob *> *rows;
/// What the rows were when they were last drawn, so a progress tick can update them in place.
@property (nonatomic, copy) NSString *shape;
@end

@implementation SCIYTDownloadList

- (instancetype)initWithKind:(SCIYTJobKind)kind shorts:(BOOL)shorts {
    // Plain, not inset-grouped -- the app's own scrolling lists are edge to edge, and the
    // grouped style adds a second set of side margins on top of the row's own, doubling
    // up the gutter and pushing the thumbnail in from where the app would put it.
    self = [super initWithStyle:UITableViewStylePlain];
    if (!self) return nil;

    _kind = kind;
    _shorts = shorts && kind == SCIYTJobKindVideo;

    NSString *titleKey = self.shorts ? @"dl_kind_shorts"
                        : (kind == SCIYTJobKindVideo) ? @"dl_kind_video" : @"dl_kind_audio";
    NSString *symbol = self.shorts ? @"bolt.fill"
                     : (kind == SCIYTJobKindVideo) ? @"film" : @"music.note";

    self.title = SCILocalized(titleKey);
    self.tabBarItem = [[UITabBarItem alloc]
        initWithTitle:self.title
                image:[UIImage systemImageNamed:symbol]
                  tag:kind];
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];

    // Plain, not inset-grouped, and with nothing drawn between rows.
    //
    // The grouping chrome was doing the job the cards now do, and doing both is a box inside
    // a box. Separators go for the same reason: a card already says where one thing ends.
    self.tableView.rowHeight = [SCIYTRowCell heightForKind:self.kind];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.backgroundColor = [UIColor clearColor];
    self.tableView.showsVerticalScrollIndicator = NO;
    self.tableView.contentInset = UIEdgeInsetsMake(2, 0, 24, 0);
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;

    [[NSNotificationCenter defaultCenter] addObserver:self
                                             selector:@selector(reload)
                                                 name:SCIYTLibraryDidChangeNotification
                                               object:nil];
    [self reload];
}

- (void)dealloc {
    [[NSNotificationCenter defaultCenter] removeObserver:self];
}

- (void)close { [self dismissViewControllerAnimated:YES completion:nil]; }

- (NSArray<SCIYTJob *> *)everything {
    NSMutableArray<SCIYTJob *> *mine = [NSMutableArray array];
    for (SCIYTJob *job in [SCIYTLibrary shared].jobs) {
        if (job.kind != self.kind) continue;

        // Only checked for video: audio has no Shorts split, and a Short saved as sound
        // belongs with every other saved sound rather than nowhere at all.
        if (self.kind == SCIYTJobKindVideo && job.isShort != self.shorts) continue;

        [mine addObject:job];
    }
    return mine;
}

- (void)setFilter:(NSString *)filter {
    _filter = [filter copy];
    self.shape = nil;
    if (self.isViewLoaded) [self reload];
}

- (void)setSort:(SCIYTListSort)sort {
    _sort = sort;
    self.shape = nil;
    if (self.isViewLoaded) [self reload];
}

- (NSArray<SCIYTJob *> *)arranged {
    NSArray<SCIYTJob *> *mine = [self everything];

    if (self.filter.length) {
        mine = [mine filteredArrayUsingPredicate:[NSPredicate predicateWithBlock:^BOOL(SCIYTJob *job, __unused id bindings) {
            return [job.title localizedStandardContainsString:self.filter];
        }]];
    }

    SCIYTListSort sort = self.sort;
    return [mine sortedArrayUsingComparator:^NSComparisonResult(SCIYTJob *a, SCIYTJob *b) {
        // What is still being fetched stays at the top whatever the order: it is what somebody
        // opening this screen mid-download came to look at.
        BOOL aBusy = a.state != SCIYTJobStateDone, bBusy = b.state != SCIYTJobStateDone;
        if (aBusy != bBusy) return aBusy ? NSOrderedAscending : NSOrderedDescending;

        if (sort == SCIYTListSortLargest && a.bytes != b.bytes) {
            return a.bytes > b.bytes ? NSOrderedAscending : NSOrderedDescending;
        }
        if (sort == SCIYTListSortName) return [a.title ?: @"" localizedStandardCompare:b.title ?: @""];
        return [b.createdAt ?: [NSDate distantPast] compare:a.createdAt ?: [NSDate distantPast]];
    }];
}

- (void)reload {
    NSArray<SCIYTJob *> *mine = [self arranged];

    NSMutableString *shape = [NSMutableString string];
    for (SCIYTJob *job in mine) {
        [shape appendFormat:@"%@:%ld:%@|", job.identifier, (long)job.state, job.title];
    }

    // A download reports progress several times a second. Redrawing the table for that would
    // close a menu somebody has open and jump a swipe half made, so the same rows in the same
    // states are only refilled.
    BOOL same = [shape isEqualToString:self.shape];
    self.shape = shape;
    self.rows = mine;

    if (same) {
        for (NSIndexPath *path in self.tableView.indexPathsForVisibleRows) {
            if ((NSUInteger)path.row >= mine.count) continue;
            SCIYTRowCell *cell = (SCIYTRowCell *)[self.tableView cellForRowAtIndexPath:path];
            if ([cell isKindOfClass:[SCIYTRowCell class]]) [self fill:cell with:mine[(NSUInteger)path.row]];
        }
        return;
    }

    [self.tableView reloadData];
    [self updateEmptyState];

    // Stills and lengths are made after the list is on screen, never while it is being
    // drawn: opening thirty assets to fill a table is how a list arrives late.
    for (SCIYTJob *job in mine) {
        if (job.state != SCIYTJobStateDone) continue;
        [SCIYTThumbnails prepare:job completion:^(UIImage *image) {
            self.shape = nil;
            [self.tableView reloadData];
        }];
    }
}

/// A symbol, a line and what to do about it, in the middle of the screen.
- (void)updateEmptyState {
    if (self.rows.count) {
        self.tableView.backgroundView = nil;
        return;
    }

    BOOL searching = self.filter.length > 0;
    NSString *symbol = searching ? @"magnifyingglass"
                     : self.shorts ? @"bolt" : self.kind == SCIYTJobKindVideo ? @"film.stack" : @"music.note.list";

    UIImageView *glyph = [[UIImageView alloc] initWithImage:
        [UIImage systemImageNamed:symbol
                withConfiguration:[UIImageSymbolConfiguration configurationWithPointSize:42 weight:UIImageSymbolWeightRegular]]];
    glyph.tintColor = UIColor.tertiaryLabelColor;
    glyph.contentMode = UIViewContentModeCenter;

    UILabel *title = [[UILabel alloc] init];
    title.text = SCILocalized(searching ? @"dl_search_empty" : @"dl_centre_empty");
    title.font = [UIFont systemFontOfSize:17 weight:UIFontWeightSemibold];
    title.textColor = UIColor.labelColor;

    UILabel *hint = [[UILabel alloc] init];
    hint.text = searching ? nil : SCILocalized(@"dl_centre_empty_hint");
    hint.font = [UIFont systemFontOfSize:14];
    hint.textColor = UIColor.secondaryLabelColor;
    hint.numberOfLines = 0;
    title.textAlignment = hint.textAlignment = NSTextAlignmentCenter;

    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[glyph, title, hint]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    stack.translatesAutoresizingMaskIntoConstraints = NO;

    UIView *host = [[UIView alloc] init];
    [host addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.centerYAnchor constraintEqualToAnchor:host.centerYAnchor constant:-40],
        [stack.leadingAnchor constraintEqualToAnchor:host.leadingAnchor constant:44],
        [stack.trailingAnchor constraintEqualToAnchor:host.trailingAnchor constant:-44],
    ]];
    self.tableView.backgroundView = host;
}

// MARK: - Rows

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    return (NSInteger)self.rows.count;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    SCIYTRowCell *cell = [tableView dequeueReusableCellWithIdentifier:@"row"];
    if (!cell) {
        cell = [[SCIYTRowCell alloc] initWithStyle:UITableViewCellStyleDefault
                                   reuseIdentifier:@"row"];
    }

    [self fill:cell with:self.rows[(NSUInteger)indexPath.row]];
    return cell;
}

/// The row, and the one button at its end: everything that can be done with it, where it can be
/// seen. It used to be reachable only by swiping, which nothing on the screen suggested.
- (void)fill:(SCIYTRowCell *)cell with:(SCIYTJob *)job {
    [cell fillWith:job
           artwork:[SCIYTThumbnails cached:job]
           playing:[[SCIYTPlayer nowPlaying] isEqual:job]];
    cell.menuButton.menu = [self menuForJob:job from:cell.menuButton];
}

- (UIAction *)action:(NSString *)key symbol:(NSString *)symbol run:(void (^)(void))run {
    return [UIAction actionWithTitle:SCILocalized(key)
                               image:[UIImage systemImageNamed:symbol]
                          identifier:nil
                             handler:^(__unused UIAction *action) { run(); }];
}

- (UIMenu *)menuForJob:(SCIYTJob *)job from:(UIView *)source {
    NSMutableArray<UIMenuElement *> *items = [NSMutableArray array];
    BOOL done = job.state == SCIYTJobStateDone;

    UIAction *remove = [self action:done ? @"delete" : @"dl_cancel_download"
                             symbol:done ? @"trash" : @"xmark.circle"
                                run:^{
        [self confirmDelete:job then:^{
            [SCIYTThumbnails forget:job];
            [[SCIYTLibrary shared] remove:job];
        }];
    }];
    remove.attributes = UIMenuElementAttributesDestructive;

    if (done) {
        [items addObject:[self action:@"dl_play" symbol:@"play.fill" run:^{ [self play:job]; }]];
        [items addObject:[self action:@"dl_share" symbol:@"square.and.arrow.up" run:^{ [self share:job from:source]; }]];
        // Sound has no place in Photos, so it is not offered rather than offered and refused.
        if (job.kind != SCIYTJobKindAudio) {
            [items addObject:[self action:@"dl_to_photos" symbol:@"photo" run:^{ [self sendToPhotos:job]; }]];
        } else {
            NSArray<SCIYTJob *> *siblings = [self albumTracksOf:job];
            if (siblings.count > 1) {
                [items addObject:[self action:@"dl_share_album" symbol:@"square.stack" run:^{ [self shareAlbum:siblings from:source]; }]];
            }
        }
        [items addObject:[self action:@"dl_rename" symbol:@"pencil" run:^{ [self askToRename:job]; }]];
    } else if (job.state == SCIYTJobStateFailed && job.recipe) {
        [items addObject:[self action:@"dl_retry" symbol:@"arrow.clockwise" run:^{ [[SCIYTLibrary shared] retry:job]; }]];
    }

    [items addObject:remove];
    return [UIMenu menuWithTitle:@"" children:items];
}

- (UIContextMenuConfiguration *)tableView:(UITableView *)tableView
    contextMenuConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath point:(CGPoint)point {
    if ((NSUInteger)indexPath.row >= self.rows.count) return nil;
    SCIYTJob *job = self.rows[(NSUInteger)indexPath.row];
    UIView *source = [tableView cellForRowAtIndexPath:indexPath];

    return [UIContextMenuConfiguration configurationWithIdentifier:nil previewProvider:nil
                                                    actionProvider:^UIMenu *(__unused NSArray<UIMenuElement *> *suggested) {
        return [self menuForJob:job from:source];
    }];
}

- (void)sendToPhotos:(SCIYTJob *)job {
    [[SCIYTLibrary shared] export:job completion:^(BOOL ok, NSString *detail) {
        if (!ok) {
            [self say:detail ?: SCILocalized(@"dl_failed")];
            return;
        }

        // Kept in both places unless asked otherwise. Photos is where a video goes to be kept;
        // the Centre is where it goes to be played -- and deciding for someone that they wanted
        // only one of those is not this tweak's call.
        if (!SCIPrefEnabled(SCIPrefTidyAfterPhotos)) {
            [self say:SCILocalized(@"dl_saved")];
            return;
        }

        [SCIYTThumbnails forget:job];
        [[SCIYTLibrary shared] remove:job];
        [self say:SCILocalized(@"dl_saved_and_removed")];
    }];
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    if ((NSUInteger)indexPath.row >= self.rows.count) return;

    [self play:self.rows[(NSUInteger)indexPath.row]];
}

- (void)play:(SCIYTJob *)job {
    // A download that failed and can be asked again: the row itself is the retry button, and what it
    // had already fetched is kept, so asking again continues rather than starting over.
    if (job.state == SCIYTJobStateFailed && job.recipe) {
        [[[UIImpactFeedbackGenerator alloc] initWithStyle:UIImpactFeedbackStyleLight] impactOccurred];
        [[SCIYTLibrary shared] retry:job];
        return;
    }

    if (job.state != SCIYTJobStateDone) return;

    if (![job fileURL]) { [[SCIYTLibrary shared] remove:job]; return; }

    // Everything that is playable in this list, in the order it is shown. The row that
    // was tapped is where it starts, and next runs down the rest.
    NSMutableArray<SCIYTJob *> *queue = [NSMutableArray array];
    NSUInteger start = 0;
    for (SCIYTJob *candidate in self.rows) {
        if (candidate.state != SCIYTJobStateDone) continue;
        if (candidate == job) start = queue.count;
        [queue addObject:candidate];
    }

    // An AV1 file this iPhone cannot decode would open a player that shows nothing. Said first,
    // with the way out: the file is intact, and an app that can play it is one share away.
    if ([self fileIsAV1ThisDeviceCannotPlay:[job fileURL]]) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:SCILocalized(@"dl_av1_unplayable_title")
                                                                       message:SCILocalized(@"dl_av1_unplayable_msg")
                                                                preferredStyle:UIAlertControllerStyleAlert];
        NSURL *file = [job fileURL];
        [alert addAction:[UIAlertAction actionWithTitle:SCILocalized(@"dl_share") style:UIAlertActionStyleDefault
                                                handler:^(__unused UIAlertAction *action) {
            UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];
            sheet.popoverPresentationController.sourceView = self.view;
            sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(self.view.bounds), CGRectGetMidY(self.view.bounds), 1, 1);
            [self presentViewController:sheet animated:YES completion:nil];
        }]];
        [alert addAction:[UIAlertAction actionWithTitle:SCILocalized(@"ok") style:UIAlertActionStyleCancel handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    [SCIYTPlayer presentFrom:self jobs:queue start:start];
}

/// Whether the file's picture is AV1 and this device has no AV1 decoder. Read from the file's
/// own track description, not from the title or the quality label a person could have renamed.
- (BOOL)fileIsAV1ThisDeviceCannotPlay:(NSURL *)url {
    if (!url) return NO;

    AVURLAsset *asset = [AVURLAsset URLAssetWithURL:url options:nil];
    for (AVAssetTrack *track in [asset tracksWithMediaType:AVMediaTypeVideo]) {
        for (id description in track.formatDescriptions) {
            CMFormatDescriptionRef format = (__bridge CMFormatDescriptionRef)description;
            if (CMFormatDescriptionGetMediaSubType(format) == kCMVideoCodecType_AV1) {
                return !VTIsHardwareDecodeSupported(kCMVideoCodecType_AV1);
            }
        }
    }
    return NO;
}

// MARK: - Swipes

/// One swipe, one thing: deleting. Everything else is on the row's button.
- (UISwipeActionsConfiguration *)tableView:(UITableView *)tableView
    trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)indexPath {

    if ((NSUInteger)indexPath.row >= self.rows.count) return nil;
    SCIYTJob *job = self.rows[(NSUInteger)indexPath.row];

    UIContextualAction *remove =
        [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive
                                                title:SCILocalized(job.state == SCIYTJobStateDone ? @"delete" : @"dl_cancel_download")
                                              handler:^(UIContextualAction *action,
                                                        UIView *source,
                                                        void (^done)(BOOL)) {
        // Asked first. A swipe is easy to make by accident on a list you are scrolling,
        // and what it destroys took minutes to fetch and cannot be recovered -- the file is
        // gone from the device, not moved to a bin.
        [self confirmDelete:job then:^{
            [SCIYTThumbnails forget:job];
            [[SCIYTLibrary shared] remove:job];
        }];
        done(YES);
    }];

    return [UISwipeActionsConfiguration configurationWithActions:@[remove]];
}

/// Asks before destroying something, and says what.
///
/// Named rather than generic: "Delete this?" beside a list of forty saves is a question
/// nobody can answer confidently. The title is in the message.
- (void)confirmDelete:(SCIYTJob *)job then:(void (^)(void))go {
    UIAlertController *ask = [UIAlertController
        alertControllerWithTitle:SCILocalized(@"dl_delete_title")
                         message:[NSString stringWithFormat:SCILocalized(@"dl_delete_body"),
                                  job.title ?: @""]
                  preferredStyle:UIAlertControllerStyleAlert];

    [ask addAction:[UIAlertAction actionWithTitle:SCILocalized(@"cancel")
                                            style:UIAlertActionStyleCancel
                                          handler:nil]];

    [ask addAction:[UIAlertAction actionWithTitle:SCILocalized(@"delete")
                                            style:UIAlertActionStyleDestructive
                                          handler:^(__unused UIAlertAction *action) {
        if (go) go();
    }]];

    [self presentViewController:ask animated:YES completion:nil];
}

- (void)askToRename:(SCIYTJob *)job {
    UIAlertController *ask =
        [UIAlertController alertControllerWithTitle:SCILocalized(@"dl_rename")
                                            message:nil
                                     preferredStyle:UIAlertControllerStyleAlert];

    [ask addTextFieldWithConfigurationHandler:^(UITextField *field) {
        field.text = job.title;
        field.clearButtonMode = UITextFieldViewModeWhileEditing;

        // Selected rather than left with the caret at the end. Renaming usually means
        // replacing, and making someone hold backspace through a YouTube title is a small
        // cruelty.
        field.selectedTextRange = [field textRangeFromPosition:field.beginningOfDocument
                                                    toPosition:field.endOfDocument];
    }];

    __weak __typeof(self) weakSelf = self;
    [ask addAction:[UIAlertAction actionWithTitle:SCILocalized(@"ok")
                                            style:UIAlertActionStyleDefault
                                          handler:^(__unused UIAlertAction *action) {
        NSString *typed = ask.textFields.firstObject.text;
        if (![[SCIYTLibrary shared] rename:job to:typed]) {
            [weakSelf say:SCILocalized(@"dl_rename_failed")];
        }
    }]];

    [ask addAction:[UIAlertAction actionWithTitle:SCILocalized(@"cancel")
                                            style:UIAlertActionStyleCancel
                                          handler:nil]];

    [self presentViewController:ask animated:YES completion:nil];
}

- (void)share:(SCIYTJob *)job from:(UIView *)source {
    NSURL *file = [job fileURL];
    if (!file) return;

    UIActivityViewController *sheet =
        [[UIActivityViewController alloc] initWithActivityItems:@[file] applicationActivities:nil];

    UIView *anchor = source ?: self.view;
    sheet.popoverPresentationController.sourceView = anchor;
    sheet.popoverPresentationController.sourceRect =
        CGRectMake(CGRectGetMidX(anchor.bounds), CGRectGetMidY(anchor.bounds), 1, 1);

    [self presentViewController:sheet animated:YES completion:nil];
}

/// The finished sounds of the same album as `job`, in album order. Only an album that was saved as
/// one (a playlist, with track numbers) counts: sounds that merely share a channel are not an album.
- (NSArray<SCIYTJob *> *)albumTracksOf:(SCIYTJob *)job {
    if (!job.album.length || job.trackNumber <= 0) return @[];
    NSMutableArray<NSDictionary *> *entries = [NSMutableArray array];
    for (SCIYTJob *candidate in [SCIYTLibrary shared].jobs) {
        if (candidate.state != SCIYTJobStateDone || candidate.kind != SCIYTJobKindAudio) continue;
        if (![candidate.album isEqualToString:job.album] || candidate.trackNumber <= 0 || ![candidate fileURL]) continue;
        [entries addObject:@{@"title": candidate.title ?: @"", @"track": @(candidate.trackNumber), @"job": candidate}];
    }
    NSMutableArray<SCIYTJob *> *ordered = [NSMutableArray array];
    for (NSDictionary *entry in [SCIYTAlbum orderedTracks:entries]) [ordered addObject:entry[@"job"]];
    return ordered;
}

/// Copies the album's files, named "01 Title.m4a" and so on, into a folder of the album's name and
/// hands them to the share sheet: AirDrop to a Mac puts them in Music as one album, "Save to Files"
/// keeps the folder, and any player takes them in order.
- (void)shareAlbum:(NSArray<SCIYTJob *> *)tracks from:(UIView *)source {
    NSFileManager *files = [NSFileManager defaultManager];
    NSString *name = [SCIYTAlbum folderNameForAlbum:tracks.firstObject.album];
    NSURL *folder = [[NSURL fileURLWithPath:NSTemporaryDirectory()] URLByAppendingPathComponent:[@"albrhi-album-" stringByAppendingString:name]];
    [files removeItemAtURL:folder error:nil];
    [files createDirectoryAtURL:folder withIntermediateDirectories:YES attributes:nil error:nil];

    NSMutableArray<NSURL *> *staged = [NSMutableArray array];
    NSInteger total = tracks.firstObject.trackCount ?: (NSInteger)tracks.count;
    for (SCIYTJob *track in tracks) {
        NSURL *file = [track fileURL];
        if (!file) continue;
        NSString *fileName = [SCIYTAlbum fileNameForTrack:track.trackNumber of:total title:track.title extension:file.pathExtension];
        NSURL *copy = [folder URLByAppendingPathComponent:fileName];
        if ([files copyItemAtURL:file toURL:copy error:nil]) [staged addObject:copy];
    }
    if (!staged.count) return;

    UIActivityViewController *sheet = [[UIActivityViewController alloc] initWithActivityItems:staged applicationActivities:nil];
    UIView *anchor = source ?: self.view;
    sheet.popoverPresentationController.sourceView = anchor;
    sheet.popoverPresentationController.sourceRect = CGRectMake(CGRectGetMidX(anchor.bounds), CGRectGetMidY(anchor.bounds), 1, 1);
    [self presentViewController:sheet animated:YES completion:nil];
}

- (void)say:(NSString *)message {
    if (!message.length) return;

    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:SCILocalized(@"dl_title")
                                            message:message
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:SCILocalized(@"ok")
                                              style:UIAlertActionStyleDefault
                                            handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
