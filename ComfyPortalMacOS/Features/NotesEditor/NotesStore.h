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

- (nonnull instancetype)initWithName:(nonnull NSString *)name atUrl:(nonnull NSURL *) url;

@end


@interface NotesStore: NSObject

- (nonnull instancetype)initWithFolderName:(nonnull NSString *)name inUrl:(nonnull NSURL *)url;
- (void)ensureFolderExists;
- (nonnull NSArray<UserNote *>*) getNotes;
- (nullable UserNote*) createNewNoteWithName:(nonnull NSString *)name;
- (BOOL) updateUserNote:(nonnull UserNote*)note withContent:(nonnull NSString *)content;

@end

#endif // NOTES_STORE_H
