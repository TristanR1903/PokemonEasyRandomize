import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../app_config.dart';
import 'home_page.dart';
import '../emerald_save_parser.dart';
import '../emerald_species_mapper.dart';
import '../models/run_record.dart';
import '../widgets/emerald_trainer_sprite.dart';
import '../widgets/gym_badge.dart';
import '../widgets/poke_ball.dart';
import '../widgets/pokemon_inventory_slot.dart';
import '../widgets/setting_path_field.dart';

part 'home_page_settings.dart';
part 'home_page_runs.dart';
part 'home_page_view.dart';

class HomePageState extends State<HomePage> {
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
  Widget build(BuildContext context) => _buildHomePage(context);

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

  void _updateState(VoidCallback callback) {
    if (!mounted) return;
    setState(callback);
  }
}
