import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_encrypter.dart';

import '../../fixtures/gan_i4_capture.dart';

void main() {
  final capture = GanI4Capture.load();
  final encrypter = GanEncrypter.forMac(capture.mac);

  test('decifra il primo pacchetto registrato', () {
    expect(
      encrypter.decrypt(capture.notifications.first),
      hexToBytes('EC0A7B7BA093870F84E20000000000000000C961'),
    );
  });

  test('i pacchetti decifrati contengono un messaggio di mossa per mossa', () {
    final moveMessages = capture.notifications
        .map(encrypter.decrypt)
        .where((message) => message[0] == 0x01);
    expect(moveMessages, hasLength(capture.moves.length));
  });

  test('cifrare un pacchetto decifrato restituisce quello originale', () {
    for (final packet in capture.notifications) {
      expect(encrypter.encrypt(encrypter.decrypt(packet)), packet);
    }
  });

  test('cifra la richiesta dello stato come nella registrazione', () {
    final command = Uint8List(20)..setAll(0, [0xDD, 0x04, 0x00, 0xED]);
    expect(
      encrypter.encrypt(command),
      hexToBytes('DB22802E439E31CD0A399F5D0B56FB4654A23EA7'),
    );
  });

  test('rifiuta messaggi più corti di 16 byte', () {
    expect(() => encrypter.decrypt(Uint8List(10)), throwsArgumentError);
  });
}
