import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';

import '../fixtures/move_text.dart';

// Le due tabelle vengono da un modello in Python che non usa il codice: le
// esecuzioni valide di uno scramble sono tutte le sequenze di quarti di giro
// che si ottengono scrivendo ogni mezzo giro come due quarti uguali (orari o
// antiorari) e scambiando quanto si vuole due quarti di giro adiacenti su facce
// opposte. Per ogni prefisso di una esecuzione valida la tabella dice i quarti
// di giro già eseguiti, quali dei 12 possibili la guida deve accettare dopo e
// se lo scramble è completo.

/// Scramble `R2 L' U F2`: un gruppo di due facce opposte con un mezzo giro, poi
/// due mosse su assi diversi, la seconda un mezzo giro.
const _tableOne = <(String, String, bool)>[
  ("", "R R' L'", false),
  ("L'", "R R'", false),
  ("R", "R L'", false),
  ("R'", "R' L'", false),
  ("L' R", "R", false),
  ("L' R'", "R'", false),
  ("R L'", "R", false),
  ("R R", "L'", false),
  ("R' L'", "R'", false),
  ("R' R'", "L'", false),
  ("L' R R", "U", false),
  ("L' R' R'", "U", false),
  ("R L' R", "U", false),
  ("R R L'", "U", false),
  ("R' L' R'", "U", false),
  ("R' R' L'", "U", false),
  ("L' R R U", "F F'", false),
  ("L' R' R' U", "F F'", false),
  ("R L' R U", "F F'", false),
  ("R R L' U", "F F'", false),
  ("R' L' R' U", "F F'", false),
  ("R' R' L' U", "F F'", false),
  ("L' R R U F", "F", false),
  ("L' R R U F'", "F'", false),
  ("L' R' R' U F", "F", false),
  ("L' R' R' U F'", "F'", false),
  ("R L' R U F", "F", false),
  ("R L' R U F'", "F'", false),
  ("R R L' U F", "F", false),
  ("R R L' U F'", "F'", false),
  ("R' L' R' U F", "F", false),
  ("R' L' R' U F'", "F'", false),
  ("R' R' L' U F", "F", false),
  ("R' R' L' U F'", "F'", false),
  ("L' R R U F F", "", true),
  ("L' R R U F' F'", "", true),
  ("L' R' R' U F F", "", true),
  ("L' R' R' U F' F'", "", true),
  ("R L' R U F F", "", true),
  ("R L' R U F' F'", "", true),
  ("R R L' U F F", "", true),
  ("R R L' U F' F'", "", true),
  ("R' L' R' U F F", "", true),
  ("R' L' R' U F' F'", "", true),
  ("R' R' L' U F F", "", true),
  ("R' R' L' U F' F'", "", true),
];

/// Scramble `F' B2 R U'`: lo stesso gruppo con le facce F e B, il mezzo giro
/// sulla seconda.
const _tableTwo = <(String, String, bool)>[
  ("", "F' B B'", false),
  ("B", "F' B", false),
  ("B'", "F' B'", false),
  ("F'", "B B'", false),
  ("B B", "F'", false),
  ("B F'", "B", false),
  ("B' B'", "F'", false),
  ("B' F'", "B'", false),
  ("F' B", "B", false),
  ("F' B'", "B'", false),
  ("B B F'", "R", false),
  ("B F' B", "R", false),
  ("B' B' F'", "R", false),
  ("B' F' B'", "R", false),
  ("F' B B", "R", false),
  ("F' B' B'", "R", false),
  ("B B F' R", "U'", false),
  ("B F' B R", "U'", false),
  ("B' B' F' R", "U'", false),
  ("B' F' B' R", "U'", false),
  ("F' B B R", "U'", false),
  ("F' B' B' R", "U'", false),
  ("B B F' R U'", "", true),
  ("B F' B R U'", "", true),
  ("B' B' F' R U'", "", true),
  ("B' F' B' R U'", "", true),
  ("F' B B R U'", "", true),
  ("F' B' B' R U'", "", true),
];

/// I 12 quarti di giro che il cubo può comunicare.
final _quarters = [
  for (final face in Face.values) ...[face.letter, "${face.letter}'"],
];

/// Esegue [notation] sulla guida; fallisce se una mossa non è accettata.
ScrambleGuide _run(ScrambleGuide guide, String notation) {
  var current = guide;
  for (final move in readMoves(notation)) {
    final next = current.accept(move);
    expect(next, isNotNull, reason: 'dopo "$current", la mossa $move');
    current = next!;
  }
  return current;
}

/// Controlla una tabella: per ogni prefisso, che sia accettato per intero, che
/// la guida sia completa solo dove la tabella lo dice e che accetti
/// esattamente le mosse elencate.
void _checkTable(String scramble, List<(String, String, bool)> table) {
  for (final (prefix, allowed, complete) in table) {
    final guide = _run(ScrambleGuide(readMoves(scramble)), prefix);
    expect(guide.isComplete, complete, reason: 'dopo "$prefix"');
    final accepted = allowed.isEmpty ? <String>[] : allowed.split(' ');
    for (final quarter in _quarters) {
      final move = readMoves(quarter).single;
      expect(
        guide.accept(move) != null,
        accepted.contains(quarter),
        reason: 'dopo "$prefix", la mossa $quarter',
      );
    }
  }
}

/// Uno scramble casuale senza la stessa faccia due volte sullo stesso asse di
/// fila, come quelli di ScrambleService.
List<Move> _randomScramble(Random random, int length) {
  final moves = <Move>[];
  while (moves.length < length) {
    final face = Face.values[random.nextInt(6)];
    final turn = Turn.values[random.nextInt(3)];
    var repeated = false;
    for (var i = moves.length - 1; i >= 0; i--) {
      final other = moves[i].face;
      if (other != face && other != face.opposite) {
        break;
      }
      if (other == face) {
        repeated = true;
      }
    }
    if (!repeated) {
      moves.add(Move(face, turn));
    }
  }
  return moves;
}

/// Una esecuzione valida di [scramble] scelta a caso: ogni mezzo giro è
/// scritto come due quarti uguali, nel verso scelto a caso, e poi si scambiano
/// a caso quarti di giro adiacenti su facce opposte.
List<Move> _randomExecution(Random random, List<Move> scramble) {
  final quarters = <Move>[];
  for (final move in scramble) {
    switch (move.turn) {
      case Turn.half:
        final turn = random.nextBool() ? Turn.clockwise : Turn.counterclockwise;
        quarters
          ..add(Move(move.face, turn))
          ..add(Move(move.face, turn));
      case Turn.clockwise || Turn.counterclockwise:
        quarters.add(move);
    }
  }
  for (var round = 0; round < quarters.length * 4; round++) {
    final i = random.nextInt(max(1, quarters.length - 1));
    if (i + 1 < quarters.length &&
        quarters[i].face.opposite == quarters[i + 1].face) {
      final swap = quarters[i];
      quarters[i] = quarters[i + 1];
      quarters[i + 1] = swap;
    }
  }
  return quarters;
}

void main() {
  group('ScrambleGuide: inizio', () {
    test("all'inizio nessuna mossa è eseguita", () {
      final guide = ScrambleGuide(readMoves("R U' F2"));

      expect(guide.moves, readMoves("R U' F2"));
      expect(guide.isComplete, isFalse);
      expect(guide.currentIndex, 0);
      expect(guide.doneCount, 0);
      for (var i = 0; i < 3; i++) {
        expect(guide.statusOf(i), ScrambleMoveStatus.pending);
      }
    });

    test('uno scramble vuoto è completo subito e non accetta mosse', () {
      final guide = ScrambleGuide(const []);

      expect(guide.isComplete, isTrue);
      expect(guide.currentIndex, 0);
      expect(guide.accept(readMoves('R').single), isNull);
    });

    test('le mosse della guida non si possono modificare', () {
      final guide = ScrambleGuide(readMoves('R U'));

      final extra = readMoves('F').single;

      expect(() => guide.moves.add(extra), throwsUnsupportedError);
    });
  });

  group('ScrambleGuide: mosse singole', () {
    test("le mosse giuste, nell'ordine, completano lo scramble", () {
      var guide = ScrambleGuide(readMoves("R U' F"));

      guide = _run(guide, 'R');
      expect(guide.currentIndex, 1);
      expect(guide.statusOf(0), ScrambleMoveStatus.done);
      expect(guide.isComplete, isFalse);

      guide = _run(guide, "U'");
      expect(guide.currentIndex, 2);

      guide = _run(guide, 'F');
      expect(guide.isComplete, isTrue);
      expect(guide.currentIndex, 3);
      expect(guide.doneCount, 3);
    });

    test('una mossa nel verso sbagliato è sbagliata', () {
      final guide = ScrambleGuide(readMoves('R U'));

      expect(guide.accept(readMoves("R'").single), isNull);
    });

    test("una mossa su un'altra faccia è sbagliata", () {
      final guide = ScrambleGuide(readMoves('R U'));

      expect(guide.accept(readMoves('U').single), isNull);
      expect(guide.accept(readMoves('L').single), isNull);
    });

    test('una mossa già eseguita non si ripete', () {
      final guide = _run(ScrambleGuide(readMoves('R U')), 'R');

      expect(guide.accept(readMoves('R').single), isNull);
    });

    test('a scramble completo ogni mossa è sbagliata', () {
      final guide = _run(ScrambleGuide(readMoves('R U')), 'R U');

      expect(guide.isComplete, isTrue);
      expect(guide.accept(readMoves('F').single), isNull);
      expect(guide.accept(readMoves("U'").single), isNull);
    });

    test('accept non cambia la guida di partenza', () {
      final start = ScrambleGuide(readMoves('R U'));

      final next = start.accept(readMoves('R').single);

      expect(next, isNotNull);
      expect(start.currentIndex, 0);
      expect(start.doneCount, 0);
      expect(next!.currentIndex, 1);
    });
  });

  group('ScrambleGuide: mezzi giri', () {
    test('si accetta come due quarti di giro orari', () {
      final guide = _run(ScrambleGuide(readMoves('R2 U')), 'R R');

      expect(guide.statusOf(0), ScrambleMoveStatus.done);
      expect(guide.currentIndex, 1);
    });

    test('si accetta come due quarti di giro antiorari', () {
      final guide = _run(ScrambleGuide(readMoves('R2 U')), "R' R'");

      expect(guide.statusOf(0), ScrambleMoveStatus.done);
      expect(guide.currentIndex, 1);
    });

    test('un quarto orario e uno antiorario non lo compiono', () {
      final guide = _run(ScrambleGuide(readMoves('R2 U')), 'R');

      expect(guide.accept(readMoves("R'").single), isNull);
    });

    test("dopo un quarto di giro è parziale e l'indicatore non avanza", () {
      final guide = _run(ScrambleGuide(readMoves('R2 U')), 'R');

      expect(guide.statusOf(0), ScrambleMoveStatus.partial);
      expect(guide.currentIndex, 0);
      expect(guide.doneCount, 0);
    });

    test('un terzo quarto di giro è sbagliato', () {
      final guide = _run(ScrambleGuide(readMoves('R2 U')), 'R R');

      expect(guide.accept(readMoves('R').single), isNull);
    });

    test('un mezzo giro dato in un colpo si accetta', () {
      final guide = _run(ScrambleGuide(readMoves('R2 U')), 'R2');

      expect(guide.statusOf(0), ScrambleMoveStatus.done);
    });

    test('un mezzo giro in un colpo non vale dopo un quarto di giro', () {
      final guide = _run(ScrambleGuide(readMoves('R2 U')), 'R');

      expect(guide.accept(readMoves('R2').single), isNull);
    });

    test('un mezzo giro in un colpo non vale per una mossa singola', () {
      final guide = ScrambleGuide(readMoves('R U'));

      expect(guide.accept(readMoves('R2').single), isNull);
    });
  });

  group('ScrambleGuide: facce opposte', () {
    test('due mosse su facce opposte si accettano in entrambi gli ordini', () {
      final rl = _run(ScrambleGuide(readMoves("R L' U")), "R L'");
      final lr = _run(ScrambleGuide(readMoves("R L' U")), "L' R");

      expect(rl.currentIndex, 2);
      expect(lr.currentIndex, 2);
      expect(rl.doneCount, 2);
      expect(lr.doneCount, 2);
    });

    test("eseguita per prima la seconda, l'indicatore resta sulla prima", () {
      final guide = _run(ScrambleGuide(readMoves("R L' U")), "L'");

      expect(guide.statusOf(0), ScrambleMoveStatus.pending);
      expect(guide.statusOf(1), ScrambleMoveStatus.done);
      expect(guide.currentIndex, 0);
      expect(guide.doneCount, 1);
    });

    test('i quarti di giro di due mezzi giri opposti si alternano', () {
      final guide = _run(ScrambleGuide(readMoves('R2 L2 U')), "R L' L' R U");

      expect(guide.statusOf(0), ScrambleMoveStatus.done);
      expect(guide.statusOf(1), ScrambleMoveStatus.done);
      expect(guide.isComplete, isTrue);
    });

    test('la mossa del gruppo seguente non può cominciare prima', () {
      final start = ScrambleGuide(readMoves('R L U'));
      final afterR = _run(start, 'R');

      expect(start.accept(readMoves('U').single), isNull);
      expect(afterR.accept(readMoves('U').single), isNull);
      expect(_run(start, 'R L').accept(readMoves('U').single), isNotNull);
    });

    test('con la stessa faccia due volte nel gruppo si procede in ordine', () {
      final guide = ScrambleGuide(readMoves("R L R'"));

      expect(guide.accept(readMoves("R'").single), isNull);
      final done = _run(guide, "R L R'");
      expect(done.isComplete, isTrue);
    });

    test('toString mostra lo scramble e i progressi', () {
      final guide = _run(ScrambleGuide(readMoves("R U' F2")), 'R');

      expect(guide.toString(), "ScrambleGuide(R U' F2, 1/3)");
    });
  });

  group('ScrambleGuide: tabelle del modello in Python', () {
    test("scramble R2 L' U F2: prefissi e mosse accettate", () {
      _checkTable("R2 L' U F2", _tableOne);
    });

    test("scramble F' B2 R U': prefissi e mosse accettate", () {
      _checkTable("F' B2 R U'", _tableTwo);
    });
  });

  group('ScrambleGuide: scramble casuali', () {
    test('ogni esecuzione valida è accettata e completa lo scramble', () {
      final random = Random(59);
      for (var n = 0; n < 300; n++) {
        final scramble = _randomScramble(random, 1 + random.nextInt(20));
        for (var k = 0; k < 3; k++) {
          var guide = ScrambleGuide(scramble);
          for (final move in _randomExecution(random, scramble)) {
            final next = guide.accept(move);
            expect(next, isNotNull, reason: 'scramble $scramble, mossa $move');
            guide = next!;
          }
          expect(guide.isComplete, isTrue, reason: 'scramble $scramble');
          expect(guide.doneCount, scramble.length);
        }
      }
    });
  });
}
