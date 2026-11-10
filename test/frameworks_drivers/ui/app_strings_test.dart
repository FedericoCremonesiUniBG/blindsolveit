import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/use_cases/interruption_reason.dart';

void main() {
  group('testi del tentativo interrotto', () {
    test('ogni motivo ha un suo testo', () {
      final texts = [
        for (final reason in InterruptionReason.values)
          AppStrings.attemptInterruption(reason),
      ];

      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(InterruptionReason.values.length));
    });

    // Un tentativo già cominciato che si interrompe non si salva.
    for (final reason in [
      InterruptionReason.disconnected,
      InterruptionReason.unknownState,
      InterruptionReason.leftScreen,
      InterruptionReason.appInBackground,
    ]) {
      test('${reason.name}: il testo dice che non è salvato', () {
        final text = AppStrings.attemptInterruption(reason);

        expect(text, contains('non salvato'));
      });
    }

    test('con lo stato sconosciuto il testo dice come ripartire', () {
      final text = AppStrings.attemptInterruption(
        InterruptionReason.unknownState,
      );

      expect(text, contains('Risolvere il cubo'));
    });

    test('senza scramble il testo invita a riprovare', () {
      final text = AppStrings.attemptInterruption(
        InterruptionReason.scrambleUnavailable,
      );

      expect(text, contains('Riprovare'));
    });

    test('i testi non hanno il trattino lungo', () {
      final dash = String.fromCharCode(0x2014);

      for (final reason in InterruptionReason.values) {
        expect(AppStrings.attemptInterruption(reason), isNot(contains(dash)));
      }
    });
  });
}
