import 'emerald_move_slot.dart';

class EmeraldPartyMember {
  const EmeraldPartyMember({
    required this.species,
    required this.level,
    required this.nickname,
    this.personality = 0,
    this.heldItem = 0,
    this.moves = const [],
    this.otId = 0,
  });

  final int species;
  final int level;
  final String nickname;
  final int personality;
  final int heldItem;
  final List<EmeraldMoveSlot> moves;
  final int otId;
  int get nature => personality % 25;
  int get abilitySlot => personality & 1;

  String get label => nickname.isEmpty
      ? 'Pokémon #${species.toString().padLeft(3, '0')} · Lv. $level'
      : '$nickname · Lv. $level';
}
