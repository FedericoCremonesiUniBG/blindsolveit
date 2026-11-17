import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/injected_solve.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

final _preferences = AttemptPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: Orientation.standard,
);

const _moves = [
  Move(Face.up, Turn.clockwise),
  Move(Face.right, Turn.clockwise),
  Move(Face.up, Turn.counterclockwise),
  Move(Face.right, Turn.counterclockwise),
];

/// Una solve di quattro mosse con l'errore alle mosse da [first] a [end].
InjectedSolve _solve({
  InjectionScenario scenario = InjectionScenario.memoWrongLetter,
  BlockKind kind = BlockKind.edge,
  int first = 1,
  int end = 3,
  List<Move> moves = _moves,
}) => InjectedSolve(
  scenario: scenario,
  scramble: const [Move(Face.front, Turn.half)],
  moves: moves,
  kind: kind,
  firstMove: first,
  endMove: end,
  description: 'descrizione',
);

void main() {
  group('InjectionScenario', () {
    test('ogni causa dei requisiti ha almeno uno scenario', () {
      final causes = {
        for (final scenario in InjectionScenario.values) scenario.cause,
      };

      expect(causes, ErrorCause.values.toSet());
    });

    test('ogni scenario ha una descrizione, diversa dalle altre', () {
      final labels = [
        for (final scenario in InjectionScenario.values) scenario.label,
      ];

      expect(labels, everyElement(isNotEmpty));
      expect(labels.toSet(), hasLength(labels.length));
    });
  });

  group('InjectedSolve', () {
    test('la causa è quella dello scenario', () {
      final solve = _solve(scenario: InjectionScenario.parityUnneeded);

      expect(solve.cause, ErrorCause.parityError);
    });

    test('le liste si copiano e non si possono modificare', () {
      final moves = List<Move>.of(_moves);
      final solve = _solve(moves: moves);
      moves.clear();

      expect(solve.moves, _moves);
      expect(() => solve.moves.add(_moves.first), throwsUnsupportedError);
      expect(() => solve.scramble.clear(), throwsUnsupportedError);
    });

    test('un punto fuori ordine o oltre le mosse non è ammesso', () {
      expect(() => _solve(first: 3, end: 2), throwsA(isA<AssertionError>()));
      expect(() => _solve(first: 1, end: 5), throwsA(isA<AssertionError>()));
    });

    test('un blocco mancante ha il punto negli estremi coincidenti', () {
      final solve = _solve(first: 2, end: 2);

      expect(solve.firstMove, solve.endMove);
    });

    group('isLocatedBy', () {
      final solve = _solve(first: 10, end: 20, moves: _manyMoves(30));

      ErrorPoint point(BlockKind? kind, int first, int end) =>
          ErrorPoint(kind: kind, firstMove: first, endMove: end);

      test('è vero per un punto dello stesso blocco', () {
        expect(solve.isLocatedBy(point(BlockKind.edge, 10, 20)), isTrue);
        expect(solve.isLocatedBy(point(BlockKind.edge, 12, 15)), isTrue);
      });

      test('è vero per un punto più largo, che comprende i vicini', () {
        expect(solve.isLocatedBy(point(BlockKind.edge, 0, 30)), isTrue);
      });

      test('è vero per un punto che tocca un estremo', () {
        expect(solve.isLocatedBy(point(BlockKind.edge, 5, 10)), isTrue);
        expect(solve.isLocatedBy(point(BlockKind.edge, 20, 20)), isTrue);
      });

      test('è falso per un punto lontano', () {
        expect(solve.isLocatedBy(point(BlockKind.edge, 0, 9)), isFalse);
        expect(solve.isLocatedBy(point(BlockKind.edge, 21, 25)), isFalse);
      });

      test('è falso per un altro tipo di blocco', () {
        expect(solve.isLocatedBy(point(BlockKind.corner, 10, 20)), isFalse);
        expect(solve.isLocatedBy(point(BlockKind.parity, 10, 20)), isFalse);
      });

      test('un punto senza tipo conta per le mosse, di qualunque tipo', () {
        expect(solve.isLocatedBy(point(null, 12, 15)), isTrue);
        expect(solve.isLocatedBy(point(null, 5, 10)), isTrue);
        expect(solve.isLocatedBy(point(null, 0, 9)), isFalse);
        expect(solve.isLocatedBy(point(null, 21, 25)), isFalse);
      });
    });

    group('toAttempt', () {
      test('dà il tentativo con lo scramble, le mosse e le preferenze', () {
        final solve = _solve();

        final attempt = solve.toAttempt(_preferences);

        expect(attempt.scramble, solve.scramble);
        expect(attempt.preferences, _preferences);
        expect([for (final timed in attempt.moves) timed.move], _moves);
      });

      test('gli istanti sono quelli convenuti', () {
        final attempt = _solve().toAttempt(_preferences);

        expect(attempt.memoStartedAt, 1300);
        expect(attempt.executionStartedAt, 2000);
        expect(
          [for (final timed in attempt.moves) timed.timestamp],
          [2000, 2100, 2200, 2300],
        );
        expect(attempt.endedAt, 3400);
      });

      test("senza mosse l'esecuzione non è cominciata", () {
        final attempt = _solve(
          moves: const [],
          first: 0,
          end: 0,
        ).toAttempt(_preferences);

        expect(attempt.moves, isEmpty);
        expect(attempt.executionStartedAt, isNull);
      });
    });
  });
}

/// [count] mosse qualsiasi, per le solve che hanno bisogno di più mosse.
List<Move> _manyMoves(int count) => [
  for (var i = 0; i < count; i++)
    Move(Face.values[i % Face.values.length], Turn.clockwise),
];
