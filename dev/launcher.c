// Standalone Port Royale 4 entry point. No game code is executed by --check-layout,
// --verify-assets or --prepare-only. All writable state is outside the signed app.
#include <CoreFoundation/CoreFoundation.h>
#include <CommonCrypto/CommonDigest.h>
#include <mach-o/dyld.h>
#include <sys/file.h>
#include <sys/stat.h>
#include <fcntl.h>
#include <unistd.h>
#include <pwd.h>
#include <limits.h>
#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

extern char **environ;
#include "import.h"
static char data_root[PATH_MAX], resources[PATH_MAX], game[PATH_MAX];
static char executable[PATH_MAX], image[PATH_MAX], icd[PATH_MAX];
static char logs[PATH_MAX], temporary[PATH_MAX], shader[PATH_MAX];
static char molten[PATH_MAX], caches[PATH_MAX], miss_file[PATH_MAX];
static int override_used, test_mode, msl_robust_vector;
static char diagnostics[PATH_MAX], frame_log[PATH_MAX], renderer_hash[65];

static void fail(const char *message) {
    fprintf(stderr, "Port Royale 4: %s%s%s\n", message,
            errno ? ": " : "", errno ? strerror(errno) : "");
    exit(2);
}
static void join(char *out, size_t capacity, const char *a, const char *b) {
    if (snprintf(out, capacity, "%s/%s", a, b) >= (int)capacity) {
        errno = ENAMETOOLONG; fail("path is too long");
    }
}
static void setting(const char *name, const char *value) {
    if (setenv(name, value, 1)) fail("cannot configure process environment");
}
static int relative_name(const char *name) {
    if (!name || !*name || *name == '/' || strchr(name, '\\')) return 0;
    const char *p = name;
    while (*p) {
        const char *end = strchr(p, '/');
        size_t n = end ? (size_t)(end - p) : strlen(p);
        if (!n || (n == 1 && p[0] == '.') || (n == 2 && !strncmp(p, "..", 2))) return 0;
        if (!end) return 1;
        p = end + 1;
        if (!*p) return 0;
    }
    return 0;
}
static int open_beneath(int directory, const char *relative) {
    if (!relative_name(relative)) { errno = EINVAL; return -1; }
    char copy[PATH_MAX];
    if (snprintf(copy, sizeof copy, "%s", relative) >= (int)sizeof copy) {
        errno = ENAMETOOLONG; return -1;
    }
    int current = dup(directory);
    if (current < 0) return -1;
    char *save = NULL, *part = strtok_r(copy, "/", &save);
    while (part) {
        char *next = strtok_r(NULL, "/", &save);
        int fd = openat(current, part, O_RDONLY | O_NOFOLLOW | O_CLOEXEC |
                        (next ? O_DIRECTORY : 0));
        int error = errno; close(current); errno = error;
        if (fd < 0) return -1;
        current = fd;
        part = next;
    }
    struct stat st;
    if (fstat(current, &st) || !S_ISREG(st.st_mode)) {
        close(current); errno = EINVAL; return -1;
    }
    return current;
}
static void text_value(CFTypeRef value, char *out, size_t capacity) {
    if (!value || CFGetTypeID(value) != CFStringGetTypeID() ||
        !CFStringGetCString(value, out, (CFIndex)capacity, kCFStringEncodingUTF8)) {
        errno = 0; fail("invalid bundle manifest string");
    }
}
static CFDictionaryRef read_manifest(int resource_fd) {
    int fd = open_beneath(resource_fd, "Runtime.plist");
    if (fd < 0) fail("bundle runtime manifest is missing");
    struct stat st;
    if (fstat(fd, &st) || st.st_size <= 0 || st.st_size > 1024 * 1024) {
        close(fd); errno = 0; fail("invalid runtime manifest size");
    }
    UInt8 *bytes = malloc((size_t)st.st_size);
    if (!bytes) fail("out of memory");
    size_t used = 0;
    while (used < (size_t)st.st_size) {
        ssize_t n = read(fd, bytes + used, (size_t)st.st_size - used);
        if (n < 0 && errno == EINTR) continue;
        if (n <= 0) { close(fd); free(bytes); fail("cannot read runtime manifest"); }
        used += (size_t)n;
    }
    close(fd);
    CFDataRef data = CFDataCreate(kCFAllocatorDefault, bytes, (CFIndex)used);
    free(bytes);
    if (!data) fail("cannot allocate runtime manifest");
    CFPropertyListRef plist = CFPropertyListCreateWithData(kCFAllocatorDefault, data,
                                 kCFPropertyListImmutable, NULL, NULL);
    CFRelease(data);
    if (!plist || CFGetTypeID(plist) != CFDictionaryGetTypeID()) {
        errno = 0; fail("invalid runtime manifest");
    }
    CFDictionaryRef manifest = (CFDictionaryRef)plist;
    CFNumberRef schema = CFDictionaryGetValue(manifest, CFSTR("Schema"));
    int version = 0;
    if (!schema || CFGetTypeID(schema) != CFNumberGetTypeID() ||
        !CFNumberGetValue(schema, kCFNumberIntType, &version) || version != 1) {
        errno = 0; fail("unsupported runtime manifest");
    }
    return manifest;
}
static void check_file(int game_fd, const char *relative, const char *expected, int hash) {
    if (strlen(expected) != 64 || strspn(expected, "0123456789abcdef") != 64) {
        errno = 0; fail("invalid payload hash");
    }
    int fd = open_beneath(game_fd, relative);
    if (fd < 0) {
        fprintf(stderr, "Port Royale 4: missing or linked payload: %s\n", relative);
        fail("bundle payload cannot be opened");
    }
    if (hash) {
        CC_SHA256_CTX ctx; CC_SHA256_Init(&ctx);
        unsigned char buffer[65536], digest[CC_SHA256_DIGEST_LENGTH];
        for (;;) {
            ssize_t n = read(fd, buffer, sizeof buffer);
            if (n < 0 && errno == EINTR) continue;
            if (n < 0) { close(fd); fail("cannot read payload"); }
            if (!n) break;
            CC_SHA256_Update(&ctx, buffer, (CC_LONG)n);
        }
        CC_SHA256_Final(digest, &ctx);
        char actual[65];
        for (unsigned i = 0; i < sizeof digest; ++i) snprintf(actual + i * 2, 3, "%02x", digest[i]);
        if (strcmp(actual, expected)) {
            close(fd); errno = 0;
            fprintf(stderr, "Port Royale 4: changed payload: %s\n", relative);
            fail("bundle image hash does not match");
        }
    }
    close(fd);
}
static void check_catalog(int game_fd, CFDictionaryRef catalog, int image_catalog, int hash) {
    if (!catalog || CFGetTypeID(catalog) != CFDictionaryGetTypeID()) {
        errno = 0; fail("bundle catalog is missing");
    }
    CFIndex count = CFDictionaryGetCount(catalog);
    if (count < 1 || count > 100000 || (image_catalog && count != 13)) {
        errno = 0; fail("unexpected payload catalog size");
    }
    const void **keys = calloc((size_t)count, sizeof *keys);
    const void **values = calloc((size_t)count, sizeof *values);
    if (!keys || !values) fail("out of memory");
    CFDictionaryGetKeysAndValues(catalog, keys, values);
    for (CFIndex i = 0; i < count; ++i) {
        char name[PATH_MAX], expected[65];
        text_value(keys[i], name, sizeof name);
        text_value(values[i], expected, sizeof expected);
        if (!relative_name(name) || (image_catalog && strchr(name, '/'))) {
            errno = 0; fail("unsafe payload path");
        }
        check_file(game_fd, name, expected, hash);
    }
    free(keys); free(values);
}
static void locate(void) {
    char binary[PATH_MAX], resolved[PATH_MAX], contents[PATH_MAX], app_root[PATH_MAX];
    uint32_t length = sizeof binary;
    if (_NSGetExecutablePath(binary, &length) || !realpath(binary, resolved))
        fail("cannot locate the app");
    char *last = strrchr(resolved, '/');
    if (!last) fail("invalid executable location");
    *last = 0;
    join(executable, sizeof executable, resolved, "PortRoyale4Game");
    last = strrchr(resolved, '/');
    if (!last || strcmp(last + 1, "MacOS")) { errno = 0; fail("invalid app layout"); }
    *last = 0;
    if (snprintf(contents, sizeof contents, "%s", resolved) >= (int)sizeof contents)
        fail("app path is too long");
    const char *override = getenv("PCNATIVE_PR4_DATA_DIR");
    override_used = override && *override;
    if (override_used) {
        if (snprintf(data_root, sizeof data_root, "%s", override) >= (int)sizeof data_root)
            fail("data override is too long");
    } else {
        const char *user_home = getenv("HOME");
        if (!user_home || !*user_home) {
            struct passwd *entry = getpwuid(getuid());
            user_home = entry ? entry->pw_dir : NULL;
        }
        if (!user_home || *user_home != '/') { errno = 0; fail("user home is unavailable"); }
        join(data_root, sizeof data_root, user_home, "Library/Application Support/PCNative/Port Royale 4");
    }
    if (data_root[0] != '/' || !relative_name(data_root + 1)) {
        errno = 0; fail("data directory must be an absolute normalized path");
    }
    snprintf(app_root, sizeof app_root, "%s", contents);
    char *app_end = strrchr(app_root, '/');
    if (!app_end) fail("invalid app root");
    *app_end = 0;
    if (!strncmp(data_root, app_root, strlen(app_root)) &&
        (!data_root[strlen(app_root)] || data_root[strlen(app_root)] == '/')) {
        errno = 0; fail("user data must remain outside the app");
    }
    const char *test = getenv("PCNATIVE_PR4_TEST_MODE");
    test_mode = test && !strcmp(test, "1");
    if (test && *test && strcmp(test, "0") && strcmp(test, "1")) {
        errno = 0; fail("PCNATIVE_PR4_TEST_MODE must be 0 or 1");
    }
    if (test_mode && (!override_used || strncmp(data_root, "/Volumes/Swap/", 14))) {
        errno = 0; fail("test mode requires an explicit data directory on Swap");
    }
    char imported[PATH_MAX];
    join(imported, sizeof imported, data_root, "Imported/Contents");
    if (!pr4_has_runtime()) {
        snprintf(contents, sizeof contents, "%s", imported);
        join(executable, sizeof executable, contents, "MacOS/PortRoyale4Game");
    }
    join(game, sizeof game, imported, "Resources/GameData");
    join(image, sizeof image, game, "PortRoyale4.exe");
}

static void verify_runtime(int verify_all) {
    char contents[PATH_MAX];
    char *end = strrchr(executable, '/');
    if (!end || (size_t)(end - executable) >= sizeof contents) fail("invalid executable path");
    memcpy(contents, executable, (size_t)(end - executable));
    contents[end - executable] = 0;
    end = strrchr(contents, '/');
    if (!end) fail("invalid native runtime path");
    *end = 0;
    int contents_fd = open(contents, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (contents_fd < 0) fail("app Contents is missing");
    int resource_fd = openat(contents_fd, "Resources", O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (resource_fd < 0) fail("app Resources is missing");
    int game_fd = open(game, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
    if (game_fd < 0) fail("imported GameData is missing");
    join(resources, sizeof resources, contents, "Resources");
    join(icd, sizeof icd, resources, "vulkan/icd.d/MoltenVK_icd.json");
    check_file(contents_fd, "MacOS/PortRoyale4Game",
               "4e8983513f021ce64d8f52640e582f66af288529c0f47b997347f35c765098db", 1);
    int native_fd = open_beneath(contents_fd, "MacOS/PortRoyale4Game");
    if (native_fd < 0) fail("native game binary is missing");
    struct stat st;
    if (fstat(native_fd, &st) || !(st.st_mode & S_IXUSR)) fail("native game is not executable");
    close(native_fd);
    int driver_fd = open_beneath(resource_fd, "vulkan/icd.d/MoltenVK_icd.json");
    if (driver_fd < 0) fail("Vulkan driver manifest is missing");
    close(driver_fd);
    CFDictionaryRef manifest = read_manifest(resource_fd);
    text_value(CFDictionaryGetValue(manifest, CFSTR("RendererSHA256")), renderer_hash, sizeof renderer_hash);
    if (strlen(renderer_hash) != 64 || strspn(renderer_hash, "0123456789abcdef") != 64) {
        errno = 0; fail("invalid pinned renderer hash");
    }
    CFTypeRef robust = CFDictionaryGetValue(manifest, CFSTR("MSLRobustVector"));
    if (robust && CFGetTypeID(robust) != CFBooleanGetTypeID()) {
        errno = 0; fail("MSLRobustVector must be a manifest boolean");
    }
    msl_robust_vector = robust && CFBooleanGetValue((CFBooleanRef)robust);
    CFDictionaryRef images = CFDictionaryGetValue(manifest, CFSTR("Images"));
    if (!images || CFGetTypeID(images) != CFDictionaryGetTypeID() ||
        !CFDictionaryContainsKey(images, CFSTR("PortRoyale4.exe"))) {
        errno = 0; fail("main game image is not pinned");
    }
    check_catalog(game_fd, images, 1, 1);
    CFDictionaryRef assets = CFDictionaryGetValue(manifest, CFSTR("Assets"));
    check_catalog(game_fd, assets, 0, verify_all);
    CFRelease(manifest);
    close(game_fd); close(resource_fd); close(contents_fd);

    join(logs, sizeof logs, data_root, "Logs");
    join(temporary, sizeof temporary, data_root, "Temp");
    join(shader, sizeof shader, data_root, "ShaderCache");
    char renderer_cache[80];
    // Older MoltenVK caches can load the Bink shader without compiling its text.
    snprintf(renderer_cache, sizeof renderer_cache, "MoltenVKCache/%.16s%s", renderer_hash,
             msl_robust_vector ? "-bink-sampler-1" : "");
    join(molten, sizeof molten, data_root, renderer_cache);
    join(caches, sizeof caches, data_root, "Caches");
    join(miss_file, sizeof miss_file, logs, "wintomac_misses.txt");
    join(diagnostics, sizeof diagnostics, data_root, "Diagnostics");
    join(frame_log, sizeof frame_log, logs, "frames.tsv");
}
// Walk each directory component with O_NOFOLLOW. Existing user data is retained.
static int data_directory(const char *absolute, int create) {
    int current = open("/", O_RDONLY | O_DIRECTORY | O_CLOEXEC);
    if (current < 0) fail("cannot open filesystem root");
    char copy[PATH_MAX]; snprintf(copy, sizeof copy, "%s", absolute + 1);
    char *save = NULL, *part = strtok_r(copy, "/", &save);
    while (part) {
        int next = openat(current, part, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        if (next < 0 && errno == ENOENT && create) {
            if (mkdirat(current, part, 0700) && errno != EEXIST) fail("cannot create user directory");
            next = openat(current, part, O_RDONLY | O_DIRECTORY | O_NOFOLLOW | O_CLOEXEC);
        }
        int error = errno; close(current); errno = error;
        if (next < 0) {
            if (!create && errno == ENOENT) return -1;
            fail("user directory contains a link or is inaccessible");
        }
        current = next; part = strtok_r(NULL, "/", &save);
    }
    struct stat st;
    if (fstat(current, &st) || st.st_uid != getuid()) fail("user directory is not owned by this user");
    if (create && fchmod(current, 0700)) fail("cannot protect user directory");
    return current;
}
static void clean_environment(void) {
    const char *prefixes[] = {"WINTOMAC_", "VK_", "DXVK_", "MVK_", "MTL_", "SDL_", "DYLD_"};
    for (size_t i = 0; environ && environ[i]; ) {
        const char *entry = environ[i]; const char *equal = strchr(entry, '=');
        int remove = 0;
        for (size_t j = 0; j < sizeof prefixes / sizeof *prefixes; ++j)
            if (!strncmp(entry, prefixes[j], strlen(prefixes[j]))) remove = 1;
        if (!remove || !equal) { ++i; continue; }
        char *key = strndup(entry, (size_t)(equal - entry));
        if (!key || unsetenv(key)) fail("cannot clear inherited game settings");
        free(key);
    }
    setting("WINTOMAC_ROOT", game); setting("WINTOMAC_DLLPATH", game);
    setting("WINTOMAC_DATA_DIR", data_root); setting("WINTOMAC_APPNAME", "Port Royale 4");
    setting("WINTOMAC_BUNDLED_ONLY", "1"); setting("WINTOMAC_NO_INTERP", "1");
    setting("WINTOMAC_JIT", "0"); setting("WINTOMAC_MISS_FILE", miss_file);
    setting("VK_DRIVER_FILES", icd); setting("DXVK_LOG_PATH", logs);
    setting("DXVK_SHADER_CACHE_PATH", shader); setting("DXVK_STATE_CACHE_PATH", shader);
    setting("MVK_CONFIG_PIPELINE_CACHE_PATH", molten); setting("XDG_CACHE_HOME", caches);
    setting("TMPDIR", temporary);
    // Load Metal's per-process HUD support before creating the first layer.
    // The port's saved display option controls visibility on that layer.
    setting("MTL_HUD_ENABLED", "1");
    if (msl_robust_vector) setting("WINTOMAC_MSL_ROBUST_VECTOR", "1");
    if (test_mode) {
        setting("WINTOMAC_AUDIO_NULL", "1"); setting("SDL_AUDIO_DRIVER", "dummy");
        setting("WINTOMAC_FORCE_WINDOWED", "1");
        setting("WINTOMAC_DIAGNOSTIC_DIR", diagnostics); setting("WINTOMAC_FRAME_LOG", frame_log);
    }
}
static void json_string(const char *value) {
    putchar('"');
    for (const unsigned char *p = (const unsigned char *)value; *p; ++p) {
        if (*p == '"' || *p == '\\') { putchar('\\'); putchar(*p); }
        else if (*p < 32) printf("\\u%04x", *p);
        else putchar(*p);
    }
    putchar('"');
}
static void report(int prepared, int full) {
    printf("{\"schema\":1,\"native_only\":true,\"game_executed\":false,\"prepared\":%s,\"all_assets_hashed\":%s,\"data_override\":%s",
           prepared ? "true" : "false", full ? "true" : "false", override_used ? "true" : "false");
    const char *keys[] = {"binary", "game", "image", "data", "icd"};
    const char *values[] = {executable, game, image, data_root, icd};
    for (unsigned i = 0; i < 5; ++i) { putchar(','); json_string(keys[i]); putchar(':'); json_string(values[i]); }
    printf(",\"environment\":{");
    const char *names[] = {"WINTOMAC_ROOT", "WINTOMAC_DLLPATH", "WINTOMAC_DATA_DIR",
        "WINTOMAC_BUNDLED_ONLY", "WINTOMAC_NO_INTERP", "WINTOMAC_JIT", "WINTOMAC_MISS_FILE",
        "VK_DRIVER_FILES", "DXVK_LOG_PATH", "DXVK_SHADER_CACHE_PATH", "MVK_CONFIG_PIPELINE_CACHE_PATH",
        "XDG_CACHE_HOME", "TMPDIR", "WINTOMAC_AUDIO_NULL", "SDL_AUDIO_DRIVER",
        "MTL_HUD_ENABLED", "WINTOMAC_DIAGNOSTIC_DIR", "WINTOMAC_FRAME_LOG",
        "WINTOMAC_MSL_ROBUST_VECTOR"};
    for (unsigned i = 0; i < sizeof names / sizeof *names; ++i) {
        if (i) putchar(','); json_string(names[i]); putchar(':'); json_string(getenv(names[i]) ? getenv(names[i]) : "");
    }
    puts("}}");
}
int main(int argc, char **argv) {
    int check = 0, prepare = 0, full = 0, end_options = 0, force_picker = 0, direct = 0;
    const char *language = NULL, *input = NULL;
    char **arguments = calloc((size_t)argc + 3, sizeof *arguments);
    if (!arguments) fail("out of memory");
    size_t count = 2;
    for (int i = 1; i < argc; ++i) {
        if (!end_options && !strcmp(argv[i], "--")) { end_options = 1; continue; }
        if (!end_options && !strcmp(argv[i], "--check-layout")) check = 1;
        else if (!end_options && !strcmp(argv[i], "--verify-assets")) { check = 1; full = 1; }
        else if (!end_options && (!strcmp(argv[i], "--prepare") || !strcmp(argv[i], "--prepare-only"))) prepare = 1;
        else if (!end_options && !strcmp(argv[i], "--play")) direct = 1;
        else if (!end_options && !strncmp(argv[i], "--game=", 7)) input = argv[i] + 7;
        else if (!end_options && !strncmp(argv[i], "--language=", 11)) language = argv[i] + 11;
        else if (!end_options && !strncmp(argv[i], "--home=", 7)) setting("PCNATIVE_PR4_DATA_DIR", argv[i] + 7);
        else if (!end_options && !strcmp(argv[i], "-AppleLanguages") && i + 1 < argc) i++;
        else if (!end_options && !strcmp(argv[i], "--language-picker")) force_picker = 1;
        else if (strncmp(argv[i], "-psn_", 5)) arguments[count++] = argv[i];
    }
    if ((prepare && (check || direct)) || (input && !prepare) || (language && !direct)) {
        errno = 0; fail("invalid launch options");
    }
    locate();
    int data_fd = data_directory(data_root, !check);
    if (data_fd < 0) fail("data directory is missing");
    int lock = openat(data_fd, ".session.lock", O_CREAT | O_RDWR | O_NOFOLLOW, 0600);
    struct stat st;
    if (lock < 0 || fstat(lock, &st) || !S_ISREG(st.st_mode) || st.st_uid != getuid() ||
        flock(lock, LOCK_EX | LOCK_NB)) fail("the game is already running or its session is unavailable");
    close(data_fd);
    if (input) {
        char reason[1024] = {0};
        if (!pr4_import_game(data_root, input, reason, sizeof reason)) {
            fprintf(stderr, "wrong-input game %s\n", reason);
            return 20;
        }
    }
    const char *choice = NULL;
    if (!check && !prepare) {
        if (direct && !pr4_ready(data_root)) {
            fprintf(stderr, "Port Royale 4: import the game before launching.\n");
            return 20;
        }
        choice = pr4_choose_language(data_root, force_picker, test_mode || direct, language);
        if (choice && !*choice) return 0;
    }
    if (!pr4_ready(data_root)) { errno = 0; fail("no verified game import is available"); }
    // A first interactive import may have just installed a local native host.
    locate();
    verify_runtime(full || (prepare && !input));
    clean_environment();
    const char *paths[] = {data_root, logs, temporary, shader, molten, caches};
    for (unsigned i = 0; i < sizeof paths / sizeof *paths; ++i) {
        int fd = data_directory(paths[i], !check);
        if (fd >= 0) close(fd);
    }
    if (test_mode) {
        int fd = data_directory(diagnostics, !check);
        if (fd >= 0) close(fd);
    }
    if (check || prepare) { report(prepare, full || prepare); free(arguments); return 0; }
    if (choice) setting("WINTOMAC_PR4_LANGUAGE", choice);
    int log_dir = data_directory(logs, 1);
    int output = openat(log_dir, "PortRoyale4.log", O_CREAT | O_WRONLY | O_APPEND | O_NOFOLLOW, 0600);
    if (output < 0 || fstat(output, &st) || !S_ISREG(st.st_mode) || st.st_uid != getuid())
        fail("cannot open the private game log");
    close(log_dir);
    if (dup2(output, STDOUT_FILENO) < 0 || dup2(output, STDERR_FILENO) < 0)
        fail("cannot route the private game log");
    if (output > STDERR_FILENO) close(output);
    arguments[0] = executable; arguments[1] = image;
    if (chdir(game)) fail("cannot select the imported game directory");
    execv(executable, arguments);
    fail("cannot start the native game");
    return 2;
}
