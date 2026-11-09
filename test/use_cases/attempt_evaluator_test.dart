import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';

import '../fixtures/move_text.dart';

AttemptPreferences _preferences() => AttemptPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: Orientation.standard,
);

/// Un tentativo con memo da 1300, mosse di [moves] a 100 ms l'una dall'altra
/// dal 2000 e fine a 5000. Senza mosse l'esecuzione non è mai cominciata.
///
/// Gli esiti attesi dei test vengono da un modello fisico del cubo in Python
/// (pezzi con posizione e orientamento in 3D), che non usa questo codice.
Attempt _attempt(String scramble, String moves) {
  final timed = <TimedMove>[];
  var timestamp = 2000;
  for (final move in readMoves(moves)) {
    timed.add(TimedMove(move, timestamp));
    timestamp += 100;
  }
  return Attempt(
    scramble: readMoves(scramble),
    preferences: _preferences(),
    moves: timed,
    memoStartedAt: 1300,
    executionStartedAt: timed.isEmpty ? null : 2000,
    endedAt: 5000,
  );
}

void main() {
  const evaluator = AttemptEvaluator();

  group('AttemptEvaluator: esito', () {
    test('il cubo risolto è un successo', () {
      final result = evaluator.evaluate(_attempt("R U' F2", "F F U R'"));

      expect(result.outcome, Outcome.success);
    });

    test('il cubo a una mossa di faccia dal risolto è un +2', () {
      // Dopo lo scramble e F F U resta una R.
      final result = evaluator.evaluate(_attempt("R U' F2", 'F F U'));

      expect(result.outcome, Outcome.plusTwo);
    });

    test('anche un mezzo giro rimasto è un +2', () {
      // F2 R U' seguiti da U R' lasciano una F2.
      final result = evaluator.evaluate(_attempt("F2 R U'", "U R'"));

      expect(result.outcome, Outcome.plusTwo);
    });

    test('ogni stato a una mossa di faccia dal risolto è un +2', () {
      for (final face in Face.values) {
        for (final turn in Turn.values) {
          final attempt = Attempt(
            scramble: [Move(face, turn)],
            preferences: _preferences(),
            moves: const [],
            memoStartedAt: 1300,
            executionStartedAt: null,
            endedAt: 5000,
          );

          expect(
            evaluator.evaluate(attempt).outcome,
            Outcome.plusTwo,
            reason: 'una sola ${Move(face, turn)}',
          );
        }
      }
    });

    test('un altro stato è un DNF', () {
      final result = evaluator.evaluate(_attempt("R U' F2", 'U R'));

      expect(result.outcome, Outcome.dnf);
    });

    test('senza mosse dopo lo scramble è un DNF', () {
      final result = evaluator.evaluate(_attempt("R U' F2", ''));

      expect(result.outcome, Outcome.dnf);
    });

    test('una mossa dello strato centrale lasciata a metà è un DNF', () {
      // Una M arriva dal cubo come R L': due mosse da risolvere.
      final result = evaluator.evaluate(_attempt("R L'", ''));

      expect(result.outcome, Outcome.dnf);
    });

    test("l'esito è quello dello stato finale del tentativo", () {
      for (final moves in ['', 'U R', 'F F U', "F F U R'"]) {
        final attempt = _attempt("R U' F2", moves);

        expect(
          evaluator.evaluate(attempt).outcome,
          Outcome.fromState(attempt.finalState),
          reason: 'mosse "$moves"',
        );
      }
    });
  });

  group('AttemptEvaluator: tempi', () {
    test("i tempi sono quelli dell'Attempt", () {
      final attempt = _attempt("R U' F2", "F F U R'");

      final result = evaluator.evaluate(attempt);

      expect(result.memoTime, attempt.memoTime);
      expect(result.executionTime, attempt.executionTime);
      expect(result.totalTime, attempt.totalTime);
      expect(result.totalTime, const Duration(milliseconds: 3700));
    });

    test("il tempo ufficiale segue l'esito", () {
      final success = evaluator.evaluate(_attempt("R U' F2", "F F U R'"));
      final plusTwo = evaluator.evaluate(_attempt("R U' F2", 'F F U'));
      final dnf = evaluator.evaluate(_attempt("R U' F2", 'U R'));

      expect(success.officialTime, const Duration(milliseconds: 3700));
      expect(plusTwo.officialTime, const Duration(milliseconds: 5700));
      expect(dnf.officialTime, isNull);
    });

    test('con un +2 i tempi misurati non cambiano', () {
      final result = evaluator.evaluate(_attempt("R U' F2", 'F F U'));

      expect(result.totalTime, const Duration(milliseconds: 3700));
      expect(result.memoTime + result.executionTime, result.totalTime);
    });

    test('un tentativo senza esecuzione ha tutto il tempo nella memo', () {
      final result = evaluator.evaluate(_attempt("R U' F2", ''));

      expect(result.memoTime, const Duration(milliseconds: 3700));
      expect(result.executionTime, Duration.zero);
    });
  });

  group('AttemptEvaluator: ripetibilità', () {
    test('lo stesso tentativo dà lo stesso risultato', () {
      final attempt = _attempt("R U' F2", 'F F U');

      expect(evaluator.evaluate(attempt), evaluator.evaluate(attempt));
      expect(evaluator.evaluate(attempt), isA<AttemptResult>());
    });
  });
}
