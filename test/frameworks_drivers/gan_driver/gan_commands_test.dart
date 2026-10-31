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

  group('buildGanGen4HistoryCommand', () {
    Uint8List history(int newestSerial, int count) {
      return buildGanGen4HistoryCommand(
        newestSerial: newestSerial,
        count: count,
      );
    }

    // I primi tre esempi sono stati provati su un GAN i4 (card #35).
    test('4 mosse fino alla 163 sono D1 04 A3 00 04 00', () {
      expect(history(163, 4), _padded([0xD1, 0x04, 0xA3, 0x00, 0x04, 0x00]));
    });

    test('16 mosse fino alla 163 sono D1 04 A3 00 10 00', () {
      expect(history(163, 16), _padded([0xD1, 0x04, 0xA3, 0x00, 0x10, 0x00]));
    });

    test('con ultima mossa pari parte dalla successiva', () {
      expect(history(164, 5), _padded([0xD1, 0x04, 0xA5, 0x00, 0x06, 0x00]));
    });

    test('un numero dispari di mosse sale al pari successivo', () {
      expect(history(163, 5), _padded([0xD1, 0x04, 0xA3, 0x00, 0x06, 0x00]));
      expect(history(254, 2), _padded([0xD1, 0x04, 0xFF, 0x00, 0x04, 0x00]));
    });

    test('non chiede mosse prima dello 0', () {
      expect(history(0, 1), _padded([0xD1, 0x04, 0x01, 0x00, 0x02, 0x00]));
      expect(history(1, 3), _padded([0xD1, 0x04, 0x01, 0x00, 0x02, 0x00]));
    });

    test('ogni richiesta valida parte da un numero dispari', () {
      for (var serial = 0; serial <= 255; serial++) {
        for (var count = 1; count <= ganMaxHistoryRequest; count++) {
          final bytes = history(serial, count);
          final context = 'serie $serial, mosse $count';
          expect(bytes, hasLength(20), reason: context);
          expect(bytes.sublist(0, 2), [0xD1, 0x04], reason: context);
          expect(bytes[2].isOdd, isTrue, reason: context);
          expect(bytes[4].isEven, isTrue, reason: context);
          expect(bytes[4], inInclusiveRange(2, 24), reason: context);
          expect(bytes[4], lessThanOrEqualTo(bytes[2] + 1), reason: context);
          // La risposta contiene sempre le mosse chieste, senza numeri
          // sbagliati: se non passa per lo 0 la più vecchia è nell'intervallo.
          final oldest = bytes[2] - bytes[4] + 1;
          if (serial - count + 1 >= 0) {
            expect(oldest, lessThanOrEqualTo(serial - count + 1));
          }
        }
      }
    });

    test('un numero di serie fuori da 0-255 lancia RangeError', () {
      expect(() => history(-1, 4), throwsRangeError);
      expect(() => history(256, 4), throwsRangeError);
    });

    test('un numero di mosse fuori da 1-22 lancia RangeError', () {
      expect(() => history(163, 0), throwsRangeError);
      expect(() => history(163, ganMaxHistoryRequest + 1), throwsRangeError);
    });
  });
}
