import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/use_cases/session_phase.dart';

void main() {
  group('SessionPhase', () {
    test("nelle tre fasi di attesa dell'avvio isStarting è vero", () {
      expect(SessionPhase.needsSolvedConfirmation.isStarting, isTrue);
      expect(SessionPhase.needsSolvedCube.isStarting, isTrue);
      expect(SessionPhase.scrambleMistake.isStarting, isTrue);
    });

    test('senza tentativo e durante lo scramble isStarting è falso', () {
      expect(SessionPhase.idle.isStarting, isFalse);
      expect(SessionPhase.scramble.isStarting, isFalse);
    });
  });
}
