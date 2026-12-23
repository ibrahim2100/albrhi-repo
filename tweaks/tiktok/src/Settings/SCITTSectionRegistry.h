//
//  SCITTSectionRegistry.h
//  Albrhi for TikTok
//
//
//  Copyright (C) Ibrahim Ismail AL-Rahn. GPLv3.
//

#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN


extern NSString *const kSCIKindSwitch;
extern NSString *const kSCIKindLink;
/// A row that opens a list of values and keeps the one picked (`kSCIRowPref`, `kSCIRowOptions`).
extern NSString *const kSCIKindChoice;
/// A row that does something when tapped and keeps no value: `kSCIRowAction` is a block called on the main thread.
extern NSString *const kSCIKindAction;
extern NSString *const kSCIRowAction;
extern NSString *const kSCIRowOptions;
extern NSString *const kSCIRowChoiceFooter;
extern NSString *const kSCIRowKind;
extern NSString *const kSCIRowTitle;
extern NSString *const kSCIRowNote;
extern NSString *const kSCIRowIcon;
extern NSString *const kSCIRowColor;
extern NSString *const kSCIRowPref;
extern NSString *const kSCIRowWarns;
extern NSString *const kSCIRowDestination;
extern NSString *const kSCIDestinationReport;
extern NSString *const kSCIDestinationWelcome;

extern NSString *const kSCISectionTitle;
/// Optional.
extern NSString *const kSCISectionIcon;
extern NSString *const kSCISectionColor;
/// One line saying what is inside.
extern NSString *const kSCISectionNote;
extern NSString *const kSCISectionRows;

/// One row by the key of its title (`row_…`), built fresh (its note can carry a live number), or nil.
NSDictionary *_Nullable SCITTRowNamed(NSString *name);

/// Registers one section.
void SCITTRegisterSection(NSInteger order, NSDictionary *(^builder)(void));

/// Every registered section, in order.
NSArray<NSDictionary *> *SCITTSections(void);

NS_ASSUME_NONNULL_END
