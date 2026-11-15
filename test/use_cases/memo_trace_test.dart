import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

import '../fixtures/memo_states.dart';
import '../fixtures/move_text.dart';

/// Le diciotto mosse di faccia.
final _allMoves = [
  for (final face in Face.values)
    for (final turn in Turn.values) Move(face, turn),
];

/// Trenta mosse scelte a caso.
List<Move> _randomMoves(Random random) {
  return [for (var i = 0; i < 30; i++) _allMoves[random.nextInt(18)]];
}

/// Tutti i percorsi che si possono fare da [trace] fino alla fine, uno dopo
/// l'altro, nell'ordine delle lettere.
Iterable<List<String>> _paths(
  MemoTrace trace, [
  List<String> done = const [],
]) sync* {
  if (trace.isComplete) {
    yield done;
    return;
  }
  for (final letter in trace.nextLetters) {
    yield* _paths(trace.after(letter), [...done, letter]);
  }
}

/// Il punto che si raggiunge da [start] facendo le [letters] una dopo
/// l'altra.
MemoTrace _walk(MemoTrace start, Iterable<String> letters) {
  var trace = start;
  for (final letter in letters) {
    trace = trace.after(letter);
  }
  return trace;
}

void main() {
  group('MemoTrace: il punto di partenza', () {
    test('il cubo risolto è già finito, per spigoli e per angoli', () {
      final planner = speffzPlanner();

      final edges = planner.edgeTrace(CubeState.solved);
      final corners = planner.cornerTrace(CubeState.solved);

      expect(edges.isComplete, isTrue);
      expect(edges.nextLetters, isEmpty);
      expect(corners.isComplete, isTrue);
      expect(corners.nextLetters, isEmpty);
    });

    test('la T-perm ha per gli spigoli una sola lettera, la D', () {
      final start = speffzPlanner().edgeTrace(stateAfter(tPermNotation));

      expect(start.isComplete, isFalse);
      expect(start.nextLetters, ['D']);
      expect(start.after('D').isComplete, isTrue);
    });

    test('la T-perm per gli angoli si apre con sei lettere possibili', () {
      final start = speffzPlanner().cornerTrace(stateAfter(tPermNotation));

      expect(start.nextLetters, ['B', 'C', 'J', 'M', 'N', 'Q']);
    });

    test('due spigoli scambiati: si apre in quattro modi e poi si chiude', () {
      final state = edgesAt({
        EdgePlace.uf: EdgePlace.ul,
        EdgePlace.ul: EdgePlace.uf,
      });
      final start = speffzPlanner().edgeTrace(state);

      expect(start.nextLetters, ['C', 'D', 'E', 'I']);
      final opened = start.after('C');
      expect(opened.nextLetters, ['D']);
      expect(opened.after('D').nextLetters, ['C']);
      expect(_walk(start, ['C', 'D', 'C']).isComplete, isTrue);
    });

    test('con il buffer capovolto non ci sono lettere obbligate', () {
      // Il buffer e UF capovolti: si apre con uno dei due sticker di UF.
      final state = edgesAt({}, flipped: {EdgePlace.ur, EdgePlace.uf});

      final start = speffzPlanner().edgeTrace(state);

      expect(start.nextLetters, ['C', 'I']);
      expect(start.after('C').nextLetters, ['I']);
      expect(start.after('I').nextLetters, ['C']);
    });
  });

  group('MemoTrace: i passi', () {
    test('una lettera che non può venire adesso lancia ArgumentError', () {
      final start = speffzPlanner().edgeTrace(stateAfter(tPermNotation));

      expect(() => start.after('A'), throwsArgumentError);
      expect(() => start.after('Z'), throwsArgumentError);
      expect(() => start.after(''), throwsArgumentError);
    });

    test('un punto finito non ha nessun passo', () {
      final start = speffzPlanner().edgeTrace(CubeState.solved);

      expect(() => start.after('D'), throwsArgumentError);
    });

    test('fare un passo non cambia il punto di partenza', () {
      final state = edgesAt({
        EdgePlace.uf: EdgePlace.ul,
        EdgePlace.ul: EdgePlace.uf,
      });
      final start = speffzPlanner().edgeTrace(state);
      final key = start.key;

      start.after('C');

      expect(start.key, key);
      expect(start.nextLetters, ['C', 'D', 'E', 'I']);
    });

    test('le lettere possibili non si possono modificare', () {
      final start = speffzPlanner().edgeTrace(stateAfter(tPermNotation));

      expect(() => start.nextLetters.add('A'), throwsUnsupportedError);
    });
  });

  group('MemoTrace: la chiave dei punti', () {
    test('punti diversi hanno chiavi diverse', () {
      final state = edgesAt({
        EdgePlace.uf: EdgePlace.ul,
        EdgePlace.ul: EdgePlace.uf,
      });
      final start = speffzPlanner().edgeTrace(state);

      expect(start.after('C').key, isNot(start.key));
      expect(start.after('C').key, isNot(start.after('D').key));
    });

    test('due cicli fatti in ordine diverso arrivano allo stesso punto', () {
      // Due scambi separati, UF con UL e DR con DL: finiti entrambi, il cubo
      // è lo stesso qualunque sia l'ordine.
      final state = edgesAt({
        EdgePlace.uf: EdgePlace.ul,
        EdgePlace.ul: EdgePlace.uf,
        EdgePlace.dr: EdgePlace.dl,
        EdgePlace.dl: EdgePlace.dr,
      });
      final start = speffzPlanner().edgeTrace(state);

      final one = _walk(start, ['C', 'D', 'C', 'G', 'O', 'G']);
      final other = _walk(start, ['G', 'O', 'G', 'C', 'D', 'C']);

      expect(one.isComplete, isTrue);
      expect(other.isComplete, isTrue);
      expect(one.key, other.key);
    });

    test('aprire lo stesso ciclo con sticker diversi dà punti diversi', () {
      final state = edgesAt({
        EdgePlace.uf: EdgePlace.ul,
        EdgePlace.ul: EdgePlace.uf,
        EdgePlace.dr: EdgePlace.dl,
        EdgePlace.dl: EdgePlace.dr,
      });
      final start = speffzPlanner().edgeTrace(state);

      final first = _walk(start, ['C', 'D']);
      final second = _walk(start, ['D', 'C']);

      expect(first.key, isNot(second.key));
    });
  });

  group('MemoTrace: i percorsi sono le memo plausibili', () {
    final edgeStates = smallEdgeStates();
    final cornerStates = smallCornerStates();

    for (final entry in edgeStates.entries) {
      test('spigoli, ${entry.key}', () {
        final planner = speffzPlanner();

        final paths = _paths(planner.edgeTrace(entry.value)).toList();

        expect(paths, planner.plausibleEdgeMemos(entry.value).toList());
      });
    }

    for (final entry in cornerStates.entries) {
      test('angoli, ${entry.key}', () {
        final planner = speffzPlanner();

        final paths = _paths(planner.cornerTrace(entry.value)).toList();

        expect(paths, planner.plausibleCornerMemos(entry.value).toList());
      });
    }

    test('vale per ogni orientazione, con lettere diverse', () {
      final state = edgesAt({
        EdgePlace.uf: EdgePlace.ul,
        EdgePlace.ul: EdgePlace.uf,
        EdgePlace.dr: EdgePlace.dl,
        EdgePlace.dl: EdgePlace.dr,
      });
      for (final orientation in Orientation.all) {
        final planner = speffzPlanner(orientation);

        final paths = _paths(planner.edgeTrace(state)).toList();

        expect(
          paths,
          planner.plausibleEdgeMemos(state).toList(),
          reason: 'orientazione $orientation',
        );
      }
    });

    test('stati casuali: i primi cento percorsi sono le prime cento memo', () {
      final random = Random(70);
      for (var round = 0; round < 25; round++) {
        final state = CubeState.solved.applyAll(_randomMoves(random));
        final planner = speffzPlanner(
          Orientation.all[random.nextInt(Orientation.all.length)],
        );

        final edgePaths = _paths(planner.edgeTrace(state)).take(100).toList();
        final cornerPaths = _paths(planner.cornerTrace(state))
            .take(100)
            .toList();

        expect(
          edgePaths,
          planner.plausibleEdgeMemos(state).take(100).toList(),
          reason: 'spigoli, giro $round',
        );
        expect(
          cornerPaths,
          planner.plausibleCornerMemos(state).take(100).toList(),
          reason: 'angoli, giro $round',
        );
      }
    });

    test('un percorso finisce solo alla fine di una memo plausibile', () {
      final random = Random(71);
      for (var round = 0; round < 15; round++) {
        final state = CubeState.solved.applyAll(_randomMoves(random));
        final planner = speffzPlanner();

        for (final memo in planner.plausibleEdgeMemos(state).take(20)) {
          var trace = planner.edgeTrace(state);
          for (var step = 0; step < memo.length; step++) {
            expect(
              trace.isComplete,
              isFalse,
              reason: 'finita prima: $memo, giro $round',
            );
            trace = trace.after(memo[step]);
          }
          expect(trace.isComplete, isTrue, reason: '$memo, giro $round');
          expect(planner.isPlausibleEdgeMemo(state, memo), isTrue);
        }
      }
    });
  });
}
