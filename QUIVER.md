# Quiver integration

The [manifest](recomplauncher.json) targets the standalone package built with the verified PCNative runtime. Use the installed Windows folder for Port Royale 4 version 1.6.0.21040. The app and manifest belong at the root of the distribution ZIP.

- Setup uses `--prepare --home={data} --game={input:game}`. The installation is verified before it replaces an earlier import.
- Subsequent preparation can omit the source folder. The launcher checks the retained files.
- Direct launch uses `--play --home={data}`. An optional `--language=<code>` chooses one of the eleven game languages.
- The imported game resides under `{data}/Imported/Contents/Resources/GameData`. The user profile, language settings and Metal HUD preference are in the same data root.

The manifest passed the RecompLauncher JSON schema check. The standalone app includes the ARM64 runtime. Setup and direct launch returned exit code 20 for an invalid installation and missing game data. A successful import and game session still require a matching Windows installation for testing.
