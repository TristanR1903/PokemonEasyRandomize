import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'emerald_save_parser.dart';

const settingsString =
    '322GAgEAQL8AP8AAgEEAAIeJAAEFAAAFAABAQABAgAAAAAAAAAAMgEyAQAICTIGBAAyAAEAC0VtZXJhbGQgKEcpg4SMkuPDOIo=';
const romBaseName = 'PokemonEasyRandomize';
const appVersion = '1.0.0';
const updateRepository = String.fromEnvironment('UPDATE_REPOSITORY');

class RunRecord {
  const RunRecord(
      {required this.id,
      required this.romPath,
      required this.savePath,
      this.starters = const [],
      this.team = const [],
      this.badges,
      this.trainerName = '',
      this.isFemale = false,
      this.inventory = const [],
      this.money = 0});

  final String id;
  final String romPath;
  final String savePath;
  final List<String> starters;
  final List<EmeraldPartyMember> team;
  final int? badges;
  final String trainerName;
  final bool isFemale;
  final List<EmeraldBagItem> inventory;
  final int money;

  String? get actualStarter {
    final teamNames = team
        .map((member) => member.nickname)
        .map(_normalizePokemonName)
        .toSet();
    for (final starter in starters) {
      if (teamNames.contains(_normalizePokemonName(starter))) return starter;
    }
    return null;
  }

  String get label {
    if (!RegExp(r'^\d{8}_\d{6}_\d{3}$').hasMatch(id)) return id;
    final parsed = DateTime.tryParse(
      '${id.substring(0, 4)}-${id.substring(4, 6)}-${id.substring(6, 8)} '
      '${id.substring(9, 11)}:${id.substring(11, 13)}:${id.substring(13, 15)}',
    );
    if (parsed == null) return id;
    final local = parsed.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)}.${local.year}  '
        '${two(local.hour)}:${two(local.minute)}:${two(local.second)}';
  }

  static String _normalizePokemonName(String value) => value
      .toLowerCase()
      .replaceAll('ä', 'a')
      .replaceAll('ö', 'o')
      .replaceAll('ü', 'u')
      .replaceAll('ß', 'ss')
      .replaceAll(RegExp(r'[^a-z0-9]'), '');
}

String _localized(String language, String german, String english) =>
    language == 'en' ? english : german;

void main() => runApp(const RandomizerApp());

class RandomizerApp extends StatelessWidget {
  const RandomizerApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Pokémon Randomizer Launcher',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          colorScheme: ColorScheme.fromSeed(
            seedColor: const Color(0xff13845b),
            brightness: Brightness.light,
          ),
          useMaterial3: true,
          scaffoldBackgroundColor: const Color(0xffeaf2e6),
          cardTheme: CardThemeData(
            color: const Color(0xfffbfdf9),
            elevation: 1,
            margin: EdgeInsets.zero,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(22),
              side: const BorderSide(color: Color(0xffdce8d9)),
            ),
          ),
        ),
        home: const HomePage(),
      );
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  static const _windowChannel = MethodChannel('pokemon_easy_randomize/window');
  final _jarPath = TextEditingController();
  final _javaPath = TextEditingController();
  final _emulatorPath = TextEditingController();
  final _sourceRomPath = TextEditingController();
  final _sourceSavePath = TextEditingController();
  final _outputFolderPath = TextEditingController();
  final _currentSaveFolderPath = TextEditingController();
  final _historyPath = TextEditingController();
  bool _busy = false;
  String _status = 'Bereit';
  String _language = 'de';
  bool _setupCompleted = false;
  bool _error = false;
  List<RunRecord> _history = [];
  String? _selectedRunId;
  String? _activeRunId;
  Timer? _saveSyncTimer;
  Future<Map<String, dynamic>>? _pokemonLookupCache;

  @override
  void initState() {
    super.initState();
    _loadSettings();
  }

  String get _jar => _jarPath.text.trim();
  String get _java => _javaPath.text.trim();
  String get _emulator => _emulatorPath.text.trim();
  String get _sourceRom => _sourceRomPath.text.trim();
  String get _sourceSave => _sourceSavePath.text.trim();
  String get _outputFolder => _outputFolderPath.text.trim();
  String get _rom => _join(_outputFolder, '$romBaseName.gba');
  String get _saveFolder => _currentSaveFolderPath.text.trim();
  String get _save => _join(_saveFolder, '$romBaseName.sav');
  String get _historyDir => _historyPath.text.trim();
  String get _settingsFile {
    final appData = Platform.environment['APPDATA'] ??
        Platform.environment['USERPROFILE'] ??
        Directory.current.path;
    return _join(appData, r'PokemonEmeraldRandomizersettings.json');
  }

  Map<String, TextEditingController> get _pathSettings => {
        'randomizerJar': _jarPath,
        'javaExecutable': _javaPath,
        'emulator': _emulatorPath,
        'sourceRom': _sourceRomPath,
        'sourceSave': _sourceSavePath,
        'outputFolder': _outputFolderPath,
        'currentSaveFolder': _currentSaveFolderPath,
        'historyFolder': _historyPath,
      };

  Future<void> _loadSettings() async {
    try {
      final file = File(_settingsFile);
      if (await file.exists()) {
        final saved =
            jsonDecode(await file.readAsString()) as Map<String, dynamic>;
        final language = saved['language'];
        if (language == 'en' || language == 'de') _language = language;
        final currentSettingsVersion = saved['setupVersion'] == 1;
        _setupCompleted =
            currentSettingsVersion && saved['setupCompleted'] == true;
        _status = _localized(_language, 'Bereit', 'Ready');
        final activeRunId = saved['activeRunId'];
        if (currentSettingsVersion &&
            activeRunId is String &&
            activeRunId.isNotEmpty) {
          _activeRunId = activeRunId;
          _selectedRunId = activeRunId;
        }
        if (currentSettingsVersion) {
          for (final entry in _pathSettings.entries) {
            final value = saved[entry.key];
            if (value is String) entry.value.text = value;
          }
        }
      }
    } catch (e) {
      await _setStatus(
          '${_t('Einstellungen konnten nicht geladen werden', 'Could not load settings')}: $e',
          error: true);
    }
    await _refreshHistory();
    await _syncActiveSaveToHistory();
    _startSaveSyncTimer();
    if (mounted) setState(() {});
    if (mounted && !_setupCompleted) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _showSetupWizard(firstLaunch: true);
      });
    }
  }

  Future<void> _saveSettings() async {
    final file = File(_settingsFile);
    await file.parent.create(recursive: true);
    await file.writeAsString(jsonEncode({
      for (final entry in _pathSettings.entries)
        entry.key: entry.value.text.trim(),
      'activeRunId': _activeRunId,
      'language': _language,
      'setupCompleted': _setupCompleted,
      'setupVersion': 1,
    }));
    await _refreshHistory();
    await _setStatus(
        _localized(_language, 'Einstellungen gespeichert.', 'Settings saved.'));
  }

  String _t(String german, String english) =>
      _localized(_language, german, english);

  Future<void> _windowCommand(String command) async {
    try {
      await _windowChannel.invokeMethod<void>(command);
    } on PlatformException catch (error) {
      await _setStatus(
          _t('Fensteraktion fehlgeschlagen: ${error.message}',
              'Window action failed: ${error.message}'),
          error: true);
    }
  }

  Future<String?> _pickPath({required bool folder}) async {
    try {
      return await _windowChannel
          .invokeMethod<String>('pickPath', {'folder': folder});
    } on PlatformException catch (error) {
      await _setStatus(
          _t('Dateiauswahl fehlgeschlagen: ${error.message}',
              'Path selection failed: ${error.message}'),
          error: true);
      return null;
    }
  }

  Future<void> _checkForUpdates() async {
    await _setStatus(_t('Suche nach Updates …', 'Checking for updates …'));
    if (!mounted) return;
    var progressDialogOpen = true;
    unawaited(showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(_t('Suche nach Updates', 'Checking for updates')),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_t('Bitte einen Moment warten …', 'Please wait a moment …')),
            const SizedBox(height: 18),
            const LinearProgressIndicator(),
          ],
        ),
      ),
    ));

    void closeProgressDialog() {
      if (!progressDialogOpen) return;
      progressDialogOpen = false;
      if (mounted) Navigator.of(context, rootNavigator: true).pop();
    }

    try {
      if (!RegExp(r'^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$')
          .hasMatch(updateRepository)) {
        throw StateError(_t(
            'Für diese Programmversion ist kein Update-Repository konfiguriert.',
            'No update repository is configured for this build.'));
      }
      final client = HttpClient()
        ..connectionTimeout = const Duration(seconds: 15);
      try {
        final request = await client.getUrl(Uri.parse(
            'https://api.github.com/repos/$updateRepository/releases/latest'));
        request.headers
            .set(HttpHeaders.userAgentHeader, 'PokemonEasyRandomize');
        final response = await request.close();
        if (response.statusCode == HttpStatus.notFound) {
          closeProgressDialog();
          await _setStatus(_t(
              'Für dieses Projekt wurde noch kein Update veröffentlicht.',
              'No update has been published for this project yet.'));
          await _showUpdateResult(
            _t('Kein Release gefunden', 'No release found'),
            _t(
              'Für dieses Projekt wurde auf GitHub noch kein Release veröffentlicht.',
              'No release has been published for this project on GitHub yet.',
            ),
          );
          return;
        }
        if (response.statusCode != HttpStatus.ok) {
          throw HttpException('GitHub returned ${response.statusCode}');
        }
        final release =
            jsonDecode(await response.transform(utf8.decoder).join())
                as Map<String, dynamic>;
        final tag = (release['tag_name'] as String? ?? '')
            .replaceFirst(RegExp(r'^v'), '');
        final assets = release['assets'] as List<dynamic>? ?? const [];
        final installers =
            assets.whereType<Map<String, dynamic>>().where((asset) {
          final name = (asset['name'] as String? ?? '').toLowerCase();
          return name.endsWith('.exe') || name.endsWith('.msi');
        }).toList();
        if (tag.isEmpty || installers.isEmpty) {
          throw const FormatException(
              'No version tag or installer asset in release.');
        }
        if (!_isVersionNewer(tag, appVersion)) {
          closeProgressDialog();
          await _setStatus(_t(
              'Du verwendest bereits die aktuelle Version ($appVersion).',
              'You already have the latest version ($appVersion).'));
          await _showUpdateResult(
            _t('Alles aktuell', 'You’re up to date'),
            _t(
              'Du verwendest bereits Version $appVersion.',
              'You are already using version $appVersion.',
            ),
          );
          return;
        }
        final asset = installers.first;
        final assetUrl = asset['browser_download_url'] as String;
        final fileName = asset['name'] as String;
        final downloadUri = Uri.tryParse(assetUrl);
        const expectedReleasePath = '/$updateRepository/releases/download/';
        if (downloadUri == null ||
            downloadUri.scheme != 'https' ||
            downloadUri.host != 'github.com' ||
            !downloadUri.path.startsWith(expectedReleasePath) ||
            fileName.isEmpty ||
            fileName == '.' ||
            fileName == '..' ||
            fileName.contains('/') ||
            fileName.contains(r'\') ||
            !(fileName.toLowerCase().endsWith('.exe') ||
                fileName.toLowerCase().endsWith('.msi'))) {
          throw const FormatException('Invalid GitHub installer asset.');
        }
        closeProgressDialog();
        if (!mounted) return;
        final accepted = await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(_t('Update verfügbar', 'Update available')),
            content: Text(_t(
                'Version $tag ist verfügbar. Installer herunterladen und starten?',
                'Version $tag is available. Download and launch the installer?')),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(dialogContext, false),
                  child: Text(_t('Später', 'Later'))),
              FilledButton(
                  onPressed: () => Navigator.pop(dialogContext, true),
                  child: Text(_t('Aktualisieren', 'Update'))),
            ],
          ),
        );
        if (accepted != true) return;
        await _setStatus(_t('Lade Update herunter …', 'Downloading update …'));
        if (!mounted) return;
        progressDialogOpen = true;
        unawaited(showDialog<void>(
          context: context,
          barrierDismissible: false,
          builder: (dialogContext) => AlertDialog(
            title:
                Text(_t('Update wird heruntergeladen', 'Downloading update')),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(fileName),
                const SizedBox(height: 18),
                const LinearProgressIndicator(),
              ],
            ),
          ),
        ));
        final download = await client.getUrl(Uri.parse(assetUrl));
        final downloadResponse = await download.close();
        if (downloadResponse.statusCode != HttpStatus.ok) {
          throw HttpException(
              'Installer download returned ${downloadResponse.statusCode}');
        }
        final installer = File(_join(Directory.systemTemp.path, fileName));
        await downloadResponse.pipe(installer.openWrite());
        closeProgressDialog();
        await _showUpdateResult(
          _t('Download abgeschlossen', 'Download complete'),
          _t(
            'Der Installer wird jetzt gestartet.',
            'The installer will now start.',
          ),
        );
        await Process.start(installer.path, [],
            mode: ProcessStartMode.detached);
        await _windowCommand('close');
      } finally {
        client.close(force: true);
      }
    } catch (e) {
      closeProgressDialog();
      await _setStatus(
          '${_t('Update-Prüfung fehlgeschlagen', 'Update check failed')}: $e',
          error: true);
      await _showUpdateResult(
        _t('Update-Prüfung fehlgeschlagen', 'Update check failed'),
        e.toString(),
        isError: true,
      );
    }
  }

  Future<void> _showUpdateResult(String title, String message,
      {bool isError = false}) async {
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(
          isError ? Icons.error_outline : Icons.info_outline,
          color: isError
              ? Theme.of(dialogContext).colorScheme.error
              : Theme.of(dialogContext).colorScheme.primary,
        ),
        title: Text(title),
        content: Text(message),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: Text(_t('Schließen', 'Close')),
          ),
        ],
      ),
    );
  }

  bool _isVersionNewer(String candidate, String current) {
    List<int> parts(String version) => version
        .split('.')
        .map(
            (part) => int.tryParse(part.replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        .toList();
    final left = parts(candidate), right = parts(current);
    for (var i = 0;
        i < (left.length > right.length ? left.length : right.length);
        i++) {
      final a = i < left.length ? left[i] : 0;
      final b = i < right.length ? right[i] : 0;
      if (a != b) return a > b;
    }
    return false;
  }

  Future<void> _changeLanguage(String language) async {
    if (language != 'de' && language != 'en') return;
    setState(() {
      _language = language;
      _status = _localized(language, 'Sprache geändert.', 'Language changed.');
    });
    await _saveSettings();
  }

  Future<void> _showSetupWizard({bool firstLaunch = false}) async {
    var page = 0;
    var wizardLanguage = _language;
    await showDialog<void>(
      context: context,
      barrierDismissible: !firstLaunch,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final english = wizardLanguage == 'en';
          final pages = english
              ? const [
                  'What you need',
                  'Install and configure',
                  'How this launcher works',
                ]
              : const [
                  'Was du benötigst',
                  'Installieren und einrichten',
                  'So funktioniert der Launcher',
                ];
          final contents = english
              ? const [
                  [
                    'This launcher currently supports Pokémon Emerald.',
                    'You need 64-bit Java 8 or newer, a compatible UPR-ZX command-line JAR, mGBA, your own Emerald ROM, and a .sav template.',
                    'The launcher installer includes the app only. Game ROMs, saves, Java, mGBA and UPR-ZX are downloaded separately.',
                  ],
                  [
                    '1. Install 64-bit Java. Keep “java” in Settings if the installer adds it to PATH.',
                    '2. Download and extract UPR-ZX. In Settings, select the compatible PokeRandoZX.jar file.',
                    '3. Install mGBA and select mGBA.exe in Settings.',
                    '4. Select your Emerald ROM and save template. Set the current-save, output and history folders.',
                  ],
                  [
                    'New Run archives the current ROM and save, creates a randomized ROM with a new seed, copies in the save template, and opens it in mGBA.',
                    'Continue opens the selected archived run. The current save is synchronized back to that run’s history copy.',
                    'The inventory shows the trainer, party and collected badges when they can be read from the save. Change language any time from the top-right menu.',
                  ],
                ]
              : const [
                  [
                    'Dieser Launcher unterstützt derzeit Pokémon Emerald.',
                    'Du benötigst 64-Bit-Java 8 oder neuer, eine kompatible UPR-ZX-Kommandozeilen-JAR, mGBA, deine eigene Emerald-ROM und eine .sav-Vorlage.',
                    'Der Launcher-Installer enthält nur die App. ROMs, Spielstände, Java, mGBA und UPR-ZX werden separat heruntergeladen.',
                  ],
                  [
                    '1. Installiere 64-Bit-Java. Lass „java“ in den Einstellungen stehen, wenn der Installer Java zum PATH hinzufügt.',
                    '2. Lade UPR-ZX herunter und entpacke es. Wähle in den Einstellungen die kompatible PokeRandoZX.jar aus.',
                    '3. Installiere mGBA und wähle in den Einstellungen die mGBA.exe aus.',
                    '4. Wähle deine Emerald-ROM und Save-Vorlage. Lege aktuellen Spielstand-, Ausgabe- und Historienordner fest.',
                  ],
                  [
                    'Neuer Run archiviert die aktuelle ROM samt Spielstand, erstellt mit einem neuen Seed eine randomisierte ROM, kopiert die Save-Vorlage und öffnet sie in mGBA.',
                    'Weiterspielen öffnet den gewählten archivierten Run. Der aktuelle Spielstand wird mit dessen Historienkopie synchronisiert.',
                    'Das Inventar zeigt Trainer, Team und Orden, soweit sie aus dem Spielstand gelesen werden können. Die Sprache kannst du jederzeit oben rechts ändern.',
                  ],
                ];
          return AlertDialog(
            title: Row(
              children: [
                const Icon(Icons.explore_rounded, color: Color(0xff16875c)),
                const SizedBox(width: 10),
                Expanded(
                    child: Text(english
                        ? 'Welcome to Pokémon Easy Randomize'
                        : 'Willkommen bei Pokémon Easy Randomize')),
              ],
            ),
            content: SizedBox(
              width: 650,
              height: 410,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Text(english ? 'Language' : 'Sprache',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(width: 12),
                      DropdownButton<String>(
                        value: wizardLanguage,
                        items: const [
                          DropdownMenuItem(value: 'de', child: Text('Deutsch')),
                          DropdownMenuItem(value: 'en', child: Text('English')),
                        ],
                        onChanged: (value) {
                          if (value == null) return;
                          setState(() => _language = value);
                          setDialogState(() => wizardLanguage = value);
                        },
                      ),
                      const Spacer(),
                      Text('${page + 1} / 3',
                          style: Theme.of(context).textTheme.labelMedium),
                    ],
                  ),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                      value: (page + 1) / 3,
                      color: const Color(0xff16875c),
                      backgroundColor: const Color(0xffdce8d9)),
                  const SizedBox(height: 16),
                  Text(pages[page],
                      style: Theme.of(context)
                          .textTheme
                          .titleMedium
                          ?.copyWith(fontWeight: FontWeight.w900)),
                  const SizedBox(height: 10),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          for (final item in contents[page])
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Icon(Icons.check_circle_outline,
                                      size: 19, color: Color(0xff16875c)),
                                  const SizedBox(width: 9),
                                  Expanded(
                                      child: Text(item,
                                          style:
                                              const TextStyle(height: 1.35))),
                                ],
                              ),
                            ),
                          if (page == 0) ...[
                            const Divider(),
                            SelectableText(
                                'Java: https://adoptium.net/temurin/releases/\nUPR-ZX: https://github.com/Ajarmar/universal-pokemon-randomizer-zx/releases\nmGBA: https://mgba.io/downloads.html',
                                style: Theme.of(context)
                                    .textTheme
                                    .bodySmall
                                    ?.copyWith(
                                        color: const Color(0xff16875c),
                                        height: 1.6)),
                          ],
                          if (page == 1) ...[
                            const Divider(),
                            Text(
                                english
                                    ? 'Then open Settings and check all paths before creating your first run.'
                                    : 'Öffne danach die Einstellungen und prüfe alle Pfade, bevor du den ersten Run erstellst.',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700, height: 1.35)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              if (!firstLaunch)
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext),
                    child: Text(english ? 'Close' : 'Schließen')),
              if (page > 0)
                TextButton(
                    onPressed: () => setDialogState(() => page--),
                    child: Text(english ? 'Back' : 'Zurück')),
              if (page < 2)
                FilledButton(
                    onPressed: () => setDialogState(() => page++),
                    child: Text(english ? 'Next' : 'Weiter'))
              else
                FilledButton.icon(
                  onPressed: () async {
                    _setupCompleted = true;
                    await _saveSettings();
                    if (dialogContext.mounted) Navigator.pop(dialogContext);
                  },
                  icon: const Icon(Icons.check_rounded),
                  label: Text(
                      english ? 'Finish setup' : 'Einrichtung abschließen'),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openSettings() async {
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Row(children: [
          Icon(Icons.tune_rounded, color: Color(0xff16875c)),
          SizedBox(width: 10),
          Text(_t('Abenteuer-Einstellungen', 'Adventure Settings')),
        ]),
        content: SizedBox(
          width: 560,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _SettingPathField(
                    label: _t('Randomizer-JAR', 'Randomizer JAR'),
                    hint: _t(
                        'Pfad zu PokeRandoZX.jar', 'Path to PokeRandoZX.jar'),
                    controller: _jarPath,
                    onPick: () => _pickPath(folder: false)),
                _SettingPathField(
                    label: _t('Java-Programm', 'Java executable'),
                    hint: _t(
                        'java aus PATH oder vollständiger Pfad zu java.exe',
                        'java on PATH or the full path to java.exe'),
                    controller: _javaPath,
                    onPick: () => _pickPath(folder: false)),
                _SettingPathField(
                    label: _t('mGBA-Emulator', 'mGBA emulator'),
                    hint: _t('Pfad zu mGBA.exe', 'Path to mGBA.exe'),
                    controller: _emulatorPath,
                    onPick: () => _pickPath(folder: false)),
                _SettingPathField(
                    label: _t('Original-ROM', 'Source ROM'),
                    hint: _t('GBA-Datei als Randomizer-Eingabe',
                        'GBA file used as the randomizer input'),
                    controller: _sourceRomPath,
                    onPick: () => _pickPath(folder: false)),
                _SettingPathField(
                    label: _t('Save-Vorlage', 'Save template'),
                    hint: _t('Save-Datei für einen frischen Lauf',
                        'Save file used to start a fresh run'),
                    controller: _sourceSavePath,
                    onPick: () => _pickPath(folder: false)),
                _SettingPathField(
                    label: _t('Ausgabe-Ordner', 'Output folder'),
                    hint: _t(
                        'Aktueller Lauf und zeitgestempelte Historienkopien',
                        'Current run and timestamped history copies'),
                    controller: _outputFolderPath,
                    folder: true,
                    onPick: () => _pickPath(folder: true)),
                _SettingPathField(
                    label: _t('Ordner für aktuellen Spielstand',
                        'Current save folder'),
                    hint: _t('mGBA speichert die .sav-Datei in diesem Ordner',
                        'mGBA stores the .sav file in this folder'),
                    controller: _currentSaveFolderPath,
                    folder: true,
                    onPick: () => _pickPath(folder: true)),
                _SettingPathField(
                    label: _t('Historien-Ordner', 'History folder'),
                    hint: _t('Ordner für archivierte ROMs und Saves',
                        'Folder for archived ROMs and saves'),
                    controller: _historyPath,
                    folder: true,
                    onPick: () => _pickPath(folder: true)),
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: OutlinedButton.icon(
                    onPressed: _busy ? null : _checkForUpdates,
                    icon: const Icon(Icons.system_update_alt_rounded),
                    label: Text(_t('Nach Updates suchen', 'Check for updates')),
                  ),
                ),
                Text(
                  _t(
                    'Die Pfade werden auf diesem PC gespeichert. Für Java kannst du „java“ eingetragen lassen, wenn es über PATH verfügbar ist.',
                    'Paths are saved on this PC. Leave Java as “java” if it is available on PATH.',
                  ),
                  style:
                      const TextStyle(color: Color(0xff5f7466), fontSize: 12),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: Text(_t('Abbrechen', 'Cancel')),
          ),
          FilledButton.icon(
            onPressed: () => Navigator.pop(dialogContext, true),
            icon: const Icon(Icons.save_rounded),
            label: Text(_t('Speichern', 'Save')),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await _saveSettings();
      } catch (e) {
        await _setStatus(
            '${_t('Einstellungen konnten nicht gespeichert werden', 'Could not save settings')}: $e',
            error: true);
      }
    }
  }

  Future<void> _refreshHistory() async {
    final dir = Directory(_historyDir);
    final entries = <RunRecord>[];
    if (_historyDir.isNotEmpty && await dir.exists()) {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! Directory) continue;
        final id = entity.path
            .split(Platform.pathSeparator)
            .where((segment) => segment.isNotEmpty)
            .last;
        final romPath = _join(entity.path, '$romBaseName.gba');
        final savePath = _join(entity.path, '$romBaseName.sav');
        if (await File(romPath).exists() && await File(savePath).exists()) {
          var starters = await _readStarters([
            '$romPath.log',
            _join(_join(_outputFolder, id), '$romBaseName.gba.log'),
          ]);
          if (starters.isEmpty && id == _activeRunId) {
            starters = await _readStarters([
              '$_rom.log',
              _join(_outputFolder, '$romBaseName.randomizing.gba.log'),
            ]);
          }
          EmeraldSaveSummary? saveSummary;
          try {
            saveSummary = EmeraldSaveParser.parse(
              await File(savePath).readAsBytes(),
            );
          } catch (_) {
            // A save can be temporarily locked while the emulator is running.
          }
          entries.add(RunRecord(
            id: id,
            romPath: romPath,
            savePath: savePath,
            starters: starters,
            team: saveSummary?.party ?? const [],
            badges: saveSummary?.badges,
            trainerName: saveSummary?.trainerName ?? '',
            isFemale: saveSummary?.isFemale ?? false,
            inventory: saveSummary?.inventory ?? const [],
            money: saveSummary?.money ?? 0,
          ));
        }
      }
    }
    entries.sort((a, b) => b.id.compareTo(a.id));
    if (!mounted) return;
    setState(() {
      _history = entries;
      if (_selectedRunId == null ||
          !entries.any((e) => e.id == _selectedRunId)) {
        _selectedRunId = entries.isEmpty ? null : entries.first.id;
      }
    });
  }

  Future<List<String>> _readStarters(List<String> logPaths) async {
    final pattern = RegExp(
      r'^(?:Set\s+)?starter(?:\s+Pokemon)?\s*#?\s*(\d+)\s*(?:to|[:=-])\s*(.+?)\s*$',
      caseSensitive: false,
    );
    for (final path in logPaths) {
      final log = File(path);
      if (!await log.exists()) continue;
      final startersByIndex = <int, String>{};
      for (final line in await log.readAsLines()) {
        final match = pattern.firstMatch(line.trim());
        if (match != null) {
          final index = int.tryParse(match.group(1)!);
          final name = match.group(2)?.trim();
          if (index != null && name != null && name.isNotEmpty) {
            startersByIndex[index] = name;
          }
        }
      }
      if (startersByIndex.isNotEmpty) {
        final sortedIndices = startersByIndex.keys.toList()..sort();
        return sortedIndices
            .take(3)
            .map((index) => startersByIndex[index]!)
            .toList(growable: false);
      }
    }
    return const [];
  }

  static String _join(String base, String child) =>
      '$base${Platform.pathSeparator}${child.replaceAll(r'\', Platform.pathSeparator)}';

  @override
  void dispose() {
    _saveSyncTimer?.cancel();
    for (final controller in _pathSettings.values) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _setStatus(String value, {bool error = false}) async {
    if (!mounted) return;
    setState(() {
      _status = value;
      _error = error;
    });
  }

  Future<void> _launchCurrent() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _checkFile(_emulator, 'mGBA.exe');
      RunRecord? selected;
      for (final run in _history) {
        if (run.id == _selectedRunId) {
          selected = run;
          break;
        }
      }
      final romPath = selected?.romPath ?? _rom;
      if (selected != null) {
        await _syncActiveSaveToHistory();
        if (_activeRunId != selected.id) {
          await _copyReplacing(selected.savePath, _save);
        }
        _activeRunId = selected.id;
        await _saveSettings();
        _startSaveSyncTimer();
      }
      final savePath = _save;
      await _checkFile(romPath, _t('Die ausgewählte ROM', 'The selected ROM'));
      await _checkFile(
          savePath, _t('Der ausgewählte Spielstand', 'The selected save'));
      await _launchEmulator(romPath, saveDirectory: _saveFolder);
      await _setStatus(selected == null
          ? _t('Aktuelle ROM und Spielstand gestartet.',
              'Current ROM and save started.')
          : _t(
              'Lauf ${selected.label} gestartet. Der Save wird in der Historie gespeichert.',
              'Run ${selected.label} started. The save is being synced to history.'));
    } catch (e) {
      await _setStatus('$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _rerandomize() async {
    if (_busy) return;
    final accepted = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(_t('Neu randomisieren?', 'Randomize again?')),
        content: Text(
          _t(
            'Die aktuelle $romBaseName.gba und der Spielstand $romBaseName.sav werden ersetzt. Der bisherige Lauf wird zuvor in die Historie übernommen, sofern er dort noch nicht liegt.',
            'The current $romBaseName.gba and save $romBaseName.sav will be replaced. The current run will first be added to history if it is not already there.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(_t('Abbrechen', 'Cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(_t('Fortfahren', 'Continue')),
          ),
        ],
      ),
    );
    if (accepted != true || !mounted) return;

    setState(() => _busy = true);
    try {
      await _setStatus(_t('Prüfe Dateien …', 'Checking files …'));
      await _syncActiveSaveToHistory();
      await _archiveExistingCurrentIfNeeded();
      await _checkFile(_jar, 'PokeRandoZX.jar');
      await _checkFile(_sourceRom,
          _t('Die originale Emerald-ROM', 'The original Emerald ROM'));
      await _checkFile(_sourceSave,
          _t('Die Vorlage für den Spielstand', 'The save template'));
      await _checkFile(_emulator, 'mGBA.exe');
      final java = await _findJava();
      final outputDirectory = Directory(_outputFolder);
      await outputDirectory.create(recursive: true);
      if (_historyDir.isEmpty)
        throw Exception(_t(
            'Bitte wähle einen Historien-Ordner in den Einstellungen.',
            'Choose a history folder in Settings.'));
      final runId = _newRunId();
      final outputRunDirectory = Directory(_join(outputDirectory.path, runId));
      await outputRunDirectory.create(recursive: true);
      final tempRom =
          _join(outputRunDirectory.path, '$romBaseName.randomizing.gba');
      final outputRunRom = _join(outputRunDirectory.path, '$romBaseName.gba');
      final outputRunSave = _join(outputRunDirectory.path, '$romBaseName.sav');
      final settings = _join(outputDirectory.path, 'randomizer-settings.rnqs');
      try {
        await File(settings).writeAsBytes(_settingsBytes(), flush: true);
        await _setStatus(_t('ROM wird mit neuem Zufalls-Seed erstellt …',
            'Creating ROM with a new random seed …'));
        final result = await Process.run(
          java,
          [
            '-Xmx4608M',
            '-jar',
            _jar,
            'cli',
            '-i',
            _sourceRom,
            '-o',
            tempRom,
            '-s',
            settings,
            '-l',
          ],
          workingDirectory: File(_jar).parent.path,
          runInShell: false,
        );
        if (result.exitCode != 0 || !await File(tempRom).exists()) {
          final detail = '${result.stdout}\n${result.stderr}'.trim();
          throw Exception(
            'UPR-ZX ist mit Code ${result.exitCode} fehlgeschlagen.'
            '${detail.isEmpty ? '' : '\n$detail'}',
          );
        }

        await _setStatus(_t('ROM erstellt. Archiviere ROM und Spielstand …',
            'ROM created. Archiving ROM and save …'));
        await File(tempRom).copy(outputRunRom);
        final generatedLog = File('$tempRom.log');
        if (await generatedLog.exists()) {
          await generatedLog.copy('$outputRunRom.log');
          await generatedLog.copy('$_rom.log');
        }
        await File(_sourceSave).copy(outputRunSave);
        final runDir = Directory(_join(_historyDir, runId));
        await runDir.create(recursive: true);
        final historicalRom = _join(runDir.path, '$romBaseName.gba');
        final historicalSave = _join(runDir.path, '$romBaseName.sav');
        await File(outputRunRom).copy(historicalRom);
        if (await File('$outputRunRom.log').exists()) {
          await File('$outputRunRom.log').copy('$historicalRom.log');
        }
        await File(_sourceSave).copy(historicalSave);

        // Keep the familiar current files in place for other tools. Gameplay
        // itself opens the archived pair so its save stays with that run.
        await _copyReplacing(historicalRom, _rom);
        await _copyReplacing(historicalSave, _save);
        await _refreshHistory();
        if (mounted) setState(() => _selectedRunId = runId);
        _activeRunId = runId;
        await _saveSettings();
        _startSaveSyncTimer();
        await _launchEmulator(historicalRom, saveDirectory: _saveFolder);
        await _setStatus(_t(
            'Neuer Lauf ${RunRecord(id: runId, romPath: historicalRom, savePath: historicalSave).label} erstellt und gestartet. ROM und Save liegen in der Historie.',
            'New run ${RunRecord(id: runId, romPath: historicalRom, savePath: historicalSave).label} created and started. ROM and save are in history.'));
      } finally {
        final settingsFile = File(settings);
        if (await settingsFile.exists()) await settingsFile.delete();
        final tempFile = File(tempRom);
        if (await tempFile.exists()) await tempFile.delete();
        final tempLog = File('$tempRom.log');
        if (await tempLog.exists()) await tempLog.delete();
      }
    } catch (e) {
      await _setStatus('$e', error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _archiveExistingCurrentIfNeeded() async {
    await _refreshHistory();
    if (_history.isNotEmpty ||
        !await File(_rom).exists() ||
        !await File(_save).exists()) {
      return;
    }
    final id = _newRunId();
    final dir = Directory(_join(_historyDir, id));
    await dir.create(recursive: true);
    await File(_rom).copy(_join(dir.path, '$romBaseName.gba'));
    await File(_save).copy(_join(dir.path, '$romBaseName.sav'));
    final currentLog = File('$_rom.log');
    if (await currentLog.exists()) {
      await currentLog.copy(_join(dir.path, '$romBaseName.gba.log'));
    }
    await _refreshHistory();
  }

  Future<void> _syncActiveSaveToHistory() async {
    final activeId = _activeRunId;
    if (activeId == null || _save.isEmpty || !await File(_save).exists())
      return;
    for (final run in _history) {
      if (run.id == activeId &&
          run.savePath.toLowerCase() != _save.toLowerCase()) {
        try {
          await File(_save).copy(run.savePath);
        } on FileSystemException {
          // mGBA may be writing the active save at this instant; the next
          // timer tick or run switch will try again.
        }
        return;
      }
    }
  }

  void _startSaveSyncTimer() {
    _saveSyncTimer?.cancel();
    if (_activeRunId == null) return;
    _saveSyncTimer = Timer.periodic(
      const Duration(seconds: 8),
      (_) => _syncActiveSaveToHistory(),
    );
  }

  Uint8List _settingsBytes() {
    final payload = utf8.encode(settingsString.substring(3));
    // .rnqs header: version (uint32 BE), text size (uint32 BE), Base64 text.
    final bytes = ByteData(8 + payload.length);
    bytes.setUint32(0, 322, Endian.big);
    bytes.setUint32(4, payload.length, Endian.big);
    for (var i = 0; i < payload.length; i++) {
      bytes.setUint8(8 + i, payload[i]);
    }
    return bytes.buffer.asUint8List();
  }

  Future<String> _findJava() async {
    if (_java.isNotEmpty && await File(_java).exists()) return _java;
    if (_java.isNotEmpty &&
        _java.toLowerCase() != 'java' &&
        _java.toLowerCase() != 'java.exe') {
      throw Exception(_t('Java wurde hier nicht gefunden: $_java',
          'Java was not found here: $_java'));
    }
    final result = await Process.run('where.exe', ['java'], runInShell: false);
    if (result.exitCode != 0 || (result.stdout as String).trim().isEmpty) {
      throw Exception(_t(
          'Java wurde nicht gefunden. Installiere Java oder lege java.exe im Unterordner jre\\bin des Randomizer-Ordners ab.',
          'Java was not found. Install Java or place java.exe in the Randomizer folder’s jre\\bin subfolder.'));
    }
    return (result.stdout as String).trim().split(RegExp(r'\r?\n')).first;
  }

  Future<void> _launchEmulator(String romPath,
      {required String saveDirectory}) async {
    await Directory(saveDirectory).create(recursive: true);
    await Process.start(
      _emulator,
      // mGBA's savegamePath config override is a directory; the emulator
      // creates the matching .sav file there for this ROM.
      ['-C', 'savegamePath=$saveDirectory', romPath],
      mode: ProcessStartMode.detached,
      runInShell: false,
    );
  }

  Future<void> _checkFile(String path, String label) async {
    if (!await File(path).exists()) {
      throw Exception(_t(
          '$label nicht gefunden:\n$path\n\nPrüfe den Basisordner und die Ordnerstruktur.',
          '$label was not found:\n$path\n\nCheck the selected path and folder structure.'));
    }
  }

  Future<void> _copyReplacing(String source, String destination) async {
    if (source.toLowerCase() == destination.toLowerCase()) return;
    final target = File(destination);
    await target.parent.create(recursive: true);
    final suffix = DateTime.now().microsecondsSinceEpoch;
    final staged = File('$destination.$suffix.tmp');
    final backup = File('$destination.$suffix.bak');
    var movedOriginal = false;
    try {
      await File(source).copy(staged.path);
      if (await target.exists()) {
        await target.rename(backup.path);
        movedOriginal = true;
      }
      await staged.rename(target.path);
      if (movedOriginal) await backup.delete();
    } catch (_) {
      if (movedOriginal && !await target.exists() && await backup.exists()) {
        await backup.rename(target.path);
      }
      rethrow;
    } finally {
      if (await staged.exists()) await staged.delete();
      if (await backup.exists() && await target.exists()) await backup.delete();
    }
  }

  String _newRunId() {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    String three(int n) => n.toString().padLeft(3, '0');
    return '${now.year}${two(now.month)}${two(now.day)}_${two(now.hour)}'
        '${two(now.minute)}${two(now.second)}_${three(now.millisecond)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => _windowCommand('drag'),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: const Color(0xff137b55),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      padding: const EdgeInsets.all(7),
                      child: const _PokeBall(size: 34),
                    ),
                    const SizedBox(width: 13),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('POKÉMON  •  RANDOMIZER',
                            style: TextStyle(
                                color: Color(0xff687c70),
                                fontSize: 10,
                                letterSpacing: 1.5,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 3),
                        Text(
                            _t('Pokémon Easy Randomize',
                                'Pokémon Easy Randomize'),
                            style: const TextStyle(
                                color: Color(0xff173b2d),
                                fontSize: 20,
                                fontWeight: FontWeight.w900)),
                      ],
                    ),
                    const Spacer(),
                    PopupMenuButton<String>(
                      tooltip: _t('Sprache wählen', 'Choose language'),
                      onSelected: _changeLanguage,
                      itemBuilder: (context) => const [
                        PopupMenuItem(value: 'de', child: Text('Deutsch')),
                        PopupMenuItem(value: 'en', child: Text('English')),
                      ],
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                        child: Row(children: [
                          const Icon(Icons.language_rounded, size: 19),
                          const SizedBox(width: 4),
                          Text(_language.toUpperCase(),
                              style:
                                  const TextStyle(fontWeight: FontWeight.w800)),
                        ]),
                      ),
                    ),
                    IconButton(
                      tooltip: _t('Einrichtungsassistent und Hilfe',
                          'Setup wizard and help'),
                      onPressed: _busy ? null : () => _showSetupWizard(),
                      icon: const Icon(Icons.help_outline_rounded),
                    ),
                    TextButton.icon(
                      onPressed: _busy ? null : _openSettings,
                      icon: const Icon(Icons.tune_rounded),
                      label: Text(_t('Einstellungen', 'Settings')),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _t('Minimieren', 'Minimize'),
                      onPressed: () => _windowCommand('minimize'),
                      icon: const Icon(Icons.remove_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xffe6efe4),
                        foregroundColor: const Color(0xff365343),
                      ),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      tooltip: _t('Schließen', 'Close'),
                      onPressed: () => _windowCommand('close'),
                      icon: const Icon(Icons.close_rounded),
                      style: IconButton.styleFrom(
                        backgroundColor: const Color(0xfff8e6e2),
                        foregroundColor: const Color(0xffa33b2d),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(
                      width: 218,
                      child: Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: const Color(0xff123e32),
                          borderRadius: BorderRadius.circular(22),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(6, 4, 6, 14),
                              child: Text(
                                  _t('SPIELEBIBLIOTHEK', 'GAME LIBRARY'),
                                  style: TextStyle(
                                      color: Color(0xffa4c7b1),
                                      fontSize: 10,
                                      letterSpacing: 1.4,
                                      fontWeight: FontWeight.w800)),
                            ),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xff21664c),
                                borderRadius: BorderRadius.circular(16),
                                border:
                                    Border.all(color: const Color(0xff56a77c)),
                              ),
                              child: Row(
                                children: [
                                  _PokeBall(size: 33),
                                  SizedBox(width: 10),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Pokémon Emerald',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.w800,
                                                fontSize: 13)),
                                        SizedBox(height: 3),
                                        Text('GAME BOY ADVANCE',
                                            style: TextStyle(
                                                color: Color(0xffc7e4d1),
                                                fontSize: 9,
                                                letterSpacing: 1)),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            const Spacer(),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: const Color(0xff1a4b3b),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.info_outline_rounded,
                                      size: 17, color: Color(0xffa4c7b1)),
                                  SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _t('Weitere Pokémon-Spiele können später ergänzt werden.',
                                          'More Pokémon games can be added later.'),
                                      style: TextStyle(
                                          color: Color(0xffd5e8dc),
                                          fontSize: 11,
                                          height: 1.35),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: [
                          Container(
                            height: 105,
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 22, vertical: 16),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xff16875c), Color(0xff075c48)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(22),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Text(
                                          _t('DEIN ABENTEUER IN HOENN',
                                              'YOUR HOENN ADVENTURE'),
                                          style: TextStyle(
                                              color: Color(0xffccebd8),
                                              fontSize: 10,
                                              letterSpacing: 1.5,
                                              fontWeight: FontWeight.w800)),
                                      SizedBox(height: 5),
                                      Text('Pokémon Emerald',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 25,
                                              fontWeight: FontWeight.w900)),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 8),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: .14),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(Icons.circle,
                                          size: 9, color: Color(0xffa6f2bb)),
                                      SizedBox(width: 7),
                                      Text('GBA  ·  UPR-ZX  ·  mGBA',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 11,
                                              fontWeight: FontWeight.w700)),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 14),
                          Expanded(
                            child: Card(
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.inventory_2_rounded,
                                            color: Color(0xff16875c)),
                                        const SizedBox(width: 9),
                                        Expanded(
                                            child: Text(
                                                _t('Deine Spielstände',
                                                    'Your save files'),
                                                style: TextStyle(
                                                    fontSize: 18,
                                                    fontWeight: FontWeight.w900,
                                                    color: Color(0xff173b2d)))),
                                        IconButton.filledTonal(
                                          tooltip: _t('Historie aktualisieren',
                                              'Refresh history'),
                                          onPressed:
                                              _busy ? null : _refreshHistory,
                                          icon:
                                              const Icon(Icons.refresh_rounded),
                                        ),
                                      ],
                                    ),
                                    if (_history.isNotEmpty) ...[
                                      const SizedBox(height: 8),
                                      DropdownButtonFormField<String>(
                                        value: _selectedRunId,
                                        isExpanded: true,
                                        itemHeight: null,
                                        menuMaxHeight: 420,
                                        decoration: InputDecoration(
                                          labelText: _t('Abenteuer auswählen',
                                              'Select adventure'),
                                          border: OutlineInputBorder(
                                              borderRadius: BorderRadius.all(
                                                  Radius.circular(14))),
                                          prefixIcon: Icon(Icons.history),
                                          contentPadding: EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 12),
                                        ),
                                        selectedItemBuilder: (context) =>
                                            _history
                                                .map((run) => Align(
                                                      alignment:
                                                          Alignment.centerLeft,
                                                      child: Text(
                                                        '${run.label}  ·  🏅 ${run.badges?.toString() ?? '?'}/8  ·  ${run.trainerName.isEmpty ? _t('Trainer unbekannt', 'Unknown trainer') : run.trainerName}  ·  ${_t('Starter', 'Starter')}: ${run.actualStarter ?? (run.starters.isNotEmpty ? run.starters.join(' / ') : _t('offen', 'not identified'))}',
                                                        maxLines: 1,
                                                        softWrap: false,
                                                        overflow: TextOverflow
                                                            .ellipsis,
                                                      ),
                                                    ))
                                                .toList(),
                                        items: _history
                                            .map((run) => DropdownMenuItem(
                                                  value: run.id,
                                                  child: SizedBox(
                                                    width: double.infinity,
                                                    child: Column(
                                                      mainAxisSize:
                                                          MainAxisSize.min,
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                            '${run.label}  ·  🏅 ${run.badges?.toString() ?? '?'}/8 ${_t('Orden', 'badges')}',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: const TextStyle(
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700)),
                                                        Text(
                                                            '${run.trainerName.isEmpty ? _t('Trainer unbekannt', 'Unknown trainer') : run.trainerName}  ·  ${_t('Starter', 'Starter')}: ${run.actualStarter ?? (run.starters.isNotEmpty ? run.starters.join(' / ') : _t('offen', 'not identified'))}',
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                            style: Theme.of(
                                                                    context)
                                                                .textTheme
                                                                .bodySmall),
                                                      ],
                                                    ),
                                                  ),
                                                ))
                                            .toList(),
                                        onChanged: _busy
                                            ? null
                                            : (value) => setState(
                                                () => _selectedRunId = value),
                                      ),
                                    ],
                                    const SizedBox(height: 10),
                                    Expanded(
                                      child: _history.any(
                                              (run) => run.id == _selectedRunId)
                                          ? _buildSelectedRunSummary(
                                              _history.firstWhere((run) =>
                                                  run.id == _selectedRunId))
                                          : _buildEmptyInventory(),
                                    ),
                                    if (_busy || _error) ...[
                                      const SizedBox(height: 8),
                                      _buildStatusMessage(),
                                    ],
                                    const SizedBox(height: 10),
                                    Row(
                                      children: [
                                        Expanded(
                                          child: _buildFooterBadges(),
                                        ),
                                        const SizedBox(width: 12),
                                        OutlinedButton.icon(
                                          onPressed:
                                              _busy ? null : _launchCurrent,
                                          icon: const Icon(
                                              Icons.play_arrow_rounded,
                                              size: 19),
                                          label: Text(
                                              _t('Weiterspielen', 'Continue')),
                                          style: OutlinedButton.styleFrom(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 12)),
                                        ),
                                        const SizedBox(width: 8),
                                        FilledButton.icon(
                                          onPressed:
                                              _busy ? null : _rerandomize,
                                          icon: const Icon(
                                              Icons.casino_outlined,
                                              size: 18),
                                          label:
                                              Text(_t('Neuer Run', 'New Run')),
                                          style: FilledButton.styleFrom(
                                              visualDensity:
                                                  VisualDensity.compact,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                      horizontal: 14,
                                                      vertical: 12)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyInventory() => Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const _PokeBall(size: 58),
            const SizedBox(height: 12),
            Text(
                _t('Noch keine Abenteuer gespeichert',
                    'No adventures saved yet'),
                style: Theme.of(context)
                    .textTheme
                    .titleMedium
                    ?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 5),
            Text(
                _t('Starte einen neuen Run, um dein Inventar zu füllen.',
                    'Start a new run to fill your inventory.'),
                style: Theme.of(context).textTheme.bodySmall),
          ],
        ),
      );

  Widget _buildSelectedRunSummary(RunRecord run) {
    final theme = Theme.of(context);
    final team = List<EmeraldPartyMember?>.generate(
        6, (index) => index < run.team.length ? run.team[index] : null);
    return Column(
      children: [
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              InkWell(
                onTap: () => _showPlayerDetails(run),
                borderRadius: BorderRadius.circular(18),
                child: Container(
                  width: 240,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                      color: const Color(0xffeaf4e9),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: const Color(0xffd5e6d5))),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Expanded(
                          child: FittedBox(
                              fit: BoxFit.contain,
                              child: _EmeraldTrainerSprite(
                                  isFemale: run.isFemale))),
                      const SizedBox(height: 3),
                      Text(
                          run.trainerName.isEmpty
                              ? _t('Trainer', 'Trainer')
                              : run.trainerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w900,
                              color: Color(0xff173b2d))),
                      Text(
                          run.isFemale
                              ? _t('Trainerin', 'Trainer')
                              : _t('Trainer', 'Trainer'),
                          style: theme.textTheme.bodySmall
                              ?.copyWith(color: const Color(0xff668070))),
                      Text('Sprite: kyledove / Showdown',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall?.copyWith(
                              color: const Color(0xff8a9a8f), fontSize: 8)),
                      const SizedBox(height: 3),
                      Text(run.label,
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.labelSmall
                              ?.copyWith(color: const Color(0xff718477))),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      const Icon(Icons.catching_pokemon_rounded,
                          size: 18, color: Color(0xff16875c)),
                      const SizedBox(width: 6),
                      Text('${_t('TEAM', 'TEAM')}  ·  ${run.team.length}/6',
                          style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1,
                              color: Color(0xff456553)))
                    ]),
                    const SizedBox(height: 8),
                    Expanded(
                      child: Column(
                        children: [
                          for (var row = 0; row < 2; row++) ...[
                            if (row > 0) const SizedBox(height: 8),
                            Expanded(
                              child: Row(
                                children: [
                                  for (var col = 0; col < 3; col++) ...[
                                    if (col > 0) const SizedBox(width: 8),
                                    Expanded(
                                        child: _PokemonInventorySlot(
                                            member: team[row * 3 + col],
                                            english: _language == 'en',
                                            onTap: team[row * 3 + col] == null
                                                ? null
                                                : () => _showPokemonDetails(run,
                                                    team[row * 3 + col]!))),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFooterBadges() {
    final selected = _history.where((run) => run.id == _selectedRunId);
    final run = selected.isEmpty ? null : selected.first;
    return Row(children: [
      Text(_t('ORDEN', 'BADGES'),
          style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w900,
              letterSpacing: 1,
              color: Color(0xff456553))),
      const SizedBox(width: 8),
      for (var i = 0; i < 8; i++) ...[
        if (i > 0) const SizedBox(width: 3),
        _GymBadge(
            index: i,
            earned: run?.badges != null && i < run!.badges!,
            english: _language == 'en'),
      ],
      const SizedBox(width: 6),
      Text(run?.badges == null ? '?/8' : '${run!.badges}/8',
          style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Color(0xff456553))),
    ]);
  }

  Widget _buildStatusMessage() {
    final color = _error
        ? Theme.of(context).colorScheme.error
        : Theme.of(context).colorScheme.primary;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          if (_busy)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: color),
            )
          else
            Icon(Icons.error_outline, size: 18, color: color),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _status,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }

  void _showPlayerDetails(RunRecord run) {
    final categories = <String>[
      'Items',
      'Key items',
      'Poké Balls',
      'TMs & HMs',
      'Berries'
    ];
    final labels = _language == 'en'
        ? categories
        : const ['Items', 'Basis-Items', 'Pokébälle', 'TMs & VMs', 'Beeren'];
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xfff3f8ed),
        title: Row(children: [
          const Icon(Icons.backpack_outlined, color: Color(0xff16875c)),
          const SizedBox(width: 9),
          Text(_t('Spieler-Inventar', 'Player inventory')),
        ]),
        content: SizedBox(
          width: 540,
          height: 500,
          child: Column(children: [
            Row(children: [
              const Icon(Icons.account_balance_wallet_outlined, size: 19),
              const SizedBox(width: 8),
              Text(_t('₽ ${run.money}', '₽ ${run.money}'),
                  style: const TextStyle(
                      fontSize: 17, fontWeight: FontWeight.w900)),
              const Spacer(),
              Text('${run.inventory.length} ${_t('Gegenstände', 'items')}'),
            ]),
            const Divider(height: 20),
            Expanded(
              child: ListView(
                children: [
                  for (var i = 0; i < categories.length; i++)
                    _inventorySection(run, categories[i], labels[i]),
                ],
              ),
            ),
          ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_t('Schließen', 'Close')))
        ],
      ),
    );
  }

  Widget _inventorySection(RunRecord run, String category, String label) {
    final items =
        run.inventory.where((item) => item.pocket == category).toList();
    return ExpansionTile(
      initiallyExpanded: items.isNotEmpty,
      leading: const Icon(Icons.inventory_2_outlined, color: Color(0xff4b8061)),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      subtitle: Text('${items.length} ${_t('Sorten', 'stacks')}'),
      children: items.isEmpty
          ? [ListTile(dense: true, title: Text(_t('Leer', 'Empty')))]
          : [
              for (final item in items)
                FutureBuilder<Map<String, dynamic>>(
                  future: _pokemonLookup(),
                  builder: (context, snapshot) {
                    final data = snapshot.data;
                    final names = data?['items']?[item.id.toString()];
                    final name = names is Map
                        ? (names[_language] ?? names['en'] ?? '#${item.id}')
                        : '#${item.id}';
                    return ListTile(
                      dense: true,
                      leading: const Icon(Icons.circle,
                          size: 9, color: Color(0xffd69a32)),
                      title: Text('$name'),
                      trailing: Text('×${item.quantity}',
                          style: const TextStyle(fontWeight: FontWeight.w800)),
                    );
                  },
                ),
            ],
    );
  }

  Future<Map<String, dynamic>> _pokemonLookup() async {
    return _pokemonLookupCache ??= rootBundle
        .loadString('assets/pokemon_lookup.json')
        .then((raw) => jsonDecode(raw) as Map<String, dynamic>);
  }

  void _showPokemonDetails(RunRecord run, EmeraldPartyMember member) {
    final starter = run.actualStarter != null &&
        member.nickname.toLowerCase() == run.actualStarter!.toLowerCase();
    final dex = member.species >= 252 && member.species <= 276
        ? 201
        : (member.species > 276 ? member.species - 25 : member.species);
    showDialog<void>(
      context: context,
      builder: (context) => FutureBuilder<Map<String, dynamic>>(
        future: _pokemonLookup(),
        builder: (context, snapshot) {
          final lookup = snapshot.data;
          final speciesData = lookup?['species']?[dex.toString()];
          final name = speciesData is Map
              ? (speciesData['names']?[_language] ??
                  speciesData['names']?['en'] ??
                  'Pokémon #$dex')
              : 'Pokémon #$dex';
          final types = speciesData is Map
              ? (speciesData['types'] as List? ?? const [])
              : const [];
          final abilities = speciesData is Map
              ? (speciesData['abilities'] as List? ?? const [])
              : const [];
          final abilityIndex = abilities.length < 2 ? 0 : member.abilitySlot;
          final abilityId = abilities.isEmpty
              ? null
              : abilities[abilityIndex.clamp(0, abilities.length - 1)];
          final abilityNames = abilityId == null
              ? null
              : lookup?['abilities']?[abilityId.toString()];
          final itemNames = lookup?['items']?[member.heldItem.toString()];
          return AlertDialog(
            backgroundColor: const Color(0xfff3f8ed),
            title: Text(member.nickname.isEmpty
                ? '$name · Lv. ${member.level}'
                : '${member.nickname} · $name'),
            content: SizedBox(
              width: 390,
              child: snapshot.connectionState != ConnectionState.done
                  ? const SizedBox(
                      height: 170,
                      child: Center(child: CircularProgressIndicator()))
                  : SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                      SizedBox(
                          width: 132,
                          height: 112,
                          child: Image.network(
                              'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/$dex.png',
                              filterQuality: FilterQuality.none,
                              errorBuilder: (_, __, ___) => const Icon(
                                  Icons.catching_pokemon,
                                  size: 70,
                                  color: Color(0xff508467)))),
                      Wrap(spacing: 6, children: [
                        for (final typeId in types)
                          _infoChip(
                              _localizedLookup(
                                  lookup?['types']?[typeId.toString()]),
                              const Color(0xffdceee0))
                      ]),
                      if (starter)
                        _infoChip(
                            _t('Starter', 'Starter'), const Color(0xffffedbf)),
                      _detailLine(_t('Art', 'Species'),
                          '$name (#${dex.toString().padLeft(3, '0')})'),
                      _detailLine(_t('Level', 'Level'), '${member.level}'),
                      _detailLine(_t('Fähigkeit', 'Ability'),
                          _localizedLookup(abilityNames)),
                      _detailLine(
                          _t('Getragenes Item', 'Held item'),
                          member.heldItem == 0
                              ? _t('Keines', 'None')
                              : _localizedLookup(itemNames)),
                      const SizedBox(height: 8),
                      Align(
                          alignment: Alignment.centerLeft,
                          child: Text(_t('ATTACKEN · AP', 'MOVES · PP'),
                              style: const TextStyle(
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 1,
                                  color: Color(0xff456553)))),
                      if (member.moves.isEmpty)
                        Padding(
                            padding: const EdgeInsets.all(8),
                            child: Text(_t('Keine Attacken gespeichert',
                                'No moves stored'))),
                      for (final move in member.moves) _moveLine(lookup, move),
                    ])),
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text(_t('Schließen', 'Close')))
            ],
          );
        },
      ),
    );
  }

  String _localizedLookup(dynamic value) {
    if (value is Map)
      return (value[_language] ?? value['en'] ?? '—').toString();
    return '—';
  }

  Widget _infoChip(String label, Color color) => Chip(
        visualDensity: VisualDensity.compact,
        backgroundColor: color,
        label: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
      );

  Widget _moveLine(Map<String, dynamic>? lookup, EmeraldMoveSlot move) {
    final moveData = lookup?['moves']?[move.id.toString()];
    final name = _localizedLookup(moveData?['names']);
    final basePp = moveData?['pp'] as int? ?? 0;
    final maxPp = basePp == 0 ? 0 : (basePp * (5 + move.ppUps) / 5).floor();
    final typeId = moveData?['type'];
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(children: [
        Expanded(
            child: Text(name,
                style: const TextStyle(fontWeight: FontWeight.w700))),
        if (typeId != null)
          Text(_localizedLookup(lookup?['types']?[typeId.toString()]),
              style: const TextStyle(fontSize: 11, color: Color(0xff668070))),
        const SizedBox(width: 9),
        Text('${move.pp}/$maxPp ${_t('AP', 'PP')}',
            style: const TextStyle(fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _detailLine(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(children: [
          Expanded(
              child: Text(label,
                  style: const TextStyle(color: Color(0xff668070)))),
          Flexible(
              child: Text(value,
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontWeight: FontWeight.w700))),
        ]),
      );
}

class _PokemonInventorySlot extends StatelessWidget {
  const _PokemonInventorySlot(
      {required this.member, required this.english, this.onTap});
  final EmeraldPartyMember? member;
  final bool english;
  final VoidCallback? onTap;

  int? get _nationalDex {
    final species = member?.species;
    if (species == null || species < 1 || species > 411) return null;
    if (species >= 252 && species <= 276) return 201;
    return species > 276 ? species - 25 : species;
  }

  @override
  Widget build(BuildContext context) {
    final pokemon = member;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(15),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: pokemon == null ? const Color(0xfff5f8f3) : Colors.white,
            borderRadius: BorderRadius.circular(15),
            border: Border.all(
                color: pokemon == null
                    ? const Color(0xffe4ebe1)
                    : const Color(0xffd7e5d5))),
        child: pokemon == null
            ? Row(children: [
                Icon(Icons.add_rounded, color: Colors.grey.shade400),
                const SizedBox(width: 8),
                Text(english ? 'Empty slot' : 'Freier Platz',
                    style: TextStyle(
                        color: Colors.grey.shade500,
                        fontSize: 12,
                        fontWeight: FontWeight.w600))
              ])
            : Row(
                children: [
                  SizedBox(
                    width: 64,
                    height: 64,
                    child: _nationalDex == null
                        ? const Icon(Icons.catching_pokemon_rounded,
                            size: 38, color: Color(0xff80a38d))
                        : Image.network(
                            'https://raw.githubusercontent.com/PokeAPI/sprites/master/sprites/pokemon/${_nationalDex!}.png',
                            filterQuality: FilterQuality.none,
                            errorBuilder: (_, __, ___) => const Icon(
                                Icons.catching_pokemon_rounded,
                                size: 38,
                                color: Color(0xff80a38d))),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                            pokemon.nickname.isEmpty
                                ? 'Pokémon #${pokemon.species}'
                                : pokemon.nickname,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xff173b2d))),
                        const SizedBox(height: 3),
                        Text('Lv. ${pokemon.level}',
                            style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Color(0xff728477))),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _GymBadge extends StatelessWidget {
  const _GymBadge(
      {required this.index, required this.earned, required this.english});
  final int index;
  final bool earned;
  final bool english;

  @override
  Widget build(BuildContext context) => Tooltip(
        message: (english
            ? [
                'Stone',
                'Knuckle',
                'Dynamo',
                'Heat',
                'Balance',
                'Feather',
                'Mind',
                'Rain'
              ]
            : [
                'Stein',
                'Knöchel',
                'Dynamo',
                'Hitze',
                'Balance',
                'Feder',
                'Geist',
                'Schauer'
              ])[index],
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          width: 30,
          height: 30,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: earned ? const Color(0xffd7efe0) : const Color(0xffedf0eb),
              border: Border.all(
                  color: earned
                      ? const Color(0xff8fc7a0)
                      : const Color(0xffd8ded6))),
          child: ClipRect(
            child: SizedBox(
              width: 30,
              height: 30,
              child: OverflowBox(
                alignment: Alignment.centerLeft,
                minWidth: 240,
                maxWidth: 240,
                minHeight: 30,
                maxHeight: 30,
                child: Transform.translate(
                  offset: Offset(-index * 30.0, 0),
                  child: Opacity(
                    opacity: earned ? 1 : 0.38,
                    child: ColorFiltered(
                      colorFilter: ColorFilter.matrix(earned
                          ? const [
                              1,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                            ]
                          : const [
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0.2126,
                              0.7152,
                              0.0722,
                              0,
                              0,
                              0,
                              0,
                              0,
                              1,
                              0,
                            ]),
                      child: Image.asset(
                        'assets/hoenn_badges.png',
                        width: 240,
                        height: 30,
                        fit: BoxFit.fill,
                        filterQuality: FilterQuality.none,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
}

class _EmeraldTrainerSprite extends StatelessWidget {
  const _EmeraldTrainerSprite({required this.isFemale});
  final bool isFemale;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 152,
        height: 152,
        child: Image.network(
          'https://play.pokemonshowdown.com/sprites/trainers/${isFemale ? 'may-e' : 'brendan-e'}.png',
          filterQuality: FilterQuality.none,
          fit: BoxFit.contain,
          errorBuilder: (_, __, ___) =>
              CustomPaint(painter: _TrainerPainter(isFemale)),
        ),
      );
}

class _TrainerPainter extends CustomPainter {
  const _TrainerPainter(this.isFemale);
  final bool isFemale;

  @override
  void paint(Canvas canvas, Size size) {
    final sx = size.width / 24, sy = size.height / 34;
    void block(int x, int y, int w, int h, Color color) {
      canvas.drawRect(Rect.fromLTWH(x * sx, y * sy, w * sx, h * sy),
          Paint()..color = color);
    }

    const outline = Color(0xff243b42),
        skin = Color(0xffffc98f),
        shirt = Color(0xff16875c),
        pants = Color(0xff31536b),
        white = Color(0xfff4f4e8),
        red = Color(0xffdf564b);
    // Compact pixel-art trainer inspired by the Emerald-era player sprites.
    block(6, 3, 12, 2, outline);
    block(4, 5, 16, 2, white);
    block(7, 5, 10, 1, red);
    block(7, 7, 10, 1, outline);
    block(6, 8, 12, 7, skin);
    block(5, 9, 2, 5, outline);
    block(17, 9, 2, 5, outline);
    block(8, 10, 2, 1, outline);
    block(14, 10, 2, 1, outline);
    block(10, 13, 4, 1, Color(0xffb46e64));
    if (isFemale) {
      block(5, 9, 2, 8, const Color(0xffa74436));
      block(17, 9, 2, 8, const Color(0xffa74436));
      block(6, 14, 12, 3, const Color(0xffd97745));
    }
    block(8, 15, 8, 2, skin);
    block(5, 17, 14, 8, shirt);
    block(3, 18, 3, 7, skin);
    block(18, 18, 3, 7, skin);
    block(7, 25, 4, 6, pants);
    block(13, 25, 4, 6, pants);
    block(6, 31, 6, 2, outline);
    block(12, 31, 6, 2, outline);
    block(5, 19, 3, 2, white);
    block(16, 19, 3, 2, white);
    block(10, 18, 4, 5, Color(0xffc33f45));
  }

  @override
  bool shouldRepaint(covariant _TrainerPainter oldDelegate) =>
      oldDelegate.isFemale != isFemale;
}

class _SettingPathField extends StatelessWidget {
  const _SettingPathField({
    required this.label,
    required this.hint,
    required this.controller,
    required this.onPick,
    this.folder = false,
  });

  final String label;
  final String hint;
  final TextEditingController controller;
  final Future<String?> Function() onPick;
  final bool folder;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: label,
            hintText: hint,
            border: const OutlineInputBorder(),
            isDense: true,
            suffixIcon: IconButton(
              tooltip: folder
                  ? 'Ordner auswählen / Browse for folder'
                  : 'Datei auswählen / Browse for file',
              icon: Icon(
                  folder ? Icons.folder_open_rounded : Icons.file_open_rounded),
              onPressed: () async {
                final selected = await onPick();
                if (selected != null && selected.isNotEmpty) {
                  controller.text = selected;
                }
              },
            ),
          ),
        ),
      );
}

class _PokeBall extends StatelessWidget {
  const _PokeBall({required this.size});

  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _PokeBallPainter(),
      );
}

class _PokeBallPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.shortestSide / 2;
    final outer = Paint()..color = const Color(0xff173b2d);
    final lower = Paint()..color = const Color(0xfff8fbf5);
    final upper = Paint()..color = const Color(0xfff05a50);
    canvas.drawCircle(center, radius, outer);
    canvas.drawCircle(center, radius * 0.88, lower);
    canvas.save();
    canvas.clipPath(Path()
      ..addRect(Rect.fromLTRB(center.dx - radius, center.dy - radius,
          center.dx + radius, center.dy)));
    canvas.drawCircle(center, radius * 0.88, upper);
    canvas.restore();
    canvas.drawRect(
      Rect.fromLTRB(center.dx - radius, center.dy - radius * 0.10,
          center.dx + radius, center.dy + radius * 0.10),
      outer,
    );
    canvas.drawCircle(center, radius * 0.27, lower);
    canvas.drawCircle(center, radius * 0.16, outer);
  }

  @override
  bool shouldRepaint(covariant _PokeBallPainter oldDelegate) => false;
}
