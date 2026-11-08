import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/paired_move.dart';
import 'package:blindsolveit/entities/written_move.dart';

import '../fixtures/move_text.dart';

/// Una mossa sola. Creata a tempo di esecuzione, così il confronto tra due
/// mosse non dipende dalle costanti condivise.
SingleMove _single(String notation, int timestamp) =>
    SingleMove(readMoves(notation).single, timestamp);

/// Una mossa dello strato centrale, con le due mosse del cubo in notazione.
CubeSliceMove _slice(Slice slice, Turn turn, String pair, int timestamp) {
  final moves = readMoves(pair);
  return CubeSliceMove(slice, turn, moves[0], moves[1], timestamp);
}

/// Il tipo di una mossa, letto con uno switch che deve essere esaustivo.
String _kind(PairedMove paired) => switch (paired) {
  SingleMove() => 'sola',
  CubeSliceMove() => 'strato centrale',
};

void main() {
  group('SingleMove', () {
    test('conserva la mossa e il suo istante', () {
      final single = _single("R'", 1200);

      expect(single.move, readMoves("R'").single);
      expect(single.timestamp, 1200);
    });

    test('le mosse da cui nasce sono la mossa stessa', () {
      expect(_single("R'", 1200).moves, readMoves("R'"));
    });

    test('due mosse uguali nello stesso istante sono uguali', () {
      expect(_single('U', 40), _single('U', 40));
      expect(_single('U', 40).hashCode, _single('U', 40).hashCode);
    });

    test("cambiando la mossa o l'istante le mosse sono diverse", () {
      expect(_single('U', 40), isNot(_single("U'", 40)));
      expect(_single('U', 40), isNot(_single('U', 41)));
    });

    test('si scrive con la mossa e il suo istante', () {
      expect(_single("R'", 1200).toString(), "SingleMove(R', 1200)");
    });
  });

  group('CubeSliceMove', () {
    test('conserva lo strato, il giro, le due mosse e il loro istante', () {
      final slice = _slice(Slice.middle, Turn.counterclockwise, "R' L", 90);

      expect(slice.slice, Slice.middle);
      expect(slice.turn, Turn.counterclockwise);
      expect(slice.first, readMoves("R'").single);
      expect(slice.second, readMoves('L').single);
      expect(slice.timestamp, 90);
    });

    test('le mosse da cui nasce sono le due mosse, in ordine di arrivo', () {
      final slice = _slice(Slice.equator, Turn.clockwise, "D' U", 5);

      expect(slice.moves, readMoves("D' U"));
    });

    test('si scrive in notazione', () {
      expect(_slice(Slice.middle, Turn.clockwise, "R L'", 0).notation, 'M');
      expect(
        _slice(Slice.middle, Turn.counterclockwise, "R' L", 0).notation,
        "M'",
      );
      expect(_slice(Slice.equator, Turn.clockwise, "U D'", 0).notation, 'E');
      expect(
        _slice(Slice.equator, Turn.counterclockwise, "U' D", 0).notation,
        "E'",
      );
      expect(_slice(Slice.standing, Turn.clockwise, "F' B", 0).notation, 'S');
      expect(
        _slice(Slice.standing, Turn.counterclockwise, "F B'", 0).notation,
        "S'",
      );
    });

    test('due mosse uguali sono uguali', () {
      final a = _slice(Slice.middle, Turn.clockwise, "R L'", 10);
      final b = _slice(Slice.middle, Turn.clockwise, "R L'", 10);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('cambiando un solo dato le mosse sono diverse', () {
      final base = _slice(Slice.middle, Turn.clockwise, "R L'", 10);
      final otherSlice = _slice(Slice.equator, Turn.clockwise, "R L'", 10);
      final otherTurn = _slice(Slice.middle, Turn.counterclockwise, "R L'", 10);
      final otherOrder = _slice(Slice.middle, Turn.clockwise, "L' R", 10);
      final otherTime = _slice(Slice.middle, Turn.clockwise, "R L'", 11);

      expect(base, isNot(otherSlice));
      expect(base, isNot(otherTurn));
      expect(base, isNot(otherOrder));
      expect(base, isNot(otherTime));
    });

    test('si scrive con la notazione e il suo istante', () {
      final slice = _slice(Slice.standing, Turn.counterclockwise, "F B'", 7);

      expect(slice.toString(), "CubeSliceMove(S', 7)");
    });
  });

  group('PairedMove', () {
    test('una mossa sola e una dello strato centrale sono diverse', () {
      final single = _single('R', 10);
      final slice = _slice(Slice.middle, Turn.clockwise, "R L'", 10);

      expect(single, isNot(slice));
      expect(slice, isNot(single));
    });

    test('il tipo si distingue con uno switch esaustivo', () {
      expect(_kind(_single('R', 10)), 'sola');
      expect(
        _kind(_slice(Slice.middle, Turn.clockwise, "R L'", 10)),
        'strato centrale',
      );
    });
  });
}
