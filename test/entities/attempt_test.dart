import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/timed_move.dart';

import '../fixtures/move_text.dart';

AttemptPreferences _preferences() => AttemptPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: Orientation.standard,
);

/// Le mosse di [notation], la prima all'istante [from] e le altre a 100 ms
/// l'una dall'altra.
List<TimedMove> _timed(String notation, int from) {
  var timestamp = from;
  final moves = <TimedMove>[];
  for (final move in readMoves(notation)) {
    moves.add(TimedMove(move, timestamp));
    timestamp += 100;
  }
  return moves;
}

/// Un tentativo con lo scramble `R U' F2`, memo da 1300, mosse `U R` da 2000 e
/// fine a 5000, salvo i valori dati.
Attempt _attempt({
  String scramble = "R U' F2",
  List<TimedMove>? moves,
  int memoStartedAt = 1300,
  int? executionStartedAt = 2000,
  int endedAt = 5000,
}) => Attempt(
  scramble: readMoves(scramble),
  preferences: _preferences(),
  moves: moves ?? _timed('U R', 2000),
  memoStartedAt: memoStartedAt,
  executionStartedAt: executionStartedAt,
  endedAt: endedAt,
);

void main() {
  group('Attempt: dati', () {
    test('conserva scramble, preferenze, mosse e istanti', () {
      final attempt = _attempt();

      expect(attempt.scramble, readMoves("R U' F2"));
      expect(attempt.preferences, _preferences());
      expect(attempt.moves, _timed('U R', 2000));
      expect(attempt.memoStartedAt, 1300);
      expect(attempt.executionStartedAt, 2000);
      expect(attempt.endedAt, 5000);
    });

    test('le liste ricevute si copiano e non si possono modificare', () {
      final scramble = readMoves("R U' F2");
      final moves = _timed('U R', 2000);
      final attempt = Attempt(
        scramble: scramble,
        preferences: _preferences(),
        moves: moves,
        memoStartedAt: 1300,
        executionStartedAt: 2000,
        endedAt: 5000,
      );

      scramble.add(readMoves('B').single);
      moves.add(TimedMove(readMoves('B').single, 4000));

      expect(attempt.scramble, hasLength(3));
      expect(attempt.moves, hasLength(2));
      expect(
        () => attempt.scramble.add(readMoves('B').single),
        throwsUnsupportedError,
      );
      expect(
        () => attempt.moves.add(TimedMove(readMoves('B').single, 4000)),
        throwsUnsupportedError,
      );
    });

    test('toString dà il numero di mosse e il tempo totale', () {
      expect(
        _attempt().toString(),
        'Attempt(scramble: 3 mosse, esecuzione: 2 mosse, '
        'totale: 0:00:03.700000)',
      );
    });
  });

  group('Attempt: tempi', () {
    test('memo, esecuzione e totale', () {
      final attempt = _attempt();

      expect(attempt.memoTime, const Duration(milliseconds: 700));
      expect(attempt.executionTime, const Duration(milliseconds: 3000));
      expect(attempt.totalTime, const Duration(milliseconds: 3700));
    });

    test("la memo e l'esecuzione sommano al totale", () {
      final attempt = _attempt(endedAt: 9123);

      expect(attempt.memoTime + attempt.executionTime, attempt.totalTime);
    });

    test("senza mosse la memo dura fino al tocco e l'esecuzione è zero", () {
      final attempt = _attempt(moves: const [], executionStartedAt: null);

      expect(attempt.memoTime, const Duration(milliseconds: 3700));
      expect(attempt.executionTime, Duration.zero);
      expect(attempt.totalTime, const Duration(milliseconds: 3700));
    });

    test('un tocco subito dopo lo scramble dà tempi nulli', () {
      final attempt = _attempt(
        moves: const [],
        executionStartedAt: null,
        endedAt: 1300,
      );

      expect(attempt.totalTime, Duration.zero);
    });
  });

  group('Attempt: stati del cubo', () {
    test('scrambledState è lo stato dopo lo scramble', () {
      final attempt = _attempt();

      expect(
        attempt.scrambledState,
        _attempt(moves: const [], executionStartedAt: null).finalState,
      );
      expect(attempt.scrambledState.isSolved, isFalse);
    });

    test("finalState aggiunge le mosse dell'esecuzione allo scramble", () {
      final attempt = _attempt();

      expect(attempt.finalState, isNot(attempt.scrambledState));
      expect(
        attempt.finalState,
        attempt.scrambledState.applyAll(readMoves('U R')),
      );
    });

    test('con le mosse che disfano lo scramble il cubo è risolto', () {
      final attempt = _attempt(moves: _timed("F F U R'", 2000));

      expect(attempt.finalState.isSolved, isTrue);
    });
  });

  group('Attempt: istanti non validi', () {
    final cases = <(String, Attempt Function())>[
      (
        'executionStartedAt senza mosse',
        () => _attempt(moves: const [], executionStartedAt: 2000),
      ),
      (
        'executionStartedAt diverso dalla prima mossa',
        () => _attempt(executionStartedAt: 1900),
      ),
      (
        'prima mossa prima della fine dello scramble',
        () => _attempt(
          moves: _timed('U R', 1200),
          executionStartedAt: 1200,
          memoStartedAt: 1300,
        ),
      ),
      (
        'mosse non in ordine di istante',
        () => _attempt(
          moves: [
            TimedMove(readMoves('U').single, 2000),
            TimedMove(readMoves('R').single, 1900),
          ],
        ),
      ),
      ('mossa dopo la fine del tentativo', () => _attempt(endedAt: 2050)),
      (
        'tentativo che finisce prima della memo',
        () =>
            _attempt(moves: const [], executionStartedAt: null, endedAt: 1200),
      ),
    ];

    for (final (name, build) in cases) {
      test('$name è rifiutato', () {
        expect(build, throwsArgumentError);
      });
    }
  });
}
