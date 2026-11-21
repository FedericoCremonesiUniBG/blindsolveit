import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';

void main() {
  group('AppStrings: esercizio sulle associazioni', () {
    const texts = [
      AppStrings.associationsDeselect,
      AppStrings.associationsExerciseOpen,
      AppStrings.associationsExerciseTitle,
      AppStrings.associationsExerciseChoicePrompt,
      AppStrings.associationsExerciseRight,
      AppStrings.associationsExerciseWrong,
      AppStrings.associationsExerciseNone,
      AppStrings.associationsExerciseManyPairs,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i pulsanti e le istruzioni sono all'infinito", () {
      expect(AppStrings.associationsDeselect, 'Deselezionare le lettere');
      expect(AppStrings.associationsExerciseOpen, 'Esercitarsi');
      expect(
        AppStrings.associationsExerciseChoicePrompt,
        startsWith('Scegliere'),
      );
      expect(AppStrings.associationsExerciseNone, startsWith('Compilare'));
    });

    test('la valutazione dice Giusto e Sbagliato', () {
      expect(AppStrings.associationsExerciseRight, 'Giusto');
      expect(AppStrings.associationsExerciseWrong, 'Sbagliato');
    });

    test('i testi non hanno il trattino lungo né la barra verticale', () {
      final dash = String.fromCharCode(0x2014);

      for (final text in texts) {
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });
  });

  group("AppStrings: versi dell'esercizio", () {
    test('ogni verso ha un nome, una spiegazione e un pulsante', () {
      for (final direction in AssociationDirection.values) {
        expect(AppStrings.associationsExerciseDirection(direction), isNotEmpty);
        expect(
          AppStrings.associationsExerciseDirectionHint(direction),
          isNotEmpty,
        );
        expect(AppStrings.associationsExerciseReveal(direction), isNotEmpty);
      }
    });

    test('i nomi dei due versi sono quelli attesi e diversi', () {
      expect(
        AppStrings.associationsExerciseDirection(
          AssociationDirection.pairToWord,
        ),
        'Dalla coppia alla parola',
      );
      expect(
        AppStrings.associationsExerciseDirection(
          AssociationDirection.wordToPair,
        ),
        'Dalla parola alla coppia',
      );
    });

    test('le spiegazioni e i pulsanti dei due versi sono diversi', () {
      final hints = {
        for (final direction in AssociationDirection.values)
          AppStrings.associationsExerciseDirectionHint(direction),
      };
      final reveals = {
        for (final direction in AssociationDirection.values)
          AppStrings.associationsExerciseReveal(direction),
      };

      expect(hints, hasLength(2));
      expect(reveals, hasLength(2));
    });

    test('il pulsante dice che cosa si mostra', () {
      expect(
        AppStrings.associationsExerciseReveal(AssociationDirection.pairToWord),
        'Mostrare la parola',
      );
      expect(
        AppStrings.associationsExerciseReveal(AssociationDirection.wordToPair),
        'Mostrare la coppia',
      );
    });

    test("le spiegazioni sono all'infinito", () {
      expect(
        AppStrings.associationsExerciseDirectionHint(
          AssociationDirection.pairToWord,
        ),
        contains('ricordare'),
      );
      expect(
        AppStrings.associationsExerciseDirectionHint(
          AssociationDirection.wordToPair,
        ),
        contains('ricordare'),
      );
    });

    test('nessun testo dei versi ha il trattino lungo o la barra', () {
      final dash = String.fromCharCode(0x2014);

      for (final direction in AssociationDirection.values) {
        for (final text in [
          AppStrings.associationsExerciseDirection(direction),
          AppStrings.associationsExerciseDirectionHint(direction),
          AppStrings.associationsExerciseReveal(direction),
        ]) {
          expect(text, isNot(contains(dash)));
          expect(text, isNot(contains('|')));
        }
      }
    });
  });

  group("AppStrings: punteggio dell'esercizio sulle associazioni", () {
    test('senza risposte dice che non ce ne sono ancora', () {
      expect(
        AppStrings.associationsExerciseScore(0, 0),
        'Nessuna risposta ancora',
      );
    });

    test('con le risposte dice le giuste su quelle date', () {
      expect(AppStrings.associationsExerciseScore(3, 5), 'Giuste: 3 su 5');
      expect(AppStrings.associationsExerciseScore(0, 2), 'Giuste: 0 su 2');
      expect(AppStrings.associationsExerciseScore(1, 1), 'Giuste: 1 su 1');
    });
  });
}
