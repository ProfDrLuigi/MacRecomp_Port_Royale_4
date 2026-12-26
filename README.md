# Port Royale 4 for macOS

Play **Port Royale 4** on Apple silicon with a native macOS launcher and a built-in ARM64 game runtime. The wrapper is version **1.0.0** and targets game build **1.6.0.21040**.

[Download the macOS wrapper v1.0.0](https://github.com/ProfDrLuigi/MacRecomp_Port_Royale_4/releases/download/v1.0.0/Port-Royale-4-1.0.0-macos-arm64.zip) · [Release notes and checksum](https://github.com/ProfDrLuigi/MacRecomp_Port_Royale_4/releases/tag/v1.0.0)

## Features

- Metal graphics and an optional performance HUD in the game's display settings.
- A launcher that follows your macOS language and lets you choose the game language separately.
- One-time import and a Finder shortcut to the imported files.
- Local profiles, saves and settings. Hold **Option** while opening the app to show the launcher again after enabling **Don’t show again**.
- [Quiver Launcher integration](QUIVER.md).

The game language menu includes German, English, French, Spanish, Italian, Portuguese, Russian, Japanese, Korean, Simplified Chinese and Traditional Chinese.

## Getting started

You need an Apple silicon Mac with macOS 26.6 or later and Metal 4 support. The ad-hoc signed app includes the native runtime and its dependencies. You supply your own copy of the game. No compiler is required.

1. Extract the ZIP and open **Port Royale 4.app**.
2. Select **Import game…** and choose the installed Steam Windows game folder containing `PortRoyale4.exe`, `data0.fuk`, `data1.fuk`, `patch.fuk` and the `movie` folder.
3. Allow at least 8 GB of free space for the import, plus space for saves and caches.
4. Choose the game language and press **Play**.

The importer checks file hashes for the supported build and copies the required files to `~/Library/Application Support/PCNative/Port Royale 4/Imported/Contents/Resources/GameData`. The original installation stays intact. The game stores profiles, saves and logs in the parent `PCNative/Port Royale 4` support folder.

## Screenshots

<img width="681" height="412" alt="image" src="https://github.com/user-attachments/assets/d2829161-29a2-4ddf-b2ed-cc2a0ad39c3f" />

![Port Royale 4 launcher in English before the first import](screenshots/launcher.png)

![Port Royale 4 launcher in German before the first import](screenshots/launcher-de.png)

## Credits

Port Royale 4 belongs to its original developers and publishers. This independent wrapper uses the [PCNative port](https://github.com/ProfDrLuigi/PCNative/tree/main/ports/port-royale-4), wintomac, DXVK, MoltenVK, SDL and FAudio. See the [development notes](dev/README.md) and the bundled license notices.
