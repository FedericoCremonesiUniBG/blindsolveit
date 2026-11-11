import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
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

/// Fa eseguire [notation] alla guida con [ScrambleGuide.follow], giuste o
/// sbagliate che siano.
ScrambleGuide _follow(ScrambleGuide guide, String notation) {
  var current = guide;
  for (final move in readMoves(notation)) {
    current = current.follow(move);
  }
  return current;
}

/// Le correzioni della guida in notazione, per confrontarle a colpo d'occhio.
String _corrections(ScrambleGuide guide) => guide.corrections.join(' ');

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

  group('ScrambleGuide: correzioni', () {
    test('una mossa giusta non mette fuori strada', () {
      final move = readMoves('R').single;

      final guide = ScrambleGuide(readMoves("R U' F2")).follow(move);

      expect(guide.isOffTrack, isFalse);
      expect(guide.corrections, isEmpty);
      expect(guide.currentIndex, 1);
    });

    test('una mossa sbagliata dà come correzione la sua inversa', () {
      final guide = _follow(ScrambleGuide(readMoves("R U' F2")), 'F');

      expect(guide.isOffTrack, isTrue);
      expect(_corrections(guide), "F'");
    });

    test('la mossa sbagliata non sposta il punto raggiunto', () {
      var guide = _run(ScrambleGuide(readMoves("R U' F2")), 'R');

      guide = _follow(guide, 'F');

      expect(guide.currentIndex, 1);
      expect(guide.doneCount, 1);
      expect(guide.statusOf(0), ScrambleMoveStatus.done);
      expect(guide.statusOf(1), ScrambleMoveStatus.pending);
      expect(guide.isComplete, isFalse);
    });

    test('le correzioni sono le inverse delle mosse errate al contrario', () {
      final guide = _follow(ScrambleGuide(readMoves("R U' F2")), "F L' D");

      expect(_corrections(guide), "D' L F'");
    });

    test('la lista delle correzioni non si può modificare', () {
      final guide = _follow(ScrambleGuide(readMoves('R U')), 'F');

      final extra = readMoves('L').single;

      expect(() => guide.corrections.add(extra), throwsUnsupportedError);
    });

    test('annullare la mossa errata riporta sulla strada', () {
      var guide = _run(ScrambleGuide(readMoves("R U' F2")), 'R');

      guide = _follow(guide, "F F'");

      expect(guide.isOffTrack, isFalse);
      expect(guide.corrections, isEmpty);
      expect(guide.currentIndex, 1);
      expect(_run(guide, "U'").currentIndex, 2);
    });

    test("eseguire le correzioni una dopo l'altra le accorcia", () {
      var guide = _follow(ScrambleGuide(readMoves("R U' F2")), 'F L D');
      expect(_corrections(guide), "D' L' F'");

      guide = _follow(guide, "D'");
      expect(_corrections(guide), "L' F'");

      guide = _follow(guide, "L'");
      expect(_corrections(guide), "F'");

      guide = _follow(guide, "F'");
      expect(guide.isOffTrack, isFalse);
      expect(guide.currentIndex, 0);
    });

    test('una mossa che non è la correzione la allunga', () {
      var guide = _follow(ScrambleGuide(readMoves("R U' F2")), 'F');

      guide = _follow(guide, 'U');

      expect(_corrections(guide), "U' F'");
    });

    test('fuori strada la mossa giusta dello scramble non avanza', () {
      var guide = _follow(ScrambleGuide(readMoves("R U' F2")), 'F');

      guide = _follow(guide, 'R');

      expect(guide.currentIndex, 0);
      expect(_corrections(guide), "R' F'");
    });

    test('fuori strada accept non accetta niente', () {
      final guide = _follow(ScrambleGuide(readMoves("R U' F2")), 'F');

      expect(guide.accept(readMoves('R').single), isNull);
      expect(guide.accept(readMoves("F'").single), isNull);
    });

    test('due mosse uguali diventano un mezzo giro', () {
      var guide = _follow(ScrambleGuide(readMoves("R U' F2")), 'F F');
      expect(_corrections(guide), 'F2');

      guide = _follow(guide, "F'");
      expect(_corrections(guide), "F'");
    });

    test('tre quarti di giro uguali diventano uno solo, opposto', () {
      final guide = _follow(ScrambleGuide(readMoves("R U' F2")), 'L L L');

      expect(_corrections(guide), 'L');
    });

    test('quattro quarti di giro uguali si annullano', () {
      final guide = _follow(ScrambleGuide(readMoves("R U' F2")), 'L L L L');

      expect(guide.isOffTrack, isFalse);
    });

    test('una mossa annulla quella di prima oltre la faccia opposta', () {
      var guide = _follow(ScrambleGuide(readMoves("U' F2")), 'R L');

      guide = _follow(guide, "R'");
      expect(_corrections(guide), "L'");

      guide = _follow(guide, "L'");
      expect(guide.isOffTrack, isFalse);
    });

    test('oltre una faccia di un altro asse la mossa non si unisce', () {
      final guide = _follow(ScrambleGuide(readMoves('F B')), "R U R'");

      expect(_corrections(guide), "R U' R'");
    });

    test('un mezzo giro iniziato resta tale dopo le correzioni', () {
      var guide = _run(ScrambleGuide(readMoves('R2 U')), 'R');
      expect(guide.statusOf(0), ScrambleMoveStatus.partial);

      guide = _follow(guide, "F F'");
      expect(guide.isOffTrack, isFalse);
      expect(guide.statusOf(0), ScrambleMoveStatus.partial);

      guide = _run(guide, 'R');
      expect(guide.statusOf(0), ScrambleMoveStatus.done);
      expect(guide.currentIndex, 1);
    });

    test('follow non cambia la guida di partenza', () {
      final start = ScrambleGuide(readMoves('R U'));

      final next = start.follow(readMoves('F').single);

      expect(start.isOffTrack, isFalse);
      expect(start.corrections, isEmpty);
      expect(next.isOffTrack, isTrue);
    });

    test("a scramble completo follow lascia la guida com'è", () {
      final guide = _run(ScrambleGuide(readMoves('R U')), 'R U');

      final next = guide.follow(readMoves('F').single);

      expect(next, same(guide));
      expect(next.isOffTrack, isFalse);
    });

    test("con uno scramble vuoto follow lascia la guida com'è", () {
      final guide = ScrambleGuide(const []);

      expect(guide.follow(readMoves('R').single), same(guide));
    });
  });

  group('ScrambleGuide: stato raggiunto', () {
    test("all'inizio è lo stato risolto", () {
      expect(ScrambleGuide(readMoves('R U')).reachedState, CubeState.solved);
    });

    test('segue le mosse giuste', () {
      final guide = _run(ScrambleGuide(readMoves("R U' F2")), "R U'");

      expect(guide.reachedState, CubeState.solved.applyAll(readMoves("R U'")));
    });

    test('un mezzo giro a metà conta per un quarto di giro', () {
      final guide = _run(ScrambleGuide(readMoves('R2 U')), "R'");

      expect(
        guide.reachedState,
        CubeState.solved.apply(readMoves("R'").single),
      );
    });

    test('a scramble completo è lo stato dello scramble', () {
      final scramble = readMoves("R2 L' U F2");
      final guide = _run(ScrambleGuide(scramble), "L' R R U F F");

      expect(guide.isComplete, isTrue);
      expect(guide.reachedState, CubeState.solved.applyAll(scramble));
    });

    test('non cambia con le mosse sbagliate', () {
      final onTrack = _run(ScrambleGuide(readMoves("R U' F2")), 'R');

      final off = _follow(onTrack, "F L'");

      expect(off.reachedState, onTrack.reachedState);
    });

    test('con le correzioni il cubo torna allo stato raggiunto', () {
      final random = Random(67);
      for (var n = 0; n < 300; n++) {
        final scramble = _randomScramble(random, 1 + random.nextInt(12));
        final execution = _randomExecution(random, scramble);
        var guide = ScrambleGuide(scramble);
        var cube = CubeState.solved;
        // Un tratto giusto dello scramble, mai fino in fondo.
        for (final move in execution.take(random.nextInt(execution.length))) {
          guide = guide.follow(move);
          cube = cube.apply(move);
        }
        // Poi mosse a caso, giuste o sbagliate, se lo scramble non è finito.
        final extra = 1 + random.nextInt(8);
        for (var k = 0; k < extra && !guide.isComplete; k++) {
          final move = Move(
            Face.values[random.nextInt(6)],
            random.nextBool() ? Turn.clockwise : Turn.counterclockwise,
          );
          guide = guide.follow(move);
          cube = cube.apply(move);
        }
        expect(
          cube.applyAll(guide.corrections),
          guide.reachedState,
          reason: 'scramble $scramble',
        );
        // Eseguite le correzioni il cubo è al punto raggiunto e la guida è
        // di nuovo sulla strada.
        for (final move in guide.corrections) {
          guide = guide.follow(move);
          cube = cube.apply(move);
        }
        expect(guide.isOffTrack, isFalse, reason: 'scramble $scramble');
        expect(cube, guide.reachedState, reason: 'scramble $scramble');
      }
    });
  });
}
