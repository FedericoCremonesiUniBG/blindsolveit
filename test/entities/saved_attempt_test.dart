import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';

import '../fixtures/move_text.dart';

/// Un tentativo con lo scramble `R U' F2`, memo da 1300, una sola mossa a 2000
/// e fine a 5000.
Attempt _attempt() => Attempt(
  scramble: readMoves("R U' F2"),
  preferences: AttemptPreferences(
    method: Method.oldPochmann,
    scheme: LetterScheme.speffz,
    orientation: Orientation.standard,
  ),
  moves: [TimedMove(readMoves('U').single, 2000)],
  memoStartedAt: 1300,
  executionStartedAt: 2000,
  endedAt: 5000,
);

void main() {
  group('SavedAttempt', () {
    test('conserva id, istante di salvataggio, tentativo ed esito', () {
      final attempt = _attempt();
      final savedAt = DateTime.utc(2026, 11, 12, 10, 30);

      final saved = SavedAttempt(
        id: 7,
        savedAt: savedAt,
        attempt: attempt,
        outcome: Outcome.plusTwo,
      );

      expect(saved.id, 7);
      expect(saved.savedAt, savedAt);
      expect(saved.attempt, same(attempt));
      expect(saved.outcome, Outcome.plusTwo);
    });

    test('senza nota non ha testo né cause', () {
      final saved = SavedAttempt(
        id: 7,
        savedAt: DateTime.utc(2026, 11, 12),
        attempt: _attempt(),
        outcome: Outcome.success,
      );

      expect(saved.note, isEmpty);
      expect(saved.userCauses, isEmpty);
    });

    test('conserva la nota e le cause scelte dall\'utente', () {
      final saved = SavedAttempt(
        id: 7,
        savedAt: DateTime.utc(2026, 11, 12),
        attempt: _attempt(),
        outcome: Outcome.dnf,
        note: 'Ho confuso il setup di L',
        userCauses: {ErrorCause.wrongSetup, ErrorCause.memo},
      );

      expect(saved.note, 'Ho confuso il setup di L');
      expect(saved.userCauses, {ErrorCause.wrongSetup, ErrorCause.memo});
    });

    test("result dà l'esito salvato e i tempi del tentativo", () {
      final saved = SavedAttempt(
        id: 7,
        savedAt: DateTime.utc(2026, 11, 12),
        attempt: _attempt(),
        outcome: Outcome.plusTwo,
      );

      expect(
        saved.result,
        const AttemptResult(
          outcome: Outcome.plusTwo,
          memoTime: Duration(milliseconds: 700),
          executionTime: Duration(milliseconds: 3000),
          totalTime: Duration(milliseconds: 3700),
        ),
      );
    });

    test('summary riporta id, istante, esito con i tempi e nota', () {
      final savedAt = DateTime.utc(2026, 11, 12, 10, 30);
      final saved = SavedAttempt(
        id: 7,
        savedAt: savedAt,
        attempt: _attempt(),
        outcome: Outcome.dnf,
        note: 'Da rifare',
        userCauses: {ErrorCause.recall, ErrorCause.memo},
      );

      expect(
        saved.summary,
        AttemptSummary(
          id: 7,
          savedAt: savedAt,
          result: saved.result,
          note: 'Da rifare',
          userCauses: {ErrorCause.recall, ErrorCause.memo},
        ),
      );
    });

    test("toString dice l'id e l'esito", () {
      final saved = SavedAttempt(
        id: 7,
        savedAt: DateTime.utc(2026, 11, 12),
        attempt: _attempt(),
        outcome: Outcome.dnf,
      );

      expect(saved.toString(), startsWith('SavedAttempt(#7, dnf, '));
    });
  });
}
