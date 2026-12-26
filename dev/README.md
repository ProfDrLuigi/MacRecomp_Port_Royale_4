# Wrapper development

This project adapts the PCNative Port Royale 4 launcher and language picker. Keep the game files, generated native host and private runtime inputs outside Git. Build with Python 3 and the Xcode command-line tools on Apple silicon.

## Standalone package

Use the PCNative 1.0.1 app for game version 1.6.0.21040. The builder accepts either the matching complete signed app or the matching runtime backup with `Resources/GameData` removed. For a backup, supply the five pinned runtime DLLs in one directory using `--runtime-input`. A full app supplies them from its own GameData folder.

```sh
python3 -B dev/package.py \
  --local-app "/path/to/Port Royale 4.app" \
  --runtime-input "/path/to/runtime-input" \
  --icon "/path/to/Port Royale 4.app/Contents/Resources/PortRoyale4.icns" \
  --output "/path/to/build/Port Royale 4.app"
```

The backup check verifies the pinned build manifest, the retained file hashes and the individual native signatures. The complete app check verifies the original bundle seal. Both paths use the ARM64 host, renderer and image pins in [profile.json](profile.json).

The wrapper contains the native host, frameworks, five dependencies, runtime manifest, icon and notices. The import catalog omits the separate Windows launcher and local configuration. The player supplies the matching game installation. The importer stages the game privately and verifies the catalog before replacing an earlier import. For a Windows installation, it derives the local HUD overlay from the pinned original patch archive.

The standalone launcher supports `--prepare --home=<data> --game=<source>`, `--verify-assets --home=<data>` and `--play --home=<data>`. For diagnostics only, set `PCNATIVE_PR4_TEST_MODE=1` and supply a separate data directory on Swap. Diagnostic mode mutes audio and uses the Metal HUD.

## Optional local installer

The installer-only variant requires the complete signed PCNative app at import time. It copies the native host and framework dependencies from that app.

```sh
python3 -B dev/package.py --installer-only \
  --icon "/path/to/PortRoyale4.icns" \
  --output "/path/to/build/Port Royale 4.app"
```

## Validation status

The 1.0.0 package and the extracted ZIP passed strict code-signature checks. Both executables target ARM64 and macOS 26.6. The English and German launcher windows were checked on macOS 27.3. The Quiver manifest passed schema validation. Direct launch without imported data, missing and invalid game files and an unrelated existing import directory were rejected. The HUD archive transformation matched the PCNative reference on a synthetic fixture.

A complete import and gameplay test remain pending for this wrapper. The runtime backup supplied for packaging contained no Windows game data.
