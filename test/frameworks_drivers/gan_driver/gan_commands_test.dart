import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_commands.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_encrypter.dart';

import '../../fixtures/gan_i4_capture.dart';

/// Un messaggio di 20 byte: i [bytes] indicati, poi zeri.
Uint8List _padded(List<int> bytes) => Uint8List(20)..setAll(0, bytes);

void main() {
  group('buildGanGen4Command', () {
    final encrypter = GanEncrypter.forMac(GanI4Capture.load().mac);

    test('la richiesta dello stato è DD 04 00 ED seguito da zeri', () {
      expect(
        buildGanGen4Command(GanCommand.requestFacelets),
        _padded([0xDD, 0x04, 0x00, 0xED]),
      );
    });

    test('la richiesta della batteria è DD 04 00 EF seguito da zeri', () {
      expect(
        buildGanGen4Command(GanCommand.requestBattery),
        _padded([0xDD, 0x04, 0x00, 0xEF]),
      );
    });

    test('il reset è D2 0D 05 39 77 00 00 01 23 45 67 89 AB e zeri', () {
      expect(
        buildGanGen4Command(GanCommand.requestReset),
        _padded([
          0xD2,
          0x0D,
          0x05,
          0x39,
          0x77,
          0x00,
          0x00,
          0x01,
          0x23,
          0x45,
          0x67,
          0x89,
          0xAB,
          0x00,
          0x00,
          0x00,
        ]),
      );
    });

    test('ogni comando è lungo 20 byte', () {
      for (final command in GanCommand.values) {
        expect(buildGanGen4Command(command), hasLength(20));
      }
    });

    test('ogni chiamata restituisce un messaggio nuovo', () {
      final first = buildGanGen4Command(GanCommand.requestFacelets);
      first[0] = 0xFF;

      expect(buildGanGen4Command(GanCommand.requestFacelets).first, 0xDD);
    });

    test('lo stato cifrato è quello inviato nella registrazione', () {
      expect(
        encrypter.encrypt(buildGanGen4Command(GanCommand.requestFacelets)),
        hexToBytes('DB22802E439E31CD0A399F5D0B56FB4654A23EA7'),
      );
    });

    test('la batteria cifrata è quella calcolata in modo indipendente', () {
      expect(
        encrypter.encrypt(buildGanGen4Command(GanCommand.requestBattery)),
        hexToBytes('75A75BBED689CAD275B4002DDC31703B57893DCB'),
      );
    });
  });
}
