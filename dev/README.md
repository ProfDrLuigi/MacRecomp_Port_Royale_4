# Wrapper development

This project adapts the PCNative Port Royale 4 launcher and language picker. It keeps the original game data and generated native game binary outside Git. The game host and mapped runtime modules come from a verified PCNative installation.

## Local installer

Build a local installer with Xcode's command-line tools and a supplied app icon.

```sh
python3 -B dev/package.py --installer-only \
  --icon "/path/to/PortRoyale4.icns" \
  --output "/path/to/build/Port Royale 4.app"
```

This variant imports the full PCNative Mac app, including the native host and framework dependencies. It requires the signed 1.0.1 app for game version 1.6.0.21040.

## Standalone package

```sh
python3 -B dev/package.py \
  --local-app "/path/to/full/Port Royale 4.app" \
  --icon "/path/to/PortRoyale4.icns" \
  --output "/path/to/build/Port Royale 4.app"
```

The packaging script checks the original signature, the ARM64 binary hash, the renderer and all 13 image identifiers. It includes the native host, frameworks, five dependencies, runtime manifest, icon and notices. The player supplies the Windows installation or a matching full Mac app. The importer stages the game privately and verifies the data catalog before replacing an earlier import. For a Windows installation, it derives the local HUD overlay from the pinned original patch archive.

The standalone launcher supports `--prepare --home=<data> --game=<source>`, `--verify-assets --home=<data>` and `--play --home=<data>`. For diagnostics only, set `PCNATIVE_PR4_TEST_MODE=1` and supply a separate data directory on Swap. Diagnostic mode mutes audio and uses the Metal HUD.

## Validation status

The local installer compiled as ARM64 with a macOS 26.6 deployment target and passed the strict code-signature check. The German UI was checked on macOS 27.3. An invalid app and a direct launch without imported data were rejected. A pre-existing unrelated directory survived the failed import. The native HUD archive transformation matched the PCNative reference on a synthetic fixture. The full import, game launch, and standalone ZIP remain pending until the original runtime is available.
