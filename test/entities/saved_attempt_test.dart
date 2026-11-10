import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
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
