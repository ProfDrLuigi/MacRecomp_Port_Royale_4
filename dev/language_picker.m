#import <AppKit/AppKit.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>
#include "import.h"

static const struct { const char *code; NSString *title; } languages[] = {
    {"dede", @"Deutsch"}, {"enus", @"English"}, {"frfr", @"Français"},
    {"eses", @"Español"}, {"itit", @"Italiano"}, {"ptpt", @"Português"},
    {"ruru", @"Русский"}, {"jpjp", @"日本語"}, {"kokr", @"한국어"},
    {"zhcn", @"简体中文"}, {"zhtw", @"繁體中文"},
};

typedef struct {
    NSString *languageTag;
    NSString *gameVersion;
    NSString *appVersion;
    NSString *gameLanguage;
    NSString *hide;
    NSString *cancel;
    NSString *play;
} PR4LauncherStrings;

static const PR4LauncherStrings launcherStrings[] = {
    {@"de", @"Spielversion", @"App-Version", @"Spielsprache", @"Nicht nochmal anzeigen", @"Abbrechen", @"Spielen"},
    {@"en", @"Game version", @"App version", @"Game language", @"Don’t show again", @"Cancel", @"Play"},
    {@"fr", @"Version du jeu", @"Version de l’app", @"Langue du jeu", @"Ne plus afficher", @"Annuler", @"Jouer"},
    {@"es", @"Versión del juego", @"Versión de la app", @"Idioma del juego", @"No volver a mostrar", @"Cancelar", @"Jugar"},
    {@"it", @"Versione del gioco", @"Versione dell’app", @"Lingua del gioco", @"Non mostrare più", @"Annulla", @"Gioca"},
    {@"pt", @"Versão do jogo", @"Versão da aplicação", @"Idioma do jogo", @"Não voltar a mostrar", @"Cancelar", @"Jogar"},
    {@"ru", @"Версия игры", @"Версия приложения", @"Язык игры", @"Больше не показывать", @"Отмена", @"Играть"},
    {@"ja", @"ゲームのバージョン", @"アプリのバージョン", @"ゲームの言語", @"次回から表示しない", @"キャンセル", @"プレイ"},
    {@"ko", @"게임 버전", @"앱 버전", @"게임 언어", @"다시 표시하지 않기", @"취소", @"플레이"},
    {@"zh-Hans", @"游戏版本", @"应用版本", @"游戏语言", @"不再显示", @"取消", @"开始游戏"},
    {@"zh-Hant", @"遊戲版本", @"應用程式版本", @"遊戲語言", @"不再顯示", @"取消", @"開始遊戲"},
};
_Static_assert(sizeof launcherStrings / sizeof *launcherStrings == sizeof languages / sizeof *languages,
               "One launcher translation per game language");

static NSUInteger hostLanguageIndex(void) {
    for (NSString *identifier in NSLocale.preferredLanguages) {
        NSLocale *locale = [[NSLocale alloc] initWithLocaleIdentifier:identifier];
        NSString *tag = locale.languageCode;
        if ([tag isEqualToString:@"zh"]) {
            NSString *script = locale.scriptCode;
            NSString *region = locale.countryCode;
            BOOL traditional = [script isEqualToString:@"Hant"] ||
                (!script.length && [@[@"TW", @"HK", @"MO"] containsObject:region ?: @""]);
            tag = traditional ? @"zh-Hant" : @"zh-Hans";
        }
        for (NSUInteger i = 0; i < sizeof launcherStrings / sizeof *launcherStrings; ++i)
            if ([tag isEqualToString:launcherStrings[i].languageTag])
                return i;
    }
    return 1; // English when macOS has no supported preferred language.
}

typedef struct {
    NSString *importTitle;
    NSString *openFiles;
    NSString *ready;
    NSString *missing;
    NSString *fullApp;
    NSString *copying;
} ImportStrings;

static const ImportStrings imports[] = {
    {@"Spiel importieren…", @"Spieldateien öffnen", @"Spieldateien bereit", @"Wähle den installierten Spielordner oder die vollständige Mac-App.", @"Wähle die vollständige Port Royale 4.app (1.0.1).", @"Spieldateien werden geprüft und kopiert…"},
    {@"Import game…", @"Open game files", @"Game files ready", @"Choose the installed game folder or the full Mac app.", @"Choose the complete Port Royale 4.app (1.0.1).", @"Checking and copying game files…"},
    {@"Importer le jeu…", @"Ouvrir les fichiers", @"Fichiers du jeu prêts", @"Choisissez le dossier du jeu ou l’app Mac complète.", @"Choisissez l’app complète Port Royale 4 (1.0.1).", @"Vérification et copie des fichiers…"},
    {@"Importar juego…", @"Abrir archivos", @"Archivos del juego listos", @"Elige la carpeta del juego o la app completa para Mac.", @"Elige la app completa Port Royale 4 (1.0.1).", @"Comprobando y copiando archivos…"},
    {@"Importa gioco…", @"Apri file di gioco", @"File di gioco pronti", @"Scegli la cartella del gioco o l’app Mac completa.", @"Scegli l’app completa Port Royale 4 (1.0.1).", @"Verifica e copia dei file di gioco…"},
    {@"Importar jogo…", @"Abrir ficheiros", @"Ficheiros do jogo prontos", @"Escolha a pasta do jogo ou a aplicação Mac completa.", @"Escolha a aplicação completa Port Royale 4 (1.0.1).", @"A verificar e copiar ficheiros…"},
    {@"Импорт игры…", @"Открыть файлы", @"Файлы игры готовы", @"Выберите папку с игрой или полное приложение для Mac.", @"Выберите полное приложение Port Royale 4 (1.0.1).", @"Проверка и копирование файлов…"},
    {@"ゲームをインポート…", @"ゲームデータを開く", @"ゲームデータの準備完了", @"ゲームのフォルダまたは完全版 Mac アプリを選択してください。", @"完全版の Port Royale 4.app（1.0.1）を選択してください。", @"ゲームデータの確認とコピーを実行中…"},
    {@"게임 가져오기…", @"게임 파일 열기", @"게임 파일 준비 완료", @"게임 폴더 또는 전체 Mac 앱을 선택하세요.", @"전체 Port Royale 4.app(1.0.1)을 선택하세요.", @"게임 파일 확인 및 복사 중…"},
    {@"导入游戏…", @"打开游戏文件", @"游戏文件已就绪", @"选择已安装的游戏文件夹或完整的 Mac 应用。", @"请选择完整的 Port Royale 4.app（1.0.1）。", @"正在检查并复制游戏文件…"},
    {@"匯入遊戲…", @"開啟遊戲檔案", @"遊戲檔案已就緒", @"選擇已安裝的遊戲資料夾或完整的 Mac 應用程式。", @"請選擇完整的 Port Royale 4.app（1.0.1）。", @"正在檢查及複製遊戲檔案…"},
};
_Static_assert(sizeof imports / sizeof *imports == sizeof languages / sizeof *languages, "Import translations");

@interface PR4LanguageWindow : NSWindowController <NSWindowDelegate>
@property(nonatomic) BOOL accepted;
@property(nonatomic) BOOL importing;
@property(nonatomic, copy) NSString *directory;
@property(nonatomic) NSUInteger locale;
@property(nonatomic, strong) NSTextField *status;
@property(nonatomic, strong) NSButton *start;
@property(nonatomic, strong) NSButton *cancelButton;
@property(nonatomic, strong) NSButton *importButton;
@property(nonatomic, strong) NSButton *fileButton;
- (void)play:(id)sender;
- (void)cancel:(id)sender;
@end

@implementation PR4LanguageWindow
- (void)refresh {
    bool ready = pr4_ready(self.directory.fileSystemRepresentation);
    const ImportStrings *strings = &imports[self.locale];
    self.status.stringValue = self.importing ? strings->copying :
        ready ? strings->ready : pr4_has_runtime() ? strings->missing : strings->fullApp;
    self.status.textColor = ready && !self.importing ? NSColor.systemGreenColor : NSColor.secondaryLabelColor;
    self.start.enabled = self.fileButton.enabled = ready && !self.importing;
    self.cancelButton.enabled = self.importButton.enabled = !self.importing;
}

- (BOOL)windowShouldClose:(NSWindow *)window { return !self.importing; }

- (void)openGameFiles:(id)sender {
    NSString *folder = [self.directory stringByAppendingPathComponent:@"Imported/Contents/Resources/GameData"];
    [NSWorkspace.sharedWorkspace openURL:[NSURL fileURLWithPath:folder isDirectory:YES]];
}

- (void)importGame:(id)sender {
    const ImportStrings *strings = &imports[self.locale];
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.title = strings->importTitle;
    panel.message = pr4_has_runtime() ? strings->missing : strings->fullApp;
    panel.canChooseDirectories = pr4_has_runtime();
    panel.canChooseFiles = YES;
    panel.allowedContentTypes = @[UTTypeApplicationBundle];
    panel.treatsFilePackagesAsDirectories = NO;
    panel.allowsMultipleSelection = NO;
    if ([panel runModal] != NSModalResponseOK || !panel.URL) return;
    NSURL *input = panel.URL;
    NSString *root = self.directory;
    self.importing = YES;
    [self refresh];
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        char reason[1024] = {0};
        bool ok = pr4_import_game(root.fileSystemRepresentation, input.fileSystemRepresentation,
                                  reason, sizeof reason);
        NSString *details = [NSString stringWithUTF8String:reason];
        dispatch_async(dispatch_get_main_queue(), ^{
            self.importing = NO;
            [self refresh];
            if (!ok) {
                NSAlert *alert = [NSAlert new];
                alert.messageText = strings->importTitle;
                alert.informativeText = details ?: strings->missing;
                [alert runModal];
            }
        });
    });
}

- (void)play:(id)sender {
    if (!self.start.enabled) return;
    self.accepted = YES;
    [self.window close];
}

- (void)cancel:(id)sender {
    [self.window close];
}

- (void)windowWillClose:(NSNotification *)notification {
    [NSApp stopModal];
}
@end

static NSTextField *label(NSString *text, NSRect frame, NSFont *font, NSColor *color) {
    NSTextField *field = [NSTextField labelWithString:text];
    field.frame = frame;
    field.font = font;
    field.textColor = color;
    return field;
}

const char *pr4_choose_language(const char *data, int force, int test_mode, const char *language) {
    @autoreleasepool {
        NSString *directory = [[NSFileManager defaultManager] stringWithFileSystemRepresentation:data length:strlen(data)];
        NSURL *url = [[NSURL fileURLWithPath:directory isDirectory:YES]
                     URLByAppendingPathComponent:@"LauncherLanguage.plist"];
        NSDictionary *saved = [NSDictionary dictionaryWithContentsOfURL:url];
        NSUInteger hostLanguage = hostLanguageIndex();
        const PR4LauncherStrings *strings = &launcherStrings[hostLanguage];
        NSUInteger selection = hostLanguage;
        BOOL valid = NO;
        for (NSUInteger i = 0; i < sizeof languages / sizeof *languages; ++i) {
            if ([saved[@"Language"] isEqual:@(languages[i].code)]) {
                selection = i;
                valid = YES;
                break;
            }
        }
        if (language) {
            for (NSUInteger i = 0; i < sizeof languages / sizeof *languages; ++i)
                if (!strcmp(language, languages[i].code)) return languages[i].code;
            fprintf(stderr, "Port Royale 4: unsupported language.\n");
            exit(20);
        }
        if (test_mode) return languages[selection].code;
        if (!force && valid && [saved[@"HidePicker"] isEqual:@YES] && pr4_ready(data) &&
            !(NSEvent.modifierFlags & NSEventModifierFlagOption)) return languages[selection].code;

        NSApplication *app = [NSApplication sharedApplication];
        [app setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 500, 474)
            styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskFullSizeContentView
            backing:NSBackingStoreBuffered defer:NO];
        window.title = @"Port Royale 4";
        window.titleVisibility = NSWindowTitleHidden;
        window.titlebarAppearsTransparent = YES;
        window.releasedWhenClosed = NO;
        window.appearance = [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
        window.backgroundColor = [NSColor colorWithSRGBRed:0.065 green:0.09 blue:0.115 alpha:1];
        PR4LanguageWindow *controller = [[PR4LanguageWindow alloc] initWithWindow:window];
        window.delegate = controller;
        NSView *body = window.contentView;

        NSColor *white = [NSColor colorWithWhite:0.95 alpha:1];
        NSColor *muted = [NSColor colorWithSRGBRed:0.68 green:0.73 blue:0.77 alpha:1];
        NSColor *gold = [NSColor colorWithSRGBRed:0.86 green:0.72 blue:0.46 alpha:1];
        [body addSubview:label(@"Port Royale 4", NSMakeRect(32, 361, 325, 58),
                              [NSFont fontWithName:@"Georgia-Bold" size:40] ?: [NSFont boldSystemFontOfSize:40], gold)];

        NSBundle *bundle = NSBundle.mainBundle;
        NSURL *iconURL = [bundle URLForResource:@"PortRoyale4" withExtension:@"icns"];
        NSImage *icon = iconURL ? [[NSImage alloc] initWithContentsOfURL:iconURL] : nil;
        if (icon) {
            NSImageView *art = [[NSImageView alloc] initWithFrame:NSMakeRect(366, 322, 102, 102)];
            art.image = icon;
            art.imageScaling = NSImageScaleProportionallyUpOrDown;
            [body addSubview:art];
        }

        NSString *gameVersion = [bundle objectForInfoDictionaryKey:@"PCNativeGameVersion"];
        NSString *appVersion = [bundle objectForInfoDictionaryKey:@"CFBundleShortVersionString"];
        if (gameVersion.length)
            [body addSubview:label([NSString stringWithFormat:@"%@ %@", strings->gameVersion, gameVersion],
                                  NSMakeRect(34, 341, 432, 20), [NSFont systemFontOfSize:13], muted)];
        if (appVersion.length)
            [body addSubview:label([NSString stringWithFormat:@"%@ %@", strings->appVersion, appVersion],
                                  NSMakeRect(34, 321, 432, 18), [NSFont systemFontOfSize:12], muted)];

        NSBox *separator = [[NSBox alloc] initWithFrame:NSMakeRect(32, 300, 436, 1)];
        separator.boxType = NSBoxSeparator;
        [body addSubview:separator];
        [body addSubview:label(strings->gameLanguage, NSMakeRect(33, 260, 434, 20),
                              [NSFont systemFontOfSize:14 weight:NSFontWeightSemibold], white)];
        NSPopUpButton *choices = [[NSPopUpButton alloc] initWithFrame:NSMakeRect(32, 218, 436, 34) pullsDown:NO];
        choices.controlSize = NSControlSizeLarge;
        [choices setAccessibilityLabel:strings->gameLanguage];
        for (NSUInteger i = 0; i < sizeof languages / sizeof *languages; ++i)
            [choices addItemWithTitle:languages[i].title];
        [choices selectItemAtIndex:(NSInteger)selection];
        [body addSubview:choices];

        NSButton *hide = [NSButton checkboxWithTitle:strings->hide target:nil action:NULL];
        hide.frame = NSMakeRect(32, 187, 436, 23);
        hide.state = valid && [saved[@"HidePicker"] isEqual:@YES] ? NSControlStateValueOn : NSControlStateValueOff;
        [body addSubview:hide];

        controller.directory = directory;
        controller.locale = hostLanguage;
        const ImportStrings *files = &imports[hostLanguage];
        controller.status = [NSTextField wrappingLabelWithString:@""];
        controller.status.frame = NSMakeRect(34, 121, 434, 38);
        controller.status.font = [NSFont systemFontOfSize:13 weight:NSFontWeightMedium];
        [body addSubview:controller.status];
        controller.importButton = [NSButton buttonWithTitle:files->importTitle target:controller action:@selector(importGame:)];
        controller.importButton.frame = NSMakeRect(32, 78, 212, 36);
        [body addSubview:controller.importButton];
        controller.fileButton = [NSButton buttonWithTitle:files->openFiles target:controller action:@selector(openGameFiles:)];
        controller.fileButton.frame = NSMakeRect(254, 78, 214, 36);
        [body addSubview:controller.fileButton];
        NSButton *cancel = [NSButton buttonWithTitle:strings->cancel target:controller action:@selector(cancel:)];
        cancel.frame = NSMakeRect(228, 24, 108, 36);
        cancel.keyEquivalent = @"\033";
        [body addSubview:cancel];
        NSButton *play = [NSButton buttonWithTitle:strings->play target:controller action:@selector(play:)];
        play.frame = NSMakeRect(346, 24, 122, 36);
        play.keyEquivalent = @"\r";
        [body addSubview:play];
        window.defaultButtonCell = (NSButtonCell *)play.cell;
        window.initialFirstResponder = choices;
        choices.nextKeyView = hide;
        controller.cancelButton = cancel;
        controller.start = play;
        [controller refresh];
        hide.nextKeyView = controller.importButton;
        controller.importButton.nextKeyView = controller.fileButton;
        controller.fileButton.nextKeyView = cancel;
        cancel.nextKeyView = play;
        play.nextKeyView = choices;

        [window center];
        [window makeKeyAndOrderFront:nil];
        [app activate];
        [app runModalForWindow:window];
        if (!controller.accepted || choices.indexOfSelectedItem < 0)
            return "";
        selection = (NSUInteger)choices.indexOfSelectedItem;
        NSDictionary *updated = @{@"Language": @(languages[selection].code),
                                    @"HidePicker": @(hide.state == NSControlStateValueOn)};
        NSError *error = nil;
        if (![updated writeToURL:url error:&error]) {
            NSAlert *failure = [NSAlert alertWithError:error];
            [failure runModal];
            return "";
        }
        return languages[selection].code;
    }
}
