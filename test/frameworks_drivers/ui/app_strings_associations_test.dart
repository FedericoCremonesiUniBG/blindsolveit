import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/use_cases/word_association_manager.dart';

void main() {
  group('AppStrings: associazioni tra lettere e parole', () {
    const texts = [
      AppStrings.associationsFirst,
      AppStrings.associationsSecond,
      AppStrings.associationsTable,
      AppStrings.associationsTableTitle,
      AppStrings.associationsTableHint,
      AppStrings.associationsWordLabel,
      AppStrings.associationsWordHint,
      AppStrings.associationsSave,
      AppStrings.associationsSaved,
      AppStrings.associationsCleared,
      AppStrings.associationsNotPersisted,
      AppStrings.associationsTooLong,
      AppStrings.associationsUnavailable,
      AppStrings.associationsRetry,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i pulsanti e le istruzioni sono all'infinito", () {
      expect(AppStrings.associationsSave, startsWith('Salvare'));
      expect(AppStrings.associationsWordHint, startsWith('Lasciare'));
      expect(AppStrings.associationsTableHint, contains('Toccare'));
      expect(AppStrings.associationsRetry, startsWith('Riprovare'));
    });

    test('i testi non hanno il trattino lungo né la barra verticale', () {
      final dash = String.fromCharCode(0x2014);

      for (final text in texts) {
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });

    test('il titolo della sezione è quello del piano', () {
      expect(AppStrings.sectionAssociations, 'Associazioni');
    });

    test('il testo della parola troppo lunga dice il limite', () {
      expect(
        AppStrings.associationsTooLong,
        contains('${WordAssociations.maxWordLength}'),
      );
    });
  });

  group('AppStrings: conteggio, facce e coppia', () {
    test('il conteggio dice le compilate su tutte', () {
      expect(AppStrings.associationsCount(12, 576), 'Compilate: 12 su 576');
      expect(AppStrings.associationsCount(0, 576), 'Compilate: 0 su 576');
    });

    test("ogni faccia si nomina con la prima e l'ultima lettera", () {
      expect(
        [
          for (final face in LetterFace.values)
            AppStrings.associationsFaceLabel(face),
        ],
        ['A-D', 'E-H', 'I-L', 'M-P', 'Q-T', 'U-X'],
      );
    });

    test('la coppia si scrive con uno spazio in mezzo', () {
      expect(AppStrings.associationsPair(LetterPair('W', 'F')), 'W F');
      expect(AppStrings.associationsPair(LetterPair('A', 'A')), 'A A');
    });
  });

  group('AppStrings: esito della scrittura', () {
    test('ogni esito ha un testo e i testi sono diversi', () {
      final results = [
        for (final result in WordAssociationSaveResult.values)
          AppStrings.associationsSaveResult(result),
      ];

      expect(results, everyElement(isNotEmpty));
      expect(results.toSet(), hasLength(results.length));
    });

    test('i testi sono quelli degli esiti', () {
      expect(
        AppStrings.associationsSaveResult(WordAssociationSaveResult.saved),
        AppStrings.associationsSaved,
      );
      expect(
        AppStrings.associationsSaveResult(WordAssociationSaveResult.cleared),
        AppStrings.associationsCleared,
      );
      expect(
        AppStrings.associationsSaveResult(
          WordAssociationSaveResult.notPersisted,
        ),
        AppStrings.associationsNotPersisted,
      );
      expect(
        AppStrings.associationsSaveResult(WordAssociationSaveResult.tooLong),
        AppStrings.associationsTooLong,
      );
    });

    test('gli esiti non hanno il trattino lungo né la barra verticale', () {
      final dash = String.fromCharCode(0x2014);

      for (final result in WordAssociationSaveResult.values) {
        final text = AppStrings.associationsSaveResult(result);
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });
  });
}
