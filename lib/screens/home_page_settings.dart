part of 'home_page_state.dart';

extension HomePageSettings on HomePageState {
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
        _status = localized(_language, 'Bereit', 'Ready');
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
    if (mounted) _updateState(() {});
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
        localized(_language, 'Einstellungen gespeichert.', 'Settings saved.'));
  }

  String _t(String german, String english) =>
      localized(_language, german, english);

  Future<void> _windowCommand(String command) async {
    try {
      await HomePageState._windowChannel.invokeMethod<void>(command);
    } on PlatformException catch (error) {
      await _setStatus(
          _t('Fensteraktion fehlgeschlagen: ${error.message}',
              'Window action failed: ${error.message}'),
          error: true);
    }
  }

  Future<String?> _pickPath({required bool folder}) async {
    try {
      return await HomePageState._windowChannel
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
    _updateState(() {
      _language = language;
      _status = localized(language, 'Sprache geändert.', 'Language changed.');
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
                          _updateState(() => _language = value);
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
                SettingPathField(
                    label: _t('Randomizer-JAR', 'Randomizer JAR'),
                    hint: _t(
                        'Pfad zu PokeRandoZX.jar', 'Path to PokeRandoZX.jar'),
                    controller: _jarPath,
                    onPick: () => _pickPath(folder: false)),
                SettingPathField(
                    label: _t('Java-Programm', 'Java executable'),
                    hint: _t(
                        'java aus PATH oder vollständiger Pfad zu java.exe',
                        'java on PATH or the full path to java.exe'),
                    controller: _javaPath,
                    onPick: () => _pickPath(folder: false)),
                SettingPathField(
                    label: _t('mGBA-Emulator', 'mGBA emulator'),
                    hint: _t('Pfad zu mGBA.exe', 'Path to mGBA.exe'),
                    controller: _emulatorPath,
                    onPick: () => _pickPath(folder: false)),
                SettingPathField(
                    label: _t('Original-ROM', 'Source ROM'),
                    hint: _t('GBA-Datei als Randomizer-Eingabe',
                        'GBA file used as the randomizer input'),
                    controller: _sourceRomPath,
                    onPick: () => _pickPath(folder: false)),
                SettingPathField(
                    label: _t('Save-Vorlage', 'Save template'),
                    hint: _t('Save-Datei für einen frischen Lauf',
                        'Save file used to start a fresh run'),
                    controller: _sourceSavePath,
                    onPick: () => _pickPath(folder: false)),
                SettingPathField(
                    label: _t('Ausgabe-Ordner', 'Output folder'),
                    hint: _t(
                        'Aktueller Lauf und zeitgestempelte Historienkopien',
                        'Current run and timestamped history copies'),
                    controller: _outputFolderPath,
                    folder: true,
                    onPick: () => _pickPath(folder: true)),
                SettingPathField(
                    label: _t('Ordner für aktuellen Spielstand',
                        'Current save folder'),
                    hint: _t('mGBA speichert die .sav-Datei in diesem Ordner',
                        'mGBA stores the .sav file in this folder'),
                    controller: _currentSaveFolderPath,
                    folder: true,
                    onPick: () => _pickPath(folder: true)),
                SettingPathField(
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
}
