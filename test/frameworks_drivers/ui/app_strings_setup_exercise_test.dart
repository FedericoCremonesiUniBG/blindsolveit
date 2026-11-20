import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

void main() {
  group('AppStrings: esercizio sulle setup moves', () {
    const texts = [
      AppStrings.setupExerciseOpen,
      AppStrings.setupExerciseTitle,
      AppStrings.setupExercisePrompt,
      AppStrings.setupExerciseWaiting,
      AppStrings.setupExerciseCubeNotConnected,
      AppStrings.setupExerciseCheck,
      AppStrings.setupExerciseRetry,
      AppStrings.setupExerciseReveal,
      AppStrings.setupExerciseNext,
      AppStrings.setupExerciseNone,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i pulsanti e le istruzioni sono all'infinito", () {
      expect(AppStrings.setupExerciseOpen, startsWith('Esercitarsi'));
      expect(AppStrings.setupExercisePrompt, startsWith('Eseguire'));
      expect(AppStrings.setupExerciseWaiting, startsWith('Eseguire'));
      expect(AppStrings.setupExerciseCheck, startsWith('Controllare'));
      expect(AppStrings.setupExerciseRetry, startsWith('Ricominciare'));
      expect(AppStrings.setupExerciseReveal, startsWith('Mostrare'));
      expect(AppStrings.setupExerciseHold('Bianco'), startsWith('Tenere'));
    });

    test('i testi non hanno il trattino lungo né la barra verticale', () {
      final dash = String.fromCharCode(0x2014);
      final all = [
        ...texts,
        AppStrings.setupExerciseScore(0, 0),
        AppStrings.setupExerciseScore(3, 5),
        AppStrings.setupExerciseHold('Bianco in alto, verde davanti'),
        AppStrings.setupExercisePerformed("R U R'"),
        AppStrings.setupExerciseMoveCount(0),
        AppStrings.setupExerciseMoveCount(1),
        AppStrings.setupExerciseMoveCount(5),
        AppStrings.setupExerciseHeading(1),
        AppStrings.setupExerciseHeading(3),
        for (final outcome in ExerciseOutcome.values)
          AppStrings.setupExerciseResult(outcome),
      ];

      for (final text in all) {
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });
  });

  group('AppStrings: nome della voce nella domanda', () {
    test('una scorciatoia si chiede senza la variante', () {
      const first = SetupMovesEntry.edgeShortcut('A', 0);
      const second = SetupMovesEntry.edgeShortcut('A', 1);

      expect(AppStrings.setupExerciseLabel(first), 'Scorciatoia, lettera A');
      expect(AppStrings.setupExerciseLabel(second), 'Scorciatoia, lettera A');
    });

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
        SetupMovesEntry.edgeShortcut('C', 0),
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

    test('la riga delle mosse eseguite le riporta', () {
      expect(
        AppStrings.setupExercisePerformed("R U R'"),
        "Mosse eseguite: R U R'",
      );
    });

    test('il conto delle mosse eseguite usa il singolare per una', () {
      expect(AppStrings.setupExerciseMoveCount(0), '0 mosse');
      expect(AppStrings.setupExerciseMoveCount(1), '1 mossa');
      expect(AppStrings.setupExerciseMoveCount(5), '5 mosse');
    });

    test("l'intestazione delle mosse in uso dice se ognuna vale", () {
      expect(AppStrings.setupExerciseHeading(1), 'Mosse in uso:');
      expect(AppStrings.setupExerciseHeading(2), contains('una qualsiasi'));
      expect(AppStrings.setupExerciseHeading(3), contains('una qualsiasi'));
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

    test('una risposta sbagliata o mostrata non dice giusto', () {
      expect(
        AppStrings.setupExerciseResult(ExerciseOutcome.wrong),
        isNot(startsWith('Giusto')),
      );
      expect(
        AppStrings.setupExerciseResult(ExerciseOutcome.revealed),
        isNot(startsWith('Giusto')),
      );
    });
  });
}
