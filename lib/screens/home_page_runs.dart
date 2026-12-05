part of 'home_page_state.dart';

String _join(String base, String child) =>
    '$base${Platform.pathSeparator}${child.replaceAll(r'\', Platform.pathSeparator)}';

extension HomePageRuns on HomePageState {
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
    _updateState(() {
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

  Future<void> _launchCurrent() async {
    if (_busy) return;
    _updateState(() => _busy = true);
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
      if (mounted) _updateState(() => _busy = false);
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

    _updateState(() => _busy = true);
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
        if (mounted) _updateState(() => _selectedRunId = runId);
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
      if (mounted) _updateState(() => _busy = false);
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
}
