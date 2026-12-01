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

The simple Windows installer source is in `installer/PokemonEasyRandomize-Installer.cs`. Build outputs and installer payloads are generated locally and are not tracked in Git.

## Settings and updates

Settings provide native Windows file and folder pickers. The update button checks the latest GitHub Release and can download and launch its `.exe` or `.msi` installer. Release builds must be compiled with `--dart-define=UPDATE_REPOSITORY=owner/repository`, and each published release needs to include an installer asset. For example:

```powershell
flutter build windows --release --dart-define=UPDATE_REPOSITORY=owner/repository
```

The installer lets users opt in to desktop and Start menu shortcuts; both are off by default.

## Data handling

The launcher reads Emerald save data locally to show trainer information, party details, badges, and bag contents. Configured ROM, save, output, and history folders remain on the user's PC. Add no ROMs, saves, emulator files, or Randomizer JARs to the repository.
