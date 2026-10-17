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
- (nonnull instancetype)initWithName:(nonnull NSString *)name atUrl:(nonnull NSURL *) url
{
    self = [super init];
    if (self) {
        _name = [name copy];
        _url = url;
    }
    return self;
}
@end

// Private
@interface NotesStore ()

- (fs::path) getFullPath;
- (nullable NSURL *) createMarkdownUrlAtPath:(fs::path)path withFileName:(NSString *)name checksExists:(BOOL)checksExists;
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

- (nullable NSURL *) createMarkdownUrlAtPath:(fs::path)path withFileName:(NSString *)name checksExists:(BOOL)checksExists
{

    if (![self IsSafeNoteName:name])
        return nil;

    NSString* fullPath = [NSString stringWithUTF8String:path.string().c_str()];
    NSString* fileName = [name stringByAppendingString:@".md"];

    if (!fullPath || !fileName)
        return nil;

    NSURL *url = [NSURL fileURLWithPath:fullPath];
    NSURL *finalUrl = [url URLByAppendingPathComponent:fileName];

    if (checksExists) {
        NSString* urlStr = [finalUrl path];
        std::string str([urlStr UTF8String]);

        std::error_code ec;
        if (fs::exists(str, ec))
            return nil;
        if (ec)
            return nil;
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

        UserNote *note = [[UserNote alloc] initWithName: name atUrl:url];
        [notes addObject:note];
    }

    return [notes copy];
}

- (nullable UserNote*) createNewNoteWithName:(nonnull NSString *)name
{
    NSURL * finalUrl = [self createMarkdownUrlAtPath:[self getFullPath] withFileName:name checksExists:true];
    if (finalUrl == nil)
        return nil;

    NSError *error = nil;
    BOOL success = [@"" writeToFile:[finalUrl path]
                         atomically:YES
                            encoding:NSUTF8StringEncoding
                              error:&error
    ];

    if (error != nil)
        return nil;

    if (!success)
        return nil;

    return [[UserNote alloc] initWithName:name atUrl:finalUrl];
}

- (BOOL) updateUserNote:(nonnull UserNote*)note withContent:(nonnull NSString *)content
{
    NSURL* finalUrl = [note url];

    NSError *error = nil;
    BOOL success = [content writeToFile:[finalUrl path]
                         atomically:YES
                           encoding:NSUTF8StringEncoding
                              error:&error
    ];

    if (error != nil)
        return false;

    return success;
}

@end
