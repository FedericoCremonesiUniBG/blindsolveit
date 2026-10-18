import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_message_view.dart';

void main() {
  GanMessageView viewOf(List<int> bytes) =>
      GanMessageView(Uint8List.fromList(bytes));

  test('legge fino a 8 bit, anche se non allineati ai byte', () {
    final view = viewOf([0xAB, 0xCD]); // 1010 1011 1100 1101
    expect(view.getBitWord(0, 8), 0xAB);
    expect(view.getBitWord(4, 8), 0xBC);
    expect(view.getBitWord(3, 3), 2);
  });

  test('legge 16 bit in big endian e little endian', () {
    final view = viewOf([0x12, 0x34]);
    expect(view.getBitWord(0, 16), 0x1234);
    expect(view.getBitWord(0, 16, littleEndian: true), 0x3412);
  });

  test('legge 32 bit in big endian e little endian', () {
    final view = viewOf([0xED, 0x45, 0x00, 0x00]);
    expect(view.getBitWord(0, 32, littleEndian: true), 17901);
    expect(view.getBitWord(0, 32), 0xED450000);
  });

  test('un valore a 32 bit con il bit più alto acceso resta positivo', () {
    final view = viewOf([0xFF, 0xFF, 0xFF, 0xFF]);
    expect(view.getBitWord(0, 32), 4294967295);
  });

  test('rifiuta le lunghezze non supportate', () {
    final view = viewOf([0x00, 0x00, 0x00, 0x00]);
    expect(() => view.getBitWord(0, 12), throwsArgumentError);
    expect(() => view.getBitWord(0, 24), throwsArgumentError);
  });
}
