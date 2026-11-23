import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

void main() {
  group('AppStrings: esercizio sulle setup moves', () {
    const texts = [
      AppStrings.setupExerciseOpen,
      AppStrings.setupExerciseTitle,
      AppStrings.setupExerciseChoicePrompt,
      AppStrings.setupExerciseWaiting,
      AppStrings.setupExerciseCubeNotConnected,
      AppStrings.setupExerciseCheck,
      AppStrings.setupExerciseRetry,
      AppStrings.setupExerciseReveal,
      AppStrings.setupExerciseNext,
      AppStrings.setupExerciseNone,
      AppStrings.setupExercisePerformedHeading,
      AppStrings.setupExerciseNoMovesPerformed,
      AppStrings.setupExerciseConvention,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i pulsanti e le istruzioni sono all'infinito", () {
      expect(AppStrings.setupExerciseOpen, startsWith('Esercitarsi'));
      expect(AppStrings.setupExerciseChoicePrompt, startsWith('Scegliere'));
      expect(AppStrings.setupExerciseWaiting, startsWith('Eseguire'));
      expect(AppStrings.setupExerciseCheck, startsWith('Controllare'));
      expect(AppStrings.setupExerciseRetry, startsWith('Cancellare'));
      expect(AppStrings.setupExerciseReveal, startsWith('Rinunciare'));
      expect(AppStrings.setupExerciseHold('Bianco'), startsWith('Tenere'));
      for (final category in ExerciseCategory.values) {
        final prompt = AppStrings.setupExercisePrompt(category);
        expect(prompt, startsWith('Eseguire'));
      }
    });

    test('i due pulsanti dei comandi hanno i testi chiesti', () {
      expect(AppStrings.setupExerciseRetry, 'Cancellare le mosse');
      expect(
        AppStrings.setupExerciseReveal,
        'Rinunciare: mostrare la soluzione',
      );
    });

    test('i testi non hanno il trattino lungo né la barra verticale', () {
      final dash = String.fromCharCode(0x2014);
      final all = [
        ...texts,
        AppStrings.setupExerciseScore(0, 0),
        AppStrings.setupExerciseScore(3, 5),
        AppStrings.setupExerciseHold('Bianco in alto, verde davanti'),
        AppStrings.setupExerciseMoveCount(0),
        AppStrings.setupExerciseMoveCount(1),
        AppStrings.setupExerciseMoveCount(5),
        AppStrings.setupExerciseSavedHeading(1),
        AppStrings.setupExerciseSavedHeading(3),
        AppStrings.setupExerciseLine(null, "R U R'"),
        for (final part in BlockPart.values)
          AppStrings.setupExerciseLine(part, "R U R'"),
        for (final category in ExerciseCategory.values) ...[
          AppStrings.setupExerciseCategory(category),
          AppStrings.setupExerciseCategoryHint(category),
          AppStrings.setupExerciseScreenTitle(category),
          AppStrings.setupExercisePrompt(category),
        ],
        for (final outcome in ExerciseOutcome.values)
          AppStrings.setupExerciseResult(outcome),
      ];

      for (final text in all) {
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });
  });

  group("AppStrings: ambiti dell'esercizio", () {
    test('ogni ambito ha il suo nome', () {
      expect(
        AppStrings.setupExerciseCategory(ExerciseCategory.edges),
        'Spigoli',
      );
      expect(
        AppStrings.setupExerciseCategory(ExerciseCategory.corners),
        'Angoli',
      );
      expect(
        AppStrings.setupExerciseCategory(ExerciseCategory.algorithms),
        'Soli algoritmi',
      );
    });

    test('per ogni ambito i nomi, le spiegazioni e i titoli sono diversi', () {
      final categories = ExerciseCategory.values;
      for (final text in [
        AppStrings.setupExerciseCategory,
        AppStrings.setupExerciseCategoryHint,
        AppStrings.setupExerciseScreenTitle,
      ]) {
        final texts = [for (final category in categories) text(category)];

        expect(texts, everyElement(isNotEmpty));
        expect(texts.toSet(), hasLength(categories.length));
      }
    });

    test('il titolo della schermata dice anche che cosa si esercita', () {
      expect(
        AppStrings.setupExerciseScreenTitle(ExerciseCategory.edges),
        'Esercizio sulle mosse: spigoli',
      );
      expect(
        AppStrings.setupExerciseScreenTitle(ExerciseCategory.algorithms),
        'Esercizio sulle mosse: soli algoritmi',
      );
    });

    test('per le lettere si chiede lo scambio completo', () {
      for (final category in [
        ExerciseCategory.edges,
        ExerciseCategory.corners,
      ]) {
        final prompt = AppStrings.setupExercisePrompt(category);

        expect(prompt, 'Eseguire lo scambio completo di:');
      }
    });

    test("per i soli algoritmi si chiede l'algoritmo", () {
      expect(
        AppStrings.setupExercisePrompt(ExerciseCategory.algorithms),
        "Eseguire l'algoritmo:",
      );
    });

    test('le frasi della schermata della domanda sono brevi', () {
      expect(AppStrings.setupExerciseWaiting.length, lessThanOrEqualTo(40));
      expect(
        AppStrings.setupExerciseCubeNotConnected.length,
        lessThanOrEqualTo(60),
      );
      for (final category in ExerciseCategory.values) {
        final prompt = AppStrings.setupExercisePrompt(category);

        expect(prompt.length, lessThanOrEqualTo(40), reason: prompt);
      }
    });

    test('la frase di attesa non spiega le alternative', () {
      expect(AppStrings.setupExerciseWaiting, 'Eseguire le mosse sul cubo.');
      expect(
        AppStrings.setupExerciseWaiting.toLowerCase(),
        isNot(contains('scorciatoia')),
      );
    });

    test("l'avviso del cubo non connesso dice dove connetterlo", () {
      expect(
        AppStrings.setupExerciseCubeNotConnected,
        'Cubo non connesso: connetterlo dalla schermata iniziale.',
      );
    });

    test('la spiegazione degli spigoli nomina le scorciatoie', () {
      final hint = AppStrings.setupExerciseCategoryHint(ExerciseCategory.edges);

      expect(hint, contains('scorciatoia'));
    });
  });

  group('AppStrings: nome della voce nella domanda', () {
    test('la parità si chiede senza la variante', () {
      const first = SetupMovesEntry.parityAlgorithm(0);
      const last = SetupMovesEntry.parityAlgorithm(2);

      expect(AppStrings.setupExerciseLabel(first), 'Parità');
      expect(AppStrings.setupExerciseLabel(last), 'Parità');
    });

    test('nessun nome della domanda parla di varianti', () {
      const entries = [
        SetupMovesEntry.edgeSetup('L'),
        SetupMovesEntry.cornerSetup('V'),
        SetupMovesEntry.edgeAlgorithm(),
        SetupMovesEntry.cornerAlgorithm(),
        SetupMovesEntry.parityAlgorithm(1),
      ];

      for (final entry in entries) {
        final label = AppStrings.setupExerciseLabel(entry);
        expect(label.toLowerCase(), isNot(contains('variante')), reason: label);
      }
    });

    test('gli altri tipi hanno lo stesso nome della lista', () {
      const entries = [
        SetupMovesEntry.edgeSetup('L'),
        SetupMovesEntry.cornerSetup('V'),
        SetupMovesEntry.edgeAlgorithm(),
        SetupMovesEntry.cornerAlgorithm(),
      ];

      for (final entry in entries) {
        expect(
          AppStrings.setupExerciseLabel(entry),
          AppStrings.setupMovesEntryLabel(entry),
        );
      }
    });
  });

  group('AppStrings: punteggio, mosse e risposte', () {
    test('senza risposte il punteggio lo dice', () {
      expect(AppStrings.setupExerciseScore(0, 0), 'Nessuna risposta ancora');
    });

    test('con risposte il punteggio dice le giuste su quante', () {
      expect(AppStrings.setupExerciseScore(3, 5), 'Giuste: 3 su 5');
      expect(AppStrings.setupExerciseScore(0, 2), 'Giuste: 0 su 2');
    });

    test('il conto delle mosse eseguite usa il singolare per una', () {
      expect(AppStrings.setupExerciseMoveCount(0), '0 mosse');
      expect(AppStrings.setupExerciseMoveCount(1), '1 mossa');
      expect(AppStrings.setupExerciseMoveCount(5), '5 mosse');
    });

    test("l'intestazione delle mosse salvate dice se vale ogni modo", () {
      expect(AppStrings.setupExerciseSavedHeading(1), 'Mosse salvate in app');
      for (final count in [2, 3]) {
        final heading = AppStrings.setupExerciseSavedHeading(count);

        expect(heading, contains('uno qualsiasi'));
      }
    });

    test('le due intestazioni del resoconto sono quelle chieste', () {
      const performed = AppStrings.setupExercisePerformedHeading;

      expect(performed, 'Mosse eseguite sul cubo');
      expect(AppStrings.setupExerciseSavedHeading(1), 'Mosse salvate in app');
    });

    test('una riga con la parte usa i nomi della revisione della solve', () {
      expect(AppStrings.setupExerciseLine(BlockPart.setup, "L'"), "Setup: L'");
      expect(
        AppStrings.setupExerciseLine(BlockPart.algorithm, 'R U'),
        'Algoritmo: R U',
      );
      final undo = AppStrings.setupExerciseLine(BlockPart.undo, 'L');
      expect(undo, 'Undo setup: L');
    });

    test('una riga senza parte è solo le mosse', () {
      expect(AppStrings.setupExerciseLine(null, "R U R'"), "R U R'");
    });

    test('la nota sulla convenzione dice che le liste coincidono', () {
      expect(AppStrings.setupExerciseConvention, contains('coincidono'));
      expect(AppStrings.setupExerciseConvention, contains('convenzione'));
    });

    test('la riga della presa nomina i colori', () {
      expect(
        AppStrings.setupExerciseHold('Bianco in alto, verde davanti'),
        'Tenere il cubo così: Bianco in alto, verde davanti.',
      );
    });

    test('ogni esito ha un testo e i testi sono diversi', () {
      final results = [
        for (final outcome in ExerciseOutcome.values)
          AppStrings.setupExerciseResult(outcome),
      ];

      expect(results, hasLength(ExerciseOutcome.values.length));
      expect(results, everyElement(isNotEmpty));
      expect(results.toSet(), hasLength(results.length));
    });

    test('il testo di una risposta giusta dice giusto', () {
      expect(
        AppStrings.setupExerciseResult(ExerciseOutcome.correct),
        startsWith('Giusto'),
      );
    });

    test('il testo di una risposta sbagliata dice solo sbagliato', () {
      expect(
        AppStrings.setupExerciseResult(ExerciseOutcome.wrong),
        'Sbagliato.',
      );
    });

    test('i testi del giusto e del sbagliato sono brevi', () {
      for (final outcome in [ExerciseOutcome.correct, ExerciseOutcome.wrong]) {
        final text = AppStrings.setupExerciseResult(outcome);

        expect(text.length, lessThanOrEqualTo(12), reason: text);
      }
    });

    test('una risposta mostrata non dice giusto', () {
      expect(
        AppStrings.setupExerciseResult(ExerciseOutcome.revealed),
        isNot(startsWith('Giusto')),
      );
    });

    test('la soluzione mostrata conta come sbagliata', () {
      expect(
        AppStrings.setupExerciseResult(ExerciseOutcome.revealed),
        'Soluzione mostrata: la domanda conta come sbagliata.',
      );
    });

    test('pulsante ed esito parlano entrambi di soluzione', () {
      final button = AppStrings.setupExerciseReveal.toLowerCase();
      final result = AppStrings.setupExerciseResult(ExerciseOutcome.revealed);

      expect(button, contains('soluzione'));
      expect(result.toLowerCase(), contains('soluzione'));
    });
  });
}
