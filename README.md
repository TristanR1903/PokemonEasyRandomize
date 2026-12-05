# Pokémon Easy Randomize

Pokémon Easy Randomize is a Windows launcher for Pokémon Emerald randomizer runs. The interface is available in German and English and includes a first-start setup guide, save history, party and badge views, Pokémon details, and an inventory view.

## First start

The setup guide explains the required programs and how to configure their locations. Settings start empty and can be changed later from the settings button.

Required separately:

- 64-bit Java 8 or newer
- UPR-ZX command-line JAR
- mGBA
- Your own Pokémon Emerald ROM and `.sav` template

The app and this repository do not include game ROMs or personal save files.

## Run from source

Install Flutter with Windows desktop support, then run in PowerShell from the project directory:

```powershell
flutter pub get
flutter run -d windows
```

Build the Windows release:

```powershell
flutter build windows --release
```

The simple Windows installer source is in `installer/InstallerProgram.cs` and `installer/InstallerForm.cs`. Build outputs and installer payloads are generated locally and are not tracked in Git.

## Release on GitHub

Releases are built and published by GitHub Actions when a version tag is pushed. Update the `version` in `pubspec.yaml` (without the build number) and push a matching tag, for example:

```powershell
git tag v1.0.1
git push origin v1.0.1
```

The workflow runs the Flutter tests, builds the Windows release, creates the setup executable and a portable ZIP, then publishes both files as assets on a GitHub Release. The tag must match the version in `pubspec.yaml`, such as `v1.0.1` for `version: 1.0.1+2`. The release version is embedded in the app so its update check can compare versions correctly. GitHub Actions uses its repository token; no separate secret is needed.

## Settings and updates

Settings provide native Windows file and folder pickers. The update button checks the latest release of `TristanR1903/PokemonEasyRandomize` and can download and launch its `.exe` or `.msi` installer. The updater passes the current executable's install directory to the installer, which waits for the app to close, replaces the existing files, and restarts the app without showing the installer window. It also detects this update flow from the previously published app, which started the installer without arguments. The update repository is configured by default for debug and release builds. Forks can override it at build time with `--dart-define=UPDATE_REPOSITORY=owner/repository`. Each published release needs to include an installer asset.

```powershell
flutter build windows --release
```

The installer lets users opt in to desktop and Start menu shortcuts; both are off by default.

## Data handling

The launcher reads Emerald save data locally to show trainer information, party details, badges, and bag contents. Configured ROM, save, output, and history folders remain on the user's PC. Add no ROMs, saves, emulator files, or Randomizer JARs to the repository.
