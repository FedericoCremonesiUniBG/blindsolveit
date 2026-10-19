import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_events.dart';
import 'package:blindsolveit/frameworks_drivers/ui/move_log.dart';

// Facce nell'ordine del protocollo: 0 U, 1 R, 2 F, 3 D, 4 L, 5 B.
const _r = 1;
const _l = 4;

GanMoveEvent _move(int face, int direction, int time, {int serial = 0}) =>
    GanMoveEvent(
      serial: serial,
      face: face,
      direction: direction,
      cubeTimestamp: time,
    );

void main() {
  group('MoveLog', () {
    test('un registro nuovo è vuoto', () {
      expect(MoveLog().entries, isEmpty);
    });

    test('la prima mossa è la notifica 1 e non ha intervallo', () {
      final log = MoveLog()..addMessage([_move(_r, 0, 1000, serial: 10)]);

      final entry = log.entries.single;
      expect(entry.move, 'R');
      expect(entry.serial, 10);
      expect(entry.cubeTimestamp, 1000);
      expect(entry.message, 1);
      expect(entry.delta, isNull);
    });

    test('due mosse nella stessa notifica hanno lo stesso numero', () {
      final log = MoveLog()
        ..addMessage([_move(_r, 0, 5000), _move(_l, 1, 5004)]);

      expect(log.entries.map((e) => e.move), ['R', "L'"]);
      expect(log.entries.map((e) => e.message), [1, 1]);
      expect(log.entries.map((e) => e.delta), [null, 4]);
    });

    test('notifiche diverse hanno numeri diversi', () {
      final log = MoveLog()
        ..addMessage([_move(_r, 0, 1000)])
        ..addMessage([_move(_l, 1, 1010)]);

      expect(log.entries.map((e) => e.message), [1, 2]);
      expect(log.entries.last.delta, 10);
    });

    test('una notifica senza mosse non viene contata', () {
      final log = MoveLog()
        ..addMessage([])
        ..addMessage([_move(_r, 0, 1000)]);

      expect(log.entries.single.message, 1);
    });

    test('dopo azzera la numerazione riparte da 1', () {
      final log = MoveLog()
        ..addMessage([_move(_r, 0, 1000)])
        ..clear();
      expect(log.entries, isEmpty);

      log.addMessage([_move(_l, 1, 9000)]);

      final entry = log.entries.single;
      expect((entry.message, entry.delta), (1, null));
    });

    test('una riga di nota ricorda quante mosse la precedono', () {
      final log = MoveLog()
        ..addNote('prima')
        ..addMessage([_move(_r, 0, 1000)])
        ..addNote('dopo');

      expect(log.notes.map((n) => (n.moves, n.text)), [
        (0, 'prima'),
        (1, 'dopo'),
      ]);
    });

    test('la stessa riga ripetuta di fila è contata, non duplicata', () {
      final log = MoveLog()
        ..addNote('Stato A')
        ..addNote('Stato A')
        ..addNote('Stato A');

      final note = log.notes.single;
      expect((note.text, note.count), ('Stato A', 3));
    });

    test('una mossa in mezzo interrompe il conteggio', () {
      final log = MoveLog()
        ..addNote('Stato A')
        ..addMessage([_move(_r, 0, 1000)])
        ..addNote('Stato A');

      expect(log.notes.map((n) => n.count), [1, 1]);
    });

    test('un altro testo in mezzo interrompe il conteggio', () {
      final log = MoveLog()
        ..addNote('Stato A')
        ..addNote('Batteria: 100%')
        ..addNote('Stato A');

      expect(log.notes.map((n) => n.text), [
        'Stato A',
        'Batteria: 100%',
        'Stato A',
      ]);
      expect(log.notes.map((n) => n.count), [1, 1, 1]);
    });

    test('azzera cancella anche le righe di nota', () {
      final log = MoveLog()
        ..addNote('Stato A')
        ..clear();

      expect(log.notes, isEmpty);
    });
  });
}
