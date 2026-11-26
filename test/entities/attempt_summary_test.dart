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
/// [userCauses] si cambia la nota.
AttemptSummary _summary({
  String note = '',
  Set<ErrorCause> userCauses = const {},
}) => AttemptSummary(
  id: 3,
  savedAt: DateTime.utc(2026, 11, 12, 10),
  result: _result,
  note: note,
  userCauses: userCauses,
);

void main() {
  group('AttemptSummary', () {
    test('conserva id, istante di salvataggio ed esito con i tempi', () {
      final summary = _summary();

      expect(summary.id, 3);
      expect(summary.savedAt, DateTime.utc(2026, 11, 12, 10));
      expect(summary.result, _result);
    });

    test('senza nota il testo è vuoto e le cause non ci sono', () {
      final summary = _summary();

      expect(summary.note, isEmpty);
      expect(summary.userCauses, isEmpty);
    });

    test('hasNote è falso senza testo e senza causa', () {
      expect(_summary().hasNote, isFalse);
    });

    test('hasNote è vero con il solo testo', () {
      expect(_summary(note: 'Da rifare').hasNote, isTrue);
    });

    test('hasNote è vero con le sole cause', () {
      expect(_summary(userCauses: {ErrorCause.memo}).hasNote, isTrue);
      expect(
        _summary(userCauses: {ErrorCause.memo, ErrorCause.recall}).hasNote,
        isTrue,
      );
    });

    test('due riepiloghi con gli stessi dati sono uguali', () {
      final first = _summary(
        note: 'Da rifare',
        userCauses: {ErrorCause.recall},
      );
      final second = _summary(
        note: 'Da rifare',
        userCauses: {ErrorCause.recall},
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('le stesse cause in un altro ordine danno riepiloghi uguali', () {
      final first = _summary(
        userCauses: {ErrorCause.memo, ErrorCause.recall, ErrorCause.wrongSetup},
      );
      final second = _summary(
        userCauses: {ErrorCause.wrongSetup, ErrorCause.memo, ErrorCause.recall},
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('un dato diverso rende i riepiloghi diversi', () {
      final base = _summary(note: 'Da rifare');

      expect(base, isNot(_summary(note: 'Altra nota')));
      expect(
        base,
        isNot(_summary(note: 'Da rifare', userCauses: {ErrorCause.memo})),
      );
      expect(
        _summary(userCauses: {ErrorCause.memo}),
        isNot(_summary(userCauses: {ErrorCause.memo, ErrorCause.recall})),
      );
      expect(
        _summary(userCauses: {ErrorCause.memo, ErrorCause.recall}),
        isNot(_summary(userCauses: {ErrorCause.memo, ErrorCause.wrongSetup})),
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
