# Port Royale 4 for macOS

An Apple silicon launcher and game importer for the PCNative port of **Port Royale 4**. The target Windows game build is **1.6.0.21040**. The wrapper version is **1.0.0**.

## Current build

The local installer requires the complete signed **Port Royale 4.app** from PCNative, version **1.0.1**. It imports the native runtime and game data from that app. The standalone distribution that accepts the Windows installation directly requires the same native runtime at packaging time.

The launcher has been built and signed for Apple silicon. The original game and native host are required to test the full import and gameplay.

## Features

- Native macOS launcher with an interface that follows the macOS language.
- Separate game language choice with German, English, French, Spanish, Italian, Portuguese, Russian, Japanese, Korean, Simplified Chinese and Traditional Chinese.
- One-time import with a Finder shortcut to the imported files.
- User profiles and settings under `~/Library/Application Support/PCNative/Port Royale 4`.
- Hold **Option** on launch to reopen the launcher after selecting **Don’t show again**.

## Local setup

Use an Apple silicon Mac with macOS 26.6 or later. Open the installer, choose **Import game…** and select the complete PCNative Mac app. The installer checks the signed app, the native host and the game file catalog before installing a private copy. Allow about 8 GB of free space for the first import. The original installation stays intact.

![Port Royale 4 launcher in German before import](screenshots/launcher.png)

[Developer packaging instructions](dev/README.md) · [Quiver integration](QUIVER.md)

Port Royale 4 belongs to its original developers and publishers. This independent project uses the [PCNative port](https://github.com/ProfDrLuigi/PCNative/tree/main/ports/port-royale-4) and wintomac. A personal copy of the game is required.
