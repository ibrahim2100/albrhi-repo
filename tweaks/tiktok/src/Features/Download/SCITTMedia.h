//
//  SCITTMedia.h
//  Albrhi for TikTok
//
//  The video (or photo post) on screen, resolved into the links a download can use.
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

@class AWEAwemeModel;

NS_ASSUME_NONNULL_BEGIN

@interface SCITTMediaItem : NSObject
/// The first candidate, for callers that only want one.
@property (nonatomic, copy) NSURL *url;

/// Every http(s) link the resolver found, in the order the chains produced them. One chain resolving is not the same as it resolving the video
/// (a link once produced an audio-only file), so the downloader tries them in turn and keeps the first file that carries a video track.
@property (nonatomic, copy) NSArray<NSURL *> *candidates;

/// Which accessor each entry of `candidates` came from, in the same order. The downloader prefers a clean copy over a watermarked one by it
/// (`downloadURL` is the watermarked save copy and usually the largest file, so size alone stamps a watermark on every download).
@property (nonatomic, copy) NSArray<NSString *> *candidateOrigins;

/// The pictures of a photo post, in order; empty for a video. Derived from `photoVariants`, never stored beside it.
@property (nonatomic, readonly) NSArray<NSURL *> *photoURLs;

/// Every link each picture is offered under, in preference order, one inner array per picture: a variant can be unreadable on this phone (a VVC
/// still, which iOS cannot decode) while the picture is fine.
@property (nonatomic, copy) NSArray<NSArray<NSURL *> *> *photoVariants;

/// Which of `photoURLs` the album was showing, or `NSNotFound`.
@property (nonatomic, assign) NSUInteger photoIndex;

/// TikTok's id for this post, or nil. Identifies the item for its model (`+itemForModel:`) and keys the optional external-HD switch.
@property (nonatomic, copy) NSString *itemID;

/// The post's own sound, when it has one and it could be resolved (set for photo posts only).
@property (nonatomic, copy, nullable) NSURL *audioURL;

@property (nonatomic, copy) NSDate *seen;

/// When the video was published (`AWEAwemeModel.createTime`), or nil. Kept on the item: the model is walked once, where it is held, and a label
/// that reached back for it on every layout pass is the shape of thing that crashed this app once.
@property (nonatomic, copy, nullable) NSDate *posted;

/// The video's region as a flag ("🇸🇦"), drawn over the rail. Nil when the model carries none.
@property (nonatomic, copy, nullable) NSString *stats;
@end


@interface SCITTMedia : NSObject

/// The item for the video a view is showing, resolved when that video is shown and not before: one walk straight away, another after 0.4 s while
/// nothing came out, and up to two more while the gears are still arriving, never one per layout pass. Asked of the model the button belongs to,
/// so it is never the newest capture (the feed also resolves the videos around the visible one). Main thread.
+ (nullable SCITTMediaItem *)settledItemForModel:(id)model;

/// The item resolved for *this* model, found by its own id, or nil.
+ (nullable SCITTMediaItem *)itemForModel:(id)model;

/// Resolves a model now, for a tap: the file saved is never older than the tap. Only for a model the app has finished building and is showing
/// (never from its `-init`: walking its children there crashed the app in 0.12.0).
+ (void)captureSettledModel:(AWEAwemeModel *)model;

/// The post's own sound (`AWEAwemeModel.music.playURL`), for any post. Nil when it has none.
+ (nullable NSURL *)soundURLForModel:(id)model;

/// Re-reads the picture the photo album is showing now, from the paging controller (`activePhotoAlbumController.currentIndex`): the album
/// model's own `currentIndex` is set once when the post is built and does not follow a swipe.
+ (void)refreshPhotoIndexFromController:(id)controller item:(nullable SCITTMediaItem *)item;

/// Which accessor a picture link came from ("originPhotoURL", "template rewrite"...): the saver reports the variant it used, so "it saved, but
/// with a watermark" is a fact in the report.
+ (nullable NSString *)photoOriginFor:(NSURL *)url;

// MARK: Status report

/// The last photo post walked, step by step: holder class, list accessor, entries, links, index.
+ (NSString *)photoReport;

/// Every gear the last settled video offered, with the chosen one marked ("the picker chose wrong" against "there was nothing better").
+ (NSString *)gearLadder;

/// Resolutions tried and succeeded, the chain that won, and what the last failed attempt said.
+ (NSString *)lastAttemptState;

/// Live-runtime dumps of the accessors a class answers, filtered by keyword: for when a guessed accessor turns out not to exist on a build.
+ (NSString *)candidateAccessorsOnAwemeModel;
+ (NSString *)accessorsOnClassNamed:(NSString *)className matching:(NSArray<NSString *> *)keywords;

@end

NS_ASSUME_NONNULL_END
