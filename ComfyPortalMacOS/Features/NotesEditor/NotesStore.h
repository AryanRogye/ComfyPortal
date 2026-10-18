//
//  NotesStore.h
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

#ifndef NOTES_STORE_H
#define NOTES_STORE_H

#import <Foundation/Foundation.h>

@interface UserNote: NSObject

@property (nonatomic, nonnull, copy) NSString* name;
@property (nonatomic, nonnull, strong) NSURL* url;
@property (nonatomic, nonnull, copy) NSString* content;

- (nonnull instancetype)initWithName:(nonnull NSString *)name atUrl:(nonnull NSURL *) url withContent:(nonnull NSString *)content;

@end


@interface NotesStore: NSObject

- (nonnull instancetype)initWithFolderName:(nonnull NSString *)name inUrl:(nonnull NSURL *)url;
- (void)ensureFolderExists;
- (nonnull NSArray<UserNote *>*) getNotes;
- (nullable UserNote*) createNewNoteWithName:(nonnull NSString *)name error:(NSError *_Nullable*_Nullable)error;
- (BOOL) updateUserNote:(nonnull UserNote*)note;
- (BOOL) deleteUserNote:(nonnull UserNote*)note error:(NSError *_Nullable*_Nullable)error;

@end

#endif // NOTES_STORE_H
