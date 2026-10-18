//
//  NotesStore.m
//  ComfyPortal
//
//  Created by Aryan Rogye on 10/16/26.
//

#import "NotesStore.h"

#import <filesystem>

namespace fs = std::filesystem;

@implementation UserNote
- (nonnull instancetype)initWithName:(nonnull NSString *)name atUrl:(nonnull NSURL *) url withContent:(nonnull NSString *)content
{
    self = [super init];
    if (self) {
        _name = [name copy];
        _url = url;
        _content = [content copy];
    }
    return self;
}
@end

// Private
@interface NotesStore ()

- (fs::path) getFullPath;
- (nullable NSURL *) createMarkdownUrlAtPath:(fs::path)path withFileName:(NSString *)name checksExists:(BOOL)checksExists error:(NSError**)error;
- (BOOL) IsSafeNoteName:(NSString *)name;

@end

@implementation NotesStore {
    NSString* _folderName;
    NSURL* _url;
}

- (instancetype)initWithFolderName:(NSString *)name inUrl:(NSURL *)url
{
    self = [super init];

    if (self) {
        _folderName = [name copy];
        _url = [url copy];
    }
    return self;
}

- (fs::path) getFullPath
{

    const char *folder = [_folderName UTF8String];
    const char *base   = [[_url path] UTF8String];

    std::string str([_folderName UTF8String]);
    std::string urlStr([[_url path] UTF8String]);

    if (!folder || !base) return fs::path();

    return fs::path(base) / folder;
}

- (nullable NSURL *) createMarkdownUrlAtPath:(fs::path)path withFileName:(NSString *)name checksExists:(BOOL)checksExists error:(NSError**)error
{

    if (![self IsSafeNoteName:name])
        return nil;

    NSString* fullPath = [NSString stringWithUTF8String:path.string().c_str()];
    NSString* fileName = [name stringByAppendingString:@".md"];

    if (!fullPath || !fileName) {
        *error = [NSError errorWithDomain:@"com.comfyportal.notes" code:1001 userInfo:@{
            NSLocalizedDescriptionKey: @"Cant Concatanate Path",
            NSLocalizedFailureReasonErrorKey: @"Cant Concatanate Path"
        }];
        return nil;
    }

    NSURL *url = [NSURL fileURLWithPath:fullPath];
    NSURL *finalUrl = [url URLByAppendingPathComponent:fileName];

    if (checksExists) {
        NSString* urlStr = [finalUrl path];
        std::string str([urlStr UTF8String]);

        std::error_code ec;
        if (fs::exists(str, ec)) {
            *error = [NSError errorWithDomain:@"com.comfyportal.notes" code:1001 userInfo:@{
                NSLocalizedDescriptionKey: @"File Exists",
                NSLocalizedFailureReasonErrorKey: @"File Exists"
            }];
            return nil;
        }
        if (ec) {
            std::string errorMessage = ec.message();
            NSString *reason = [NSString stringWithUTF8String:errorMessage.c_str()];

            *error = [NSError errorWithDomain:@"com.comfyportal.notes" code:1001 userInfo:@{
                NSLocalizedDescriptionKey: reason,
                NSLocalizedFailureReasonErrorKey: reason
            }];
            return nil;
        }
    }

    return finalUrl;
}

- (BOOL) IsSafeNoteName:(NSString *)name
{
    if (name.length == 0) return NO;

    NSCharacterSet *bad = [NSCharacterSet characterSetWithCharactersInString:@"/:\0"];
    if ([name rangeOfCharacterFromSet:bad].location != NSNotFound) return NO;

    return YES;
}

- (void)ensureFolderExists
{
    fs::path fullPath = [self getFullPath];

    std::error_code ec;
    if (fs::exists(fullPath, ec))
        return;

    if (ec)
        return;

    /// we create the directory
    fs::create_directories(fullPath, ec);
}

- (nonnull NSArray<UserNote *>*) getNotes
{
    NSMutableArray<UserNote *>* notes = [NSMutableArray array];

    fs::path fullPath = [self getFullPath];

    std::error_code ec;
    for (fs::directory_iterator it(fullPath, ec), end; !ec && it != end; it.increment(ec)) {

        const auto& entry = *it;
        std::error_code fileEc;

        if (!entry.is_regular_file(fileEc) || fileEc)
            continue;

        if (entry.path().extension() != ".md")
            continue;

        NSString *entryPath = [NSString stringWithUTF8String:entry.path().string().c_str()];
        NSString *name = [NSString stringWithUTF8String:entry.path().stem().string().c_str()];

        if (!entryPath || !name)
            continue;

        NSURL *url = [NSURL fileURLWithPath:entryPath];

        NSError *error = nil;
        NSString *fileContent = [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:&error];

        if (error != nil) {
            continue;
        }

        UserNote *note = [[UserNote alloc] initWithName: name atUrl:url withContent:fileContent];
        [notes addObject:note];
    }

    return [notes copy];
}

- (nullable UserNote*) createNewNoteWithName:(nonnull NSString *)name error:(NSError *_Nullable*_Nullable)error
{
    NSLog(@"Called Create New Note With Name");
    NSURL * finalUrl = [self createMarkdownUrlAtPath:[self getFullPath] withFileName:name checksExists:true error: error];
    if (finalUrl == nil) {
        if (error && !*error) {
            *error = [NSError errorWithDomain:@"com.comfyportal.notes" code:1001 userInfo:@{
                NSLocalizedDescriptionKey: @"Could not create a note URL"
            }];
        }
        return nil;
    }

    NSLog(@"Created Final URL");

    BOOL success = [@"" writeToFile:[finalUrl path]
                         atomically:YES
                            encoding:NSUTF8StringEncoding
                              error:error
    ];

    NSLog(@"Attempted To Write");

    if (!success) {
        if (error && !*error) {
            *error = [NSError errorWithDomain:@"com.comfyportal.notes" code:1002 userInfo:@{
                NSLocalizedDescriptionKey: @"Could not write the note"
            }];
        }
        return nil;
    }

    NSLog(@"Returning UserNote");

    return [[UserNote alloc] initWithName:name atUrl:finalUrl withContent:@""];
}

- (BOOL) updateUserNote:(nonnull UserNote*)note
{
    NSURL* finalUrl = [note url];

    NSError *error = nil;
    BOOL success = [[note content] writeToFile:[finalUrl path]
                         atomically:YES
                           encoding:NSUTF8StringEncoding
                              error:&error
    ];

    if (error != nil)
        return false;

    return success;
}

- (BOOL) deleteUserNote:(nonnull UserNote*)note error:(NSError *_Nullable*_Nullable)error
{
    NSURL* url = [note url];
    return [[NSFileManager defaultManager] removeItemAtURL:url error:error];
}

@end
