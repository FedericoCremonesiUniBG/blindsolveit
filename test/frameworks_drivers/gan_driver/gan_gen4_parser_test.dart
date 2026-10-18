import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_encrypter.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_gen4_parser.dart';

import '../../fixtures/gan_i4_capture.dart';

void main() {
  final capture = GanI4Capture.load();
  final encrypter = GanEncrypter.forMac(capture.mac);
  final events = capture.notifications
      .expand((packet) => parseGanGen4Message(encrypter.decrypt(packet)))
      .toList();

  test('estrae le mosse della registrazione', () {
    final moves = events.whereType<GanMoveEvent>().toList();
    expect(moves, hasLength(capture.moves.length));
    for (var i = 0; i < moves.length; i++) {
      expect(moves[i].move, capture.moves[i].move);
      expect(moves[i].face, capture.moves[i].face);
      expect(moves[i].direction, capture.moves[i].direction);
      expect(moves[i].cubeTimestamp, capture.moves[i].cubeTimestamp);
    }
  });

  test('i numeri di serie delle mosse sono consecutivi', () {
    final moves = events.whereType<GanMoveEvent>().toList();
    for (var i = 1; i < moves.length; i++) {
      expect((moves[i].serial - moves[i - 1].serial) & 0xFF, 1);
    }
  });

  test('estrae gli stati del cubo', () {
    final states = events.whereType<GanFaceletsEvent>().toList();
    // Il primo stato è arrivato prima che la libreria originale si mettesse in
    // ascolto, per questo manca tra quelli registrati.
    expect(states, hasLength(capture.facelets.length + 1));
    expect(states.skip(1).map((s) => s.facelets).toList(), capture.facelets);
  });

  test('estrae il livello della batteria', () {
    final battery = events.whereType<GanBatteryEvent>().single;
    expect(battery.level, capture.batteryLevel);
  });

  test('ignora il messaggio del giroscopio', () {
    final gyro = encrypter.decrypt(capture.notifications.first);
    expect(parseGanGen4Message(gyro), isEmpty);
  });

  test('ignora i messaggi di tipo sconosciuto', () {
    expect(parseGanGen4Message(Uint8List(20)), isEmpty);
  });

  test('estrae più mosse da un solo messaggio', () {
    // Le prime due mosse della registrazione, unite in un messaggio da 20 byte.
    final message = hexToBytes(
      '0107ED450000060020'
      '010799460000070002'
      '0000',
    );
    final moves = parseGanGen4Message(message).whereType<GanMoveEvent>();
    expect(moves.map((m) => m.move).toList(), ['R', 'U']);
    expect(moves.map((m) => m.serial).toList(), [6, 7]);
  });

  test('scarta una mossa con codice di faccia sconosciuto', () {
    final message = hexToBytes('0107ED450000060000${'00' * 11}');
    expect(parseGanGen4Message(message), isEmpty);
  });
}
