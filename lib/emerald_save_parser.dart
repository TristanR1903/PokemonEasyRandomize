import 'dart:typed_data';

/// Extracts party species/levels and badge count from a retail Pokémon
/// Emerald 128 KiB flash save. Returns null when no valid save slot is found.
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

class EmeraldBagItem {
  const EmeraldBagItem(this.id, this.quantity, this.pocket);
  final int id;
  final int quantity;
  final String pocket;
}

class EmeraldMoveSlot {
  const EmeraldMoveSlot(this.id, this.pp, this.ppUps);
  final int id;
  final int pp;
  final int ppUps;
}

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

class EmeraldSaveParser {
  static const int _sectorSize = 4096;
  static const int _sectorDataSize = 3968;
  static const int _sectorSignature = 0x08012025;
  static const List<int> _saveBlock1Sizes = [3968, 3968, 3968, 3848];

  // Substructure order is indexed by personality % 24. G=Growth, A=Attacks.
  static const List<String> _substructureOrders = [
    'GAEM',
    'GAME',
    'GEAM',
    'GEMA',
    'GMAE',
    'GMEA',
    'AGEM',
    'AGME',
    'AEGM',
    'AEMG',
    'AMGE',
    'AMEG',
    'EGAM',
    'EGMA',
    'EAGM',
    'EAMG',
    'EMGA',
    'EMAG',
    'MGAE',
    'MGEA',
    'MAGE',
    'MAEG',
    'MEGA',
    'MEAG',
  ];

  static EmeraldSaveSummary? parse(Uint8List bytes) {
    if (bytes.length < _sectorSize * 28) return null;

    // Each alternating slot stores SaveBlock2 in sector 0 and SaveBlock1 in
    // sectors 1..4. Pick a complete, checksum-valid slot.
    final slots = <({Uint8List block, Uint8List? trainer, int counter})>[];
    for (var slot = 0; slot < 2; slot++) {
      final sectors = <int, ({Uint8List data, int counter})>{};
      for (var physical = slot * 14; physical < slot * 14 + 14; physical++) {
        final start = physical * _sectorSize;
        final id = _u16(bytes, start + 0xFF4);
        if (id > 13) continue;
        final counter = _u32(bytes, start + 0xFFC);
        final data =
            Uint8List.sublistView(bytes, start, start + _sectorDataSize);
        final previous = sectors[id];
        if (previous == null || counter > previous.counter) {
          sectors[id] = (data: data, counter: counter);
        }
      }

      var valid = true;
      final block = Uint8List(0x3D88);
      var maxCounter = 0;
      var blockOffset = 0;
      for (var id = 1; id <= 4; id++) {
        final sector = sectors[id];
        final physicalMatches = <int>[];
        for (var physical = slot * 14; physical < slot * 14 + 14; physical++) {
          final start = physical * _sectorSize;
          if (_u16(bytes, start + 0xFF4) == id &&
              _u32(bytes, start + 0xFF8) == _sectorSignature) {
            physicalMatches.add(physical);
          }
        }
        if (sector == null || physicalMatches.isEmpty) {
          valid = false;
          break;
        }
        final data = _latestValidSector(bytes, physicalMatches, id);
        if (data == null) {
          valid = false;
          break;
        }
        final size = _saveBlock1Sizes[id - 1];
        block.setRange(blockOffset, blockOffset + size, data);
        blockOffset += size;
        final counter =
            _u32(bytes, physicalMatches.first * _sectorSize + 0xFFC);
        if (counter > maxCounter) maxCounter = counter;
      }
      if (valid && blockOffset == block.length) {
        slots.add((
          block: block,
          trainer: _latestValidSector(bytes, _physicalForId(bytes, slot, 0), 0,
              size: 0xF2C),
          counter: maxCounter
        ));
      }
    }
    if (slots.isEmpty) return null;
    slots.sort((a, b) => b.counter.compareTo(a.counter));
    final block = slots.first.block;

    final count = block[0x234].clamp(0, 6);
    final party = <EmeraldPartyMember>[];
    for (var index = 0; index < count; index++) {
      final offset = 0x238 + index * 100;
      final personality = _u32(block, offset);
      final otId = _u32(block, offset + 4);
      final level = block[offset + 84];
      final checksum = _u16(block, offset + 28);
      final decrypted = Uint8List(48);
      final key = personality ^ otId;
      for (var word = 0; word < 12; word++) {
        final encrypted = _u32(block, offset + 32 + word * 4);
        _putU32(decrypted, word * 4, encrypted ^ key);
      }
      var sum = 0;
      for (var i = 0; i < decrypted.length; i += 2) {
        sum = (sum + _u16(decrypted, i)) & 0xFFFF;
      }
      if (sum != checksum) continue;
      final order = _substructureOrders[personality % 24];
      final growthIndex = order.indexOf('G');
      final species = _u16(decrypted, growthIndex * 12);
      final attacksIndex = order.indexOf('A');
      final attacksOffset = attacksIndex * 12;
      final growthOffset = growthIndex * 12;
      final moves = <EmeraldMoveSlot>[];
      for (var moveIndex = 0; moveIndex < 4; moveIndex++) {
        final moveId = _u16(decrypted, attacksOffset + moveIndex * 2);
        final pp = decrypted[attacksOffset + 8 + moveIndex];
        final ppUps = (decrypted[growthIndex * 12 + 8] >> (moveIndex * 2)) & 3;
        if (moveId > 0) moves.add(EmeraldMoveSlot(moveId, pp, ppUps));
      }
      if (species > 0 && species <= 412 && level > 0 && level <= 100) {
        party.add(EmeraldPartyMember(
          species: species,
          level: level,
          nickname: _decodeNickname(block, offset + 8),
          personality: personality,
          otId: otId,
          heldItem: _u16(decrypted, growthOffset + 2),
          moves: moves,
        ));
      }
    }

    // Emerald stores saved flags in SaveBlock1.flags at 0x1270. Badge flag IDs
    // 0x867..0x86E are bits in that bitfield.
    var badges = 0;
    for (var flag = 0x867; flag <= 0x86E; flag++) {
      if ((block[0x1270 + (flag >> 3)] & (1 << (flag & 7))) != 0) badges++;
    }
    final trainer = slots.first.trainer;
    final trainerBlock = trainer;
    final encryptionKey = trainerBlock == null ? 0 : _u32(trainerBlock, 0xAC);
    final inventory = <EmeraldBagItem>[];
    const pockets = <(int, int, String)>[
      (0x560, 30, 'Items'),
      (0x5D8, 30, 'Key items'),
      (0x650, 16, 'Poké Balls'),
      (0x690, 64, 'TMs & HMs'),
      (0x790, 46, 'Berries')
    ];
    for (final (pocketOffset, capacity, pocket) in pockets) {
      for (var slot = 0; slot < capacity; slot++) {
        final slotOffset = pocketOffset + slot * 4;
        final itemId = _u16(block, slotOffset);
        final quantity = (_u16(block, slotOffset + 2) ^ encryptionKey) & 0xFFFF;
        if (itemId > 0 && quantity > 0) {
          inventory.add(EmeraldBagItem(itemId, quantity, pocket));
        }
      }
    }
    return EmeraldSaveSummary(
      party: party,
      badges: badges,
      trainerName: trainer == null ? '' : _decodeNickname(trainer, 0),
      isFemale: trainer != null && trainer[8] == 1,
      inventory: inventory,
      money: _u32(block, 0x490) ^ encryptionKey,
    );
  }

  static List<int> _physicalForId(Uint8List bytes, int slot, int id) => [
        for (var physical = slot * 14; physical < slot * 14 + 14; physical++)
          if (_u16(bytes, physical * _sectorSize + 0xFF4) == id &&
              _u32(bytes, physical * _sectorSize + 0xFF8) == _sectorSignature)
            physical,
      ];

  static Uint8List? _latestValidSector(
      Uint8List bytes, List<int> physical, int id,
      {int? size}) {
    int? best;
    var bestCounter = -1;
    for (final sector in physical) {
      final start = sector * _sectorSize;
      if (_u32(bytes, start + 0xFF8) != _sectorSignature) continue;
      final dataSize = size ?? _saveBlock1Sizes[id - 1];
      final data = Uint8List.sublistView(bytes, start, start + dataSize);
      if (_checksum(data) != _u16(bytes, start + 0xFF6)) continue;
      final counter = _u32(bytes, start + 0xFFC);
      if (counter > bestCounter) {
        bestCounter = counter;
        best = sector;
      }
    }
    if (best == null) return null;
    final start = best * _sectorSize;
    return Uint8List.sublistView(
        bytes, start, start + (size ?? _saveBlock1Sizes[id - 1]));
  }

  static int _checksum(Uint8List bytes) {
    var sum = 0;
    for (var offset = 0; offset + 4 <= bytes.length; offset += 4) {
      sum = (sum + _u32(bytes, offset)) & 0xFFFFFFFF;
    }
    return ((sum >> 16) + sum) & 0xFFFF;
  }

  static String _decodeNickname(List<int> bytes, int offset) {
    final result = StringBuffer();
    for (var index = 0; index < 10; index++) {
      final value = bytes[offset + index];
      if (value == 0xFF) break;
      if (value == 0) {
        result.write(' ');
      } else if (value >= 0xBB && value <= 0xD4) {
        result.writeCharCode(0x41 + value - 0xBB);
      } else if (value >= 0xD5 && value <= 0xEE) {
        result.writeCharCode(0x61 + value - 0xD5);
      } else if (value >= 0xA1 && value <= 0xAA) {
        result.writeCharCode(0x30 + value - 0xA1);
      } else {
        const symbols = <int, String>{
          0x1B: 'Ä',
          0x1C: 'Ö',
          0x1D: 'Ü',
          0x1E: 'ä',
          0x1F: 'ö',
          0x20: 'ü',
          0x2E: '!',
          0x2F: '?',
          0x34: ',',
          0x35: '.',
          0x36: '…',
          0xAB: ':',
          0xAC: 'Ä',
          0xAD: 'Ö',
          0xAE: 'Ü',
          0xB0: 'ä',
          0xB1: 'ö',
          0xB2: 'ü',
          0xB3: '♂',
          0xB4: '♀',
          0xB5: '\$',
          0xB6: '×',
          0xB7: '.',
          0xB8: '/',
          0xB9: '…',
        };
        result.write(symbols[value] ?? '');
      }
    }
    return result.toString().trim();
  }

  static int _u16(List<int> bytes, int offset) =>
      bytes[offset] | (bytes[offset + 1] << 8);

  static int _u32(List<int> bytes, int offset) =>
      bytes[offset] |
      (bytes[offset + 1] << 8) |
      (bytes[offset + 2] << 16) |
      (bytes[offset + 3] << 24);

  static void _putU32(Uint8List bytes, int offset, int value) {
    bytes[offset] = value & 0xFF;
    bytes[offset + 1] = (value >> 8) & 0xFF;
    bytes[offset + 2] = (value >> 16) & 0xFF;
    bytes[offset + 3] = (value >> 24) & 0xFF;
  }
}
