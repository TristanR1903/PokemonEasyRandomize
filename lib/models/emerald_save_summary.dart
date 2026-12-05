import 'emerald_party_member.dart';
import 'emerald_bag_item.dart';

/// Extracts party, trainer, badge, and inventory data from an Emerald save.
class EmeraldSaveSummary {
  const EmeraldSaveSummary({
    required this.party,
    required this.badges,
    this.trainerName = '',
    this.isFemale = false,
    this.inventory = const [],
    this.money = 0,
  });

  final List<EmeraldPartyMember> party;
  final int badges;
  final String trainerName;
  final bool isFemale;
  final List<EmeraldBagItem> inventory;
  final int money;
}
