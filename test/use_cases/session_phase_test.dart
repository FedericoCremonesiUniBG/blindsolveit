import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/use_cases/session_phase.dart';

void main() {
  group('SessionPhase', () {
    test("nelle tre fasi di attesa dell'avvio isStarting è vero", () {
      expect(SessionPhase.needsSolvedConfirmation.isStarting, isTrue);
      expect(SessionPhase.needsSolvedCube.isStarting, isTrue);
      expect(SessionPhase.scrambleMistake.isStarting, isTrue);
    });

    test('nelle altre fasi isStarting è falso', () {
      for (final phase in SessionPhase.values) {
        if (!{
          SessionPhase.needsSolvedConfirmation,
          SessionPhase.needsSolvedCube,
          SessionPhase.scrambleMistake,
        }.contains(phase)) {
          expect(phase.isStarting, isFalse, reason: '$phase');
        }
      }
    });

    test('dallo scramble al tentativo finito isAttempt è vero', () {
      expect(SessionPhase.scramble.isAttempt, isTrue);
      expect(SessionPhase.memo.isAttempt, isTrue);
      expect(SessionPhase.execution.isAttempt, isTrue);
      expect(SessionPhase.ending.isAttempt, isTrue);
      expect(SessionPhase.finished.isAttempt, isTrue);
    });

    test("senza tentativo e nell'attesa dell'avvio isAttempt è falso", () {
      expect(SessionPhase.idle.isAttempt, isFalse);
      expect(SessionPhase.needsSolvedConfirmation.isAttempt, isFalse);
      expect(SessionPhase.needsSolvedCube.isAttempt, isFalse);
      expect(SessionPhase.scrambleMistake.isAttempt, isFalse);
    });
  });
}
