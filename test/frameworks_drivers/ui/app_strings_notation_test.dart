import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

void main() {
  group('AppStrings: tastiera della notazione', () {
    const texts = [
      AppStrings.notationLabel,
      AppStrings.notationBackspace,
      AppStrings.notationClear,
      AppStrings.notationKeyWide,
      AppStrings.notationKeyPrime,
      AppStrings.notationKeyTwice,
      AppStrings.notationKeyThrice,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i comandi sono all'infinito", () {
      expect(AppStrings.notationBackspace, startsWith('Cancellare'));
      expect(AppStrings.notationClear, startsWith('Cancellare'));
    });

    test('i testi non hanno il trattino lungo', () {
      final dash = String.fromCharCode(0x2014);

      for (final text in texts) {
        expect(text, isNot(contains(dash)));
      }
    });
  });
}
