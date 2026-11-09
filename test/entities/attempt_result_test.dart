import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/outcome.dart';

/// Un risultato di 3,7 s in tutto: memo 0,7 s ed esecuzione 3 s.
AttemptResult _result(Outcome outcome) => AttemptResult(
  outcome: outcome,
  memoTime: const Duration(milliseconds: 700),
  executionTime: const Duration(milliseconds: 3000),
  totalTime: const Duration(milliseconds: 3700),
);

void main() {
  group('AttemptResult', () {
    test('conserva esito e tempi misurati', () {
      final result = _result(Outcome.plusTwo);

      expect(result.outcome, Outcome.plusTwo);
      expect(result.memoTime, const Duration(milliseconds: 700));
      expect(result.executionTime, const Duration(milliseconds: 3000));
      expect(result.totalTime, const Duration(milliseconds: 3700));
    });

    test('la penalità del +2 è di 2 secondi', () {
      expect(AttemptResult.plusTwoPenalty, const Duration(seconds: 2));
    });

    test('con un successo il tempo ufficiale è il totale', () {
      expect(
        _result(Outcome.success).officialTime,
        const Duration(milliseconds: 3700),
      );
    });

    test('con un +2 il tempo ufficiale ha 2 secondi in più', () {
      final result = _result(Outcome.plusTwo);

      expect(result.officialTime, const Duration(milliseconds: 5700));
      // I tempi misurati non cambiano.
      expect(result.totalTime, const Duration(milliseconds: 3700));
    });

    test("con un DNF non c'è un tempo ufficiale", () {
      expect(_result(Outcome.dnf).officialTime, isNull);
    });

    test('due risultati con gli stessi valori sono uguali', () {
      expect(_result(Outcome.success), _result(Outcome.success));
      expect(
        _result(Outcome.success).hashCode,
        _result(Outcome.success).hashCode,
      );
    });

    test('un esito o un tempo diversi danno risultati diversi', () {
      final other = AttemptResult(
        outcome: Outcome.success,
        memoTime: const Duration(milliseconds: 700),
        executionTime: const Duration(milliseconds: 3001),
        totalTime: const Duration(milliseconds: 3701),
      );

      expect(_result(Outcome.success), isNot(_result(Outcome.dnf)));
      expect(_result(Outcome.success), isNot(other));
    });

    test('toString nomina esito e tempo totale', () {
      final text = _result(Outcome.plusTwo).toString();

      expect(text, contains('plusTwo'));
      expect(text, contains('0:00:03.700000'));
    });
  });
}
