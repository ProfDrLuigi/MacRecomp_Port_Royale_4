#import <Foundation/Foundation.h>
#import <Security/Security.h>
#import <CommonCrypto/CommonDigest.h>
#include <sys/stat.h>
#include <stdio.h>
#include "import.h"

NSData *pr4_overlay(NSURL *archive, NSError **error);

static NSString *const ReadyMarker = @".pr4-ready";
static NSString *const GamePath = @"Contents/Resources/GameData";
static NSString *const HostPath = @"MacOS/PortRoyale4Game";

static NSURL *path(NSURL *parent, NSString *component) {
    return [parent URLByAppendingPathComponent:component];
}

static bool regular(NSURL *file) {
    struct stat s;
    return !lstat(file.fileSystemRepresentation, &s) && S_ISREG(s.st_mode) &&
        [file.path isEqualToString:file.URLByResolvingSymlinksInPath.path];
}

static bool safeRelative(NSString *name) {
    return name.length && ![name hasPrefix:@"/"] && ![name containsString:@"\\"] &&
        ![name.pathComponents containsObject:@".."] && ![name.pathComponents containsObject:@"."];
}

static NSString *digest(NSURL *file) {
    if (!regular(file)) return nil;
    FILE *stream = fopen(file.fileSystemRepresentation, "rb");
    if (!stream) return nil;
    CC_SHA256_CTX hash;
    CC_SHA256_Init(&hash);
    unsigned char buffer[128 * 1024], bytes[CC_SHA256_DIGEST_LENGTH];
    size_t count;
    while ((count = fread(buffer, 1, sizeof buffer, stream))) CC_SHA256_Update(&hash, buffer, (CC_LONG)count);
    bool failed = ferror(stream);
    fclose(stream);
    if (failed) return nil;
    CC_SHA256_Final(bytes, &hash);
    NSMutableString *hex = [NSMutableString stringWithCapacity:64];
    for (size_t i = 0; i < sizeof bytes; i++) [hex appendFormat:@"%02x", bytes[i]];
    return hex;
}

static NSDictionary *profile(void) {
    NSURL *url = [NSBundle.mainBundle URLForResource:@"profile" withExtension:@"json"];
    NSData *data = [NSData dataWithContentsOfURL:url];
    return data ? [NSJSONSerialization JSONObjectWithData:data options:0 error:NULL] : nil;
}

bool pr4_has_runtime(void) {
    return regular(path(NSBundle.mainBundle.bundleURL, @"Contents/MacOS/PortRoyale4Game"));
}

bool pr4_ready(const char *root) {
    @autoreleasepool {
        NSURL *directory = [NSURL fileURLWithFileSystemRepresentation:root isDirectory:YES relativeToURL:nil];
        NSURL *target = path(directory, @"Imported");
        return regular(path(target, ReadyMarker)) && regular(path(path(target, GamePath), @"PortRoyale4.exe")) &&
            (pr4_has_runtime() || regular(path(target, @"Contents/MacOS/PortRoyale4Game")));
    }
}

static bool signedApp(NSURL *url) {
    SecStaticCodeRef code = NULL;
    if (SecStaticCodeCreateWithPath((__bridge CFURLRef)url, kSecCSDefaultFlags, &code) != errSecSuccess)
        return false;
    OSStatus status = SecStaticCodeCheckValidity(code, kSecCSStrictValidate | kSecCSCheckAllArchitectures, NULL);
    CFRelease(code);
    return status == errSecSuccess;
}

static bool copyVerified(NSURL *source, NSURL *target, NSString *expected, NSError **error) {
    NSFileManager *fm = NSFileManager.defaultManager;
    if (!regular(source) || expected.length != 64) return false;
    if (![fm createDirectoryAtURL:target.URLByDeletingLastPathComponent
        withIntermediateDirectories:YES attributes:nil error:error]) return false;
    if (![fm copyItemAtURL:source toURL:target error:error]) return false;
    return [digest(target) isEqualToString:expected];
}

static NSString *copyGame(NSURL *source, NSURL *stage, NSDictionary *pins) {
    NSFileManager *fm = NSFileManager.defaultManager;
    NSError *error = nil;
    bool full = [source.pathExtension.lowercaseString isEqualToString:@"app"];
    bool embedded = pr4_has_runtime();
    NSURL *native = path(NSBundle.mainBundle.bundleURL, @"Contents");
    if (full) {
        NSURL *app = source;
        if (!signedApp(app)) return @"Invalid Port Royale 4 app signature.";
        source = path(app, GamePath);
        if (!embedded) native = path(app, @"Contents");
    } else if (!embedded) {
        return @"Select the complete Port Royale 4.app (1.0.1) to install its native runtime.";
    }
    if (!pins || ![digest(path(native, HostPath)) isEqualToString:pins[@"native_sha256"]])
        return @"The native game host does not match the verified Port Royale 4 build.";
    NSURL *resources = path(native, @"Resources");
    NSDictionary *manifest = [NSDictionary dictionaryWithContentsOfURL:path(resources, @"Runtime.plist")];
    NSDictionary *catalog = manifest[@"Assets"];
    if (![manifest[@"Schema"] isEqual:@1] || ![manifest[@"MSLRobustVector"] isEqual:@YES] ||
        ![manifest[@"RendererSHA256"] isEqual:pins[@"renderer_sha256"]] ||
        ![catalog isKindOfClass:NSDictionary.class] || !catalog.count || catalog.count > 100000)
        return @"Invalid Port Royale 4 runtime manifest.";
    NSMutableDictionary *images = [NSMutableDictionary dictionary];
    NSMutableSet *helpers = [NSMutableSet set];
    for (NSDictionary *image in pins[@"images"]) {
        NSString *name = image[@"name"];
        images[name] = image[@"sha256"];
        if (![image[@"source"] isEqual:@"game"]) [helpers addObject:name];
    }
    if (images.count != 13 || ![images isEqual:manifest[@"Images"]] ||
        ![catalog[@"patch.fuk"] isEqual:pins[@"patch_sha256"]]) return @"Unsupported game build.";
    for (NSString *name in @[@"data0.fuk", @"data1.fuk", @"movie/trailer.bk2", @"patc2.fuk"])
        if (!catalog[name]) return @"Incomplete game manifest.";
    for (NSString *name in images)
        if (![catalog[name] isEqual:images[name]]) return @"Incorrect executable manifest.";
    NSURL *game = path(stage, GamePath);
    if (![fm createDirectoryAtURL:game withIntermediateDirectories:YES attributes:nil error:&error])
        return error.localizedDescription;
    if (!embedded) {
        // A local installer can acquire the runtime from the user's signed app.
        // Distribution packages already carry the native runtime themselves.
        for (NSString *name in @[HostPath, @"Frameworks", @"Resources/Runtime.plist", @"Resources/vulkan"]) {
            NSURL *dest = path(path(stage, @"Contents"), name);
            if (![fm createDirectoryAtURL:dest.URLByDeletingLastPathComponent
                withIntermediateDirectories:YES attributes:nil error:&error] ||
                ![fm copyItemAtURL:path(native, name) toURL:dest error:&error]) return error.localizedDescription;
        }
    }
    NSArray *names = [catalog.allKeys sortedArrayUsingSelector:@selector(compare:)];
    NSUInteger count = 0;
    for (NSString *name in names) {
        if (![name isKindOfClass:NSString.class] || !safeRelative(name) ||
            ![catalog[name] isKindOfClass:NSString.class]) return @"Invalid game data path.";
        if ([name isEqualToString:@"patc2.fuk"] && !full) continue;
        NSURL *file = path(source, name);
        if (!full && [helpers containsObject:name.lastPathComponent]) {
            if (![name isEqual:name.lastPathComponent] &&
                ![name isEqual:[@"windows/system32/" stringByAppendingString:name.lastPathComponent]])
                return @"Invalid runtime file path.";
            file = path(path(resources, @"Runtime"), name.lastPathComponent);
        }
        if (!copyVerified(file, path(game, name), catalog[name], &error))
            return error.localizedDescription ?: [@"Missing or incompatible file: " stringByAppendingString:name];
        if (++count % 8 == 0) {
            printf("progress %.3f %s\n", (double)count / names.count, name.UTF8String);
            fflush(stdout);
        }
    }
    if (!full) {
        NSURL *overlay = path(game, @"patc2.fuk");
        NSData *bytes = pr4_overlay(path(game, @"patch.fuk"), &error);
        if (!bytes || ![bytes writeToURL:overlay options:NSDataWritingAtomic error:&error] ||
            ![digest(overlay) isEqual:catalog[@"patc2.fuk"]]) return error.localizedDescription ?: @"HUD resource validation failed.";
    }
    if (![@"Port Royale 4 1.6.0.21040\n" writeToURL:path(stage, ReadyMarker) atomically:YES
        encoding:NSUTF8StringEncoding error:&error]) return error.localizedDescription;
    return nil;
}

bool pr4_import_game(const char *root, const char *input, char *message, size_t capacity) {
    @autoreleasepool {
        NSFileManager *fm = NSFileManager.defaultManager;
        NSURL *directory = [NSURL fileURLWithFileSystemRepresentation:root isDirectory:YES relativeToURL:nil];
        NSURL *source = [NSURL fileURLWithFileSystemRepresentation:input isDirectory:YES relativeToURL:nil];
        source = source.URLByResolvingSymlinksInPath;
        NSURL *target = path(directory, @"Imported");
        NSURL *stage = path(directory, [@".pr4-import-" stringByAppendingString:NSUUID.UUID.UUIDString]);
        NSString *reason = nil;
        NSError *error = nil;
        if ([target.path isEqual:source.path] || [target.path hasPrefix:[source.path stringByAppendingString:@"/"]] ||
            [source.path hasPrefix:[target.path stringByAppendingString:@"/"]]) {
            reason = @"Choose an installation outside the import folder.";
        } else if ([fm fileExistsAtPath:target.path] && !regular(path(target, ReadyMarker))) {
            reason = @"The existing directory is not a Port Royale 4 import.";
        } else if (![fm createDirectoryAtURL:stage withIntermediateDirectories:NO
              attributes:@{NSFilePosixPermissions: @0700} error:&error]) {
            reason = error.localizedDescription;
        } else {
            reason = copyGame(source, stage, profile());
            if (!reason) {
                if ([fm fileExistsAtPath:target.path]) {
                    if (renamex_np(stage.fileSystemRepresentation, target.fileSystemRepresentation, RENAME_SWAP))
                        reason = [NSString stringWithUTF8String:strerror(errno)];
                } else if (![fm moveItemAtURL:stage toURL:target error:&error]) reason = error.localizedDescription;
            }
            if ([fm fileExistsAtPath:stage.path]) [fm removeItemAtURL:stage error:NULL];
        }
        if (reason) snprintf(message, capacity, "%s", reason.UTF8String);
        return !reason;
    }
}
