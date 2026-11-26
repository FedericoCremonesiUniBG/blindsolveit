import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';

void main() {
  group('AppStrings: setup moves e algoritmi', () {
    const texts = [
      AppStrings.setupMovesIntro,
      AppStrings.setupMovesNoMoves,
      AppStrings.setupMovesCustomized,
      AppStrings.setupMovesEditHint,
      AppStrings.setupMovesEmptyAllowed,
      AppStrings.setupMovesEmptyNotAllowed,
      AppStrings.setupMovesEmptyNotAllowedLetter,
      AppStrings.setupMovesUseDefault,
      AppStrings.setupMovesWriteWithCube,
      AppStrings.setupMovesSave,
      AppStrings.setupMovesSaved,
      AppStrings.setupMovesNotPersisted,
      AppStrings.setupMovesNotChanged,
      AppStrings.transcriptionUse,
      AppStrings.transcriptionUseHint,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i pulsanti e le istruzioni sono all'infinito", () {
      expect(AppStrings.setupMovesUseDefault, startsWith('Usare'));
      expect(AppStrings.setupMovesWriteWithCube, startsWith('Scrivere'));
      expect(AppStrings.setupMovesSave, startsWith('Salvare'));
      expect(AppStrings.transcriptionUse, startsWith('Inserire'));
      expect(AppStrings.setupMovesIntro, contains('Toccare'));
      expect(AppStrings.setupMovesEditHint, startsWith('Scrivere'));
    });

    test('i testi non hanno il trattino lungo né la barra verticale', () {
      final dash = String.fromCharCode(0x2014);

      for (final text in texts) {
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });

    test('il testo per una lettera dice che non è nel bersaglio', () {
      expect(
        AppStrings.setupMovesEmptyNotAllowedLetter,
        'Questa voce deve avere almeno una mossa: lo sticker non è nel '
        'bersaglio.',
      );
    });

    test('la riga sulle mosse vuote dipende dalla voce', () {
      const target = SetupMovesEntry.edgeSetup('D');
      const letter = SetupMovesEntry.cornerSetup('K');
      const algorithms = [
        SetupMovesEntry.edgeShortcut('A', 0),
        SetupMovesEntry.edgeAlgorithm(),
        SetupMovesEntry.cornerAlgorithm(),
        SetupMovesEntry.parityAlgorithm(0),
      ];

      expect(
        AppStrings.setupMovesEmptyNote(target, allowsEmpty: true),
        AppStrings.setupMovesEmptyAllowed,
      );
      expect(
        AppStrings.setupMovesEmptyNote(letter, allowsEmpty: false),
        AppStrings.setupMovesEmptyNotAllowedLetter,
      );
      for (final entry in algorithms) {
        expect(
          AppStrings.setupMovesEmptyNote(entry, allowsEmpty: false),
          AppStrings.setupMovesEmptyNotAllowed,
          reason: '$entry',
        );
      }
    });

    test('il titolo della sezione è quello del piano', () {
      expect(AppStrings.sectionAlgorithms, 'Setup moves e algoritmi');
    });
  });

  group('AppStrings: sezioni e nomi delle voci', () {
    test('ogni ambito ha il titolo di una sezione e sono tre', () {
      final titles = {
        for (final category in ExerciseCategory.values)
          AppStrings.setupMovesSection(category),
      };

      expect(titles, hasLength(3));
      expect(titles, everyElement(isNotEmpty));
    });

    test("i titoli sono quelli della scelta dell'esercizio", () {
      for (final category in ExerciseCategory.values) {
        expect(
          AppStrings.setupMovesSection(category),
          AppStrings.setupExerciseCategory(category),
        );
      }
    });

    test('i titoli sono Spigoli, Angoli e Soli algoritmi', () {
      final titles = [
        for (final category in ExerciseCategory.values)
          AppStrings.setupMovesSection(category),
      ];

      expect(titles, ['Spigoli', 'Angoli', 'Soli algoritmi']);
    });

    test('il nome di un setup dice spigoli o angoli e la lettera', () {
      expect(
        AppStrings.setupMovesEntryLabel(const SetupMovesEntry.edgeSetup('L')),
        'Spigoli, lettera L',
      );
      expect(
        AppStrings.setupMovesEntryLabel(const SetupMovesEntry.cornerSetup('B')),
        'Angoli, lettera B',
      );
    });

    test('il nome degli algoritmi di scambio', () {
      expect(
        AppStrings.setupMovesEntryLabel(const SetupMovesEntry.edgeAlgorithm()),
        'Algoritmo degli spigoli',
      );
      expect(
        AppStrings.setupMovesEntryLabel(
          const SetupMovesEntry.cornerAlgorithm(),
        ),
        'Algoritmo degli angoli',
      );
    });

    test('le varianti si contano da 1', () {
      expect(
        AppStrings.setupMovesEntryLabel(
          const SetupMovesEntry.edgeShortcut('A', 0),
        ),
        'Scorciatoia, lettera A, variante 1',
      );
      expect(
        AppStrings.setupMovesEntryLabel(
          const SetupMovesEntry.parityAlgorithm(1),
        ),
        'Parità, variante 2',
      );
    });

    test('voci diverse hanno nomi diversi', () {
      const entries = [
        SetupMovesEntry.edgeSetup('L'),
        SetupMovesEntry.cornerSetup('L'),
        SetupMovesEntry.edgeShortcut('A', 0),
        SetupMovesEntry.edgeShortcut('A', 1),
        SetupMovesEntry.edgeAlgorithm(),
        SetupMovesEntry.cornerAlgorithm(),
        SetupMovesEntry.parityAlgorithm(0),
        SetupMovesEntry.parityAlgorithm(1),
      ];

      final labels = {
        for (final entry in entries) AppStrings.setupMovesEntryLabel(entry),
      };

      expect(labels, hasLength(entries.length));
    });
  });

  group('AppStrings: predefinito ed esito del salvataggio', () {
    test('la riga del predefinito scrive le mosse', () {
      expect(AppStrings.setupMovesDefaultLine("R U R'"), "Predefinito: R U R'");
    });

    test('la riga del predefinito vuoto dice nessuna mossa', () {
      expect(
        AppStrings.setupMovesDefaultLine(''),
        'Predefinito: ${AppStrings.setupMovesNoMoves}',
      );
    });

    test('un salvataggio riuscito e uno non riuscito hanno il loro testo', () {
      expect(
        AppStrings.setupMovesSaveResult(SetupMovesSaveResult.saved),
        AppStrings.setupMovesSaved,
      );
      expect(
        AppStrings.setupMovesSaveResult(SetupMovesSaveResult.notPersisted),
        AppStrings.setupMovesNotPersisted,
      );
    });

    test('gli altri esiti dicono che non è cambiato niente', () {
      for (final result in [
        SetupMovesSaveResult.empty,
        SetupMovesSaveResult.invalid,
        SetupMovesSaveResult.missing,
      ]) {
        expect(
          AppStrings.setupMovesSaveResult(result),
          AppStrings.setupMovesNotChanged,
          reason: result.name,
        );
      }
    });

    test('se non è salvato sul telefono il testo lo dice', () {
      expect(AppStrings.setupMovesNotPersisted, contains('non salvate'));
    });
  });
}
