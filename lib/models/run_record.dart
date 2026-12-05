import 'emerald_party_member.dart';
import 'emerald_bag_item.dart';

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
