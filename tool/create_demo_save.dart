import 'dart:io';
import 'dart:typed_data';

import '../lib/emerald_save_parser.dart';

const sectorSize = 4096;
const sectorDataSize = 3968;
const signature = 0x08012025;
const block1Sizes = [3968, 3968, 3968, 3848];

void main() {
  final save = Uint8List(sectorSize * 32);
  final block1 = Uint8List(0x3D88);
  final block2 = Uint8List(0xF2C);

  _writeGameText(block2, 0, 'TRISTAN', 8);
  block2[8] = 0; // Male player character.
  _write16(block1, 0x234, 6);
  final party = [
    (277, 'SCEPTILE', 46),
    (301, 'SWELLOW', 38),
    (307, 'GARDEVOIR', 41),
    (297, 'LUDICOLO', 39),
    (335, 'MANECTRIC', 42),
    (398, 'SALAMENCE', 50),
  ];
  for (var index = 0; index < party.length; index++) {
    final (species, nickname, level) = party[index];
    _writePokemon(block1, 0x238 + index * 100, species, nickname, level);
  }

  // Retail Emerald badge flags: 0x867..0x86E in SaveBlock1.flags.
  for (var flag = 0x867; flag <= 0x86E; flag++) {
    block1[0x1270 + (flag >> 3)] |= 1 << (flag & 7);
  }

  for (var slot = 0; slot < 2; slot++) {
    var blockOffset = 0;
    for (var id = 0; id < 14; id++) {
      final start = (slot * 14 + id) * sectorSize;
      final size = id == 0
          ? block2.length
          : id <= 4
              ? block1Sizes[id - 1]
              : sectorDataSize;
      final data = Uint8List(size);
      if (id == 0) {
        data.setRange(0, block2.length, block2);
      } else if (id <= 4) {
        data.setRange(0, size, block1, blockOffset);
        blockOffset += size;
      }
      save.setRange(start, start + size, data);
      _write16(save, start + 0xFF4, id);
      _write16(save, start + 0xFF6, _checksum(data));
      _write32(save, start + 0xFF8, signature);
      _write32(save, start + 0xFFC, slot * 14 + id);
    }
  }

  final output = File('assets/demo/PokemonEasyRandomize-Demo.sav');
  output.parent.createSync(recursive: true);
  output.writeAsBytesSync(save, flush: true);
  final summary = EmeraldSaveParser.parse(save);
  if (summary == null || summary.party.length != 6 || summary.badges != 8) {
    throw StateError('Generated demo save did not pass the app parser.');
  }
  stdout.writeln('Created ${output.path} (${save.length} bytes).');
  stdout.writeln(
      'Parser check: ${summary.trainerName}, ${summary.party.length} Pokémon, ${summary.badges}/8 badges.');
}

void _writePokemon(
    Uint8List block, int offset, int species, String nickname, int level) {
  const personality = 0x13572468;
  const trainerId = 0x24681357;
  _write32(block, offset, personality);
  _write32(block, offset + 4, trainerId);
  _writeGameText(block, offset + 8, nickname, 10);
  block[offset + 18] = 2; // English save text.
  block[offset + 19] = 0;

  final decrypted = Uint8List(48);
  // Growth is substructure 0 for PID 0x13572468 (% 24 == 16?); use the
  // matching order table to locate it before storing the species id.
  const orders = [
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
  final growthOffset = orders[personality % 24].indexOf('G') * 12;
  _write16(decrypted, growthOffset, species);
  _write32(decrypted, growthOffset + 4, 125000);
  var checksum = 0;
  for (var index = 0; index < decrypted.length; index += 2) {
    checksum = (checksum + _read16(decrypted, index)) & 0xFFFF;
  }
  _write16(block, offset + 28, checksum);
  final key = personality ^ trainerId;
  for (var word = 0; word < 12; word++) {
    _write32(block, offset + 32 + word * 4, _read32(decrypted, word * 4) ^ key);
  }
  block[offset + 84] = level;
  _write16(block, offset + 86, 100 + level * 2);
  _write16(block, offset + 88, 100 + level * 2);
}

void _writeGameText(Uint8List bytes, int offset, String value, int length) {
  for (var index = 0; index < length; index++) {
    if (index >= value.length) {
      bytes[offset + index] = 0xFF;
    } else {
      bytes[offset + index] = 0xBB + value.codeUnitAt(index) - 0x41;
    }
  }
}

int _checksum(Uint8List bytes) {
  var sum = 0;
  for (var offset = 0; offset + 4 <= bytes.length; offset += 4) {
    sum = (sum + _read32(bytes, offset)) & 0xFFFFFFFF;
  }
  return ((sum >> 16) + sum) & 0xFFFF;
}

int _read16(List<int> bytes, int offset) =>
    bytes[offset] | (bytes[offset + 1] << 8);

int _read32(List<int> bytes, int offset) =>
    bytes[offset] |
    (bytes[offset + 1] << 8) |
    (bytes[offset + 2] << 16) |
    (bytes[offset + 3] << 24);

void _write16(Uint8List bytes, int offset, int value) {
  bytes[offset] = value & 0xFF;
  bytes[offset + 1] = (value >> 8) & 0xFF;
}

void _write32(Uint8List bytes, int offset, int value) {
  bytes[offset] = value & 0xFF;
  bytes[offset + 1] = (value >> 8) & 0xFF;
  bytes[offset + 2] = (value >> 16) & 0xFF;
  bytes[offset + 3] = (value >> 24) & 0xFF;
}
