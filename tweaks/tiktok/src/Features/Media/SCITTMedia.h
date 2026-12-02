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

/// Every http(s) link the resolver found, in the order the chains produced them.
@property (nonatomic, copy) NSArray<NSURL *> *candidates;

/// Which accessor each entry of `candidates` came from, in the same order.
@property (nonatomic, copy) NSArray<NSString *> *candidateOrigins;

/// The pictures of a photo post, in order; empty for a video. Derived from `photoVariants`, never stored beside it.
@property (nonatomic, readonly) NSArray<NSURL *> *photoURLs;

/// Every link each picture is offered under, in preference order, one inner array per picture: a variant can be unreadable on this phone (a VVC still.
@property (nonatomic, copy) NSArray<NSArray<NSURL *> *> *photoVariants;

/// Which of `photoURLs` the album was showing, or `NSNotFound`.
@property (nonatomic, assign) NSUInteger photoIndex;

/// TikTok's id for this post, or nil. Identifies the item for its model (`+itemForModel:`) and keys the optional external-HD switch.
@property (nonatomic, copy) NSString *itemID;

/// The post's own sound, when it has one and it could be resolved (set for photo posts only).
@property (nonatomic, copy, nullable) NSURL *audioURL;

@property (nonatomic, copy) NSDate *seen;

/// When the video was published (`AWEAwemeModel.createTime`), or nil.
@property (nonatomic, copy, nullable) NSDate *posted;

/// The video's region as a flag ("🇸🇦"), drawn over the rail. Nil when the model carries none.
@property (nonatomic, copy, nullable) NSString *stats;
@end


@interface SCITTMedia : NSObject

/// The item for the video a view is showing, resolved when that video is shown and not before: one walk straight away.
+ (nullable SCITTMediaItem *)settledItemForModel:(id)model;

/// The item resolved for this model, found by its own id, or nil.
+ (nullable SCITTMediaItem *)itemForModel:(id)model;

/// Resolves a model now, for a tap. Only for a model the app has finished building and is showing (never from its `-init`).
+ (void)captureSettledModel:(AWEAwemeModel *)model;

/// The post's own sound (`AWEAwemeModel.music.playURL`), or nil.
+ (nullable NSURL *)soundURLForModel:(id)model;

@end


@interface SCITTMedia (Links)
/// Resolves a model through the model's own chains, without touching the recent list.
+ (nullable NSURL *)resolveURLForModel:(AWEAwemeModel *)model;
/// Every gear the last settled video offered, with the chosen one marked.
+ (NSString *)gearLadder;
@end


@interface SCITTMedia (Photos)
/// Re-reads the picture the album is showing now from the paging controller; the album model's own index is set once and does not follow a swipe.
+ (void)refreshPhotoIndexFromController:(id)controller item:(nullable SCITTMediaItem *)item;
/// Which accessor a picture link came from ("originPhotoURL", "template rewrite"...).
+ (nullable NSString *)photoOriginFor:(NSURL *)url;
/// The last photo post walked, step by step.
+ (NSString *)photoReport;
@end


@interface SCITTMedia (Probe)
/// Resolutions tried and succeeded, the chain that won, and what the last failed attempt said.
+ (NSString *)lastAttemptState;
/// Live-runtime dumps of the accessors a class answers, filtered by keyword.
+ (NSString *)candidateAccessorsOnAwemeModel;
+ (NSString *)accessorsOnClassNamed:(NSString *)className matching:(NSArray<NSString *> *)keywords;
@end

NS_ASSUME_NONNULL_END
