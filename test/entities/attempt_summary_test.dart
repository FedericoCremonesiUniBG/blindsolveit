import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

/// Un esito con i tempi di una solve da 3,7 s: memo 0,7 s ed esecuzione 3 s.
const _result = AttemptResult(
  outcome: Outcome.success,
  memoTime: Duration(milliseconds: 700),
  executionTime: Duration(milliseconds: 3000),
  totalTime: Duration(milliseconds: 3700),
);

/// Un riepilogo di prova, salvato il 12/11/2026 alle 10:00 UTC. Con [note] e
/// [userCause] si cambia la nota.
AttemptSummary _summary({String note = '', ErrorCause? userCause}) =>
    AttemptSummary(
      id: 3,
      savedAt: DateTime.utc(2026, 11, 12, 10),
      result: _result,
      note: note,
      userCause: userCause,
    );

void main() {
  group('AttemptSummary', () {
    test('conserva id, istante di salvataggio ed esito con i tempi', () {
      final summary = _summary();

      expect(summary.id, 3);
      expect(summary.savedAt, DateTime.utc(2026, 11, 12, 10));
      expect(summary.result, _result);
    });

    test('senza nota il testo è vuoto e la causa non c\'è', () {
      final summary = _summary();

      expect(summary.note, isEmpty);
      expect(summary.userCause, isNull);
    });

    test('hasNote è falso senza testo e senza causa', () {
      expect(_summary().hasNote, isFalse);
    });

    test('hasNote è vero con il solo testo', () {
      expect(_summary(note: 'Da rifare').hasNote, isTrue);
    });

    test('hasNote è vero con la sola causa', () {
      expect(_summary(userCause: ErrorCause.memo).hasNote, isTrue);
    });

    test('due riepiloghi con gli stessi dati sono uguali', () {
      final first = _summary(note: 'Da rifare', userCause: ErrorCause.recall);
      final second = _summary(note: 'Da rifare', userCause: ErrorCause.recall);

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('un dato diverso rende i riepiloghi diversi', () {
      final base = _summary(note: 'Da rifare');

      expect(base, isNot(_summary(note: 'Altra nota')));
      expect(
        base,
        isNot(_summary(note: 'Da rifare', userCause: ErrorCause.memo)),
      );
      expect(
        base,
        isNot(
          AttemptSummary(
            id: 4,
            savedAt: DateTime.utc(2026, 11, 12, 10),
            result: _result,
            note: 'Da rifare',
          ),
        ),
      );
    });

    test('toString dice id, esito e tempo, e se ha una nota', () {
      expect(_summary().toString(), startsWith('AttemptSummary(#3, success'));
      expect(_summary().toString(), isNot(contains('con nota')));
      expect(_summary(note: 'x').toString(), contains('con nota'));
    });
  });
}
