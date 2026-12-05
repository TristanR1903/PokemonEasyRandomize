import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:pokemon_easy_randomize/emerald_save_parser.dart';

const _sectorSize = 4096;
const _signature = 0x08012025;
const _block1Sizes = [3968, 3968, 3968, 3848];

void main() {
  test('returns null when the input is shorter than a retail save', () {
    expect(EmeraldSaveParser.parse(Uint8List(_sectorSize * 28 - 1)), isNull);
  });

  test('decrypts the trainer money with the SaveBlock2 security key', () {
    const securityKey = 0x12345678;
    const money = 54321;
    final save = _makeSave(securityKey: securityKey, money: money);

    final summary = EmeraldSaveParser.parse(save);

    expect(summary, isNotNull);
    expect(summary!.money, money);
  });
}

Uint8List _makeSave({required int securityKey, required int money}) {
  final save = Uint8List(_sectorSize * 32);
  final block1 = Uint8List(0x3D88);
  final block2 = Uint8List(0xF2C);
  _write32(block2, 0xAC, securityKey);
  _write32(block1, 0x490, money ^ securityKey);

  var blockOffset = 0;
  for (var id = 0; id <= 4; id++) {
    final start = id * _sectorSize;
    final size = id == 0 ? block2.length : _block1Sizes[id - 1];
    final data = id == 0
        ? block2
        : Uint8List.sublistView(block1, blockOffset, blockOffset + size);
    if (id > 0) blockOffset += size;
    save.setRange(start, start + size, data);
    _write16(save, start + 0xFF4, id);
    _write16(save, start + 0xFF6, _checksum(data));
    _write32(save, start + 0xFF8, _signature);
    _write32(save, start + 0xFFC, id);
  }
  return save;
}

int _checksum(Uint8List bytes) {
  var sum = 0;
  for (var offset = 0; offset + 4 <= bytes.length; offset += 4) {
    sum = (sum + _read32(bytes, offset)) & 0xFFFFFFFF;
  }
  return ((sum >> 16) + sum) & 0xFFFF;
}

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
