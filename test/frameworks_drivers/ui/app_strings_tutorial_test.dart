import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

import '../../fixtures/move_text.dart';

/// Il trattino lungo, scritto con il suo codice per non averlo nel file.
final _dash = String.fromCharCode(0x2014);

void main() {
  final steps = ContentService().tutorialSteps;

  group('AppStrings: tutorial, testi fissi', () {
    const texts = [
      AppStrings.tutorialTitle,
      AppStrings.tutorialPrevious,
      AppStrings.tutorialNext,
      AppStrings.tutorialFlatNetTitle,
      AppStrings.tutorialFlatNetHint,
      AppStrings.tutorialMovesTitle,
      AppStrings.tutorialNoMoves,
      AppStrings.tutorialDefaultsNote,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i pulsanti sono nominali e le istruzioni sono all'infinito", () {
      expect(AppStrings.tutorialPrevious, startsWith('Passo'));
      expect(AppStrings.tutorialNext, startsWith('Passo'));
      expect(AppStrings.tutorialNoMoves, contains('guardare'));
    });

    test('il numero del passo', () {
      expect(AppStrings.tutorialStepOf(1, 10), 'Passo 1 di 10');
      expect(AppStrings.tutorialStepOf(10, 10), 'Passo 10 di 10');
    });

    test('la sezione Guida ha titolo e descrizione', () {
      expect(AppStrings.sectionGuide, 'Guida');
      expect(AppStrings.sectionGuideHint, isNotEmpty);
    });
  });

  group('AppStrings: tutorial, titoli dei passi', () {
    /// Un passo dello scramble [scramble] su [topic] con le parti di [kind],
    /// una per ogni lettera di [letters], ognuna con il suo setup.
    TutorialStep stepOf(
      TutorialTopic topic,
      BlockKind kind,
      List<String> letters, {
      int? scramble = 1,
    }) {
      return TutorialStep(
        topic: topic,
        start: CubeState.solved,
        scramble: scramble,
        parts: [
          for (final letter in letters)
            TutorialPart(
              kind: kind,
              part: BlockPart.setup,
              letter: letter,
              moves: readMoves('R'),
            ),
        ],
      );
    }

    test('ogni passo ha un titolo, e sono tutti diversi', () {
      final titles = [
        for (final step in steps) AppStrings.tutorialStepTitle(step),
      ];

      expect(titles, hasLength(10));
      expect(titles, everyElement(isNotEmpty));
      expect(titles.toSet(), hasLength(10));
    });

    test('i titoli dei passi veri dicono scramble e azione', () {
      expect(
        [for (final step in steps) AppStrings.tutorialStepTitle(step)],
        [
          'Le lettere e i buffer',
          'Scramble 1 - Memo di spigoli e angoli',
          'Scramble 1 - Setup spigolo L',
          'Scramble 1 - Scambio spigolo L',
          'Scramble 1 - Undo setup spigolo L',
          'Scramble 1 - Setup, scambio e undo setup spigolo R',
          'Scramble 1 - Setup, scambio e undo setup angoli W e D',
          'Scramble 2 - Setup, scambio e undo setup spigolo L',
          'Scramble 2 - Parità',
          'Scramble 2 - Setup, scambio e undo setup angolo W',
        ],
      );
    });

    test('il passo sul cubo risolto non ha lo scramble', () {
      final title = AppStrings.tutorialStepTitle(steps[0]);

      expect(title, isNot(contains('Scramble')));
    });

    test('tutti gli altri passi cominciano con lo scramble', () {
      for (var i = 1; i < steps.length; i++) {
        final title = AppStrings.tutorialStepTitle(steps[i]);

        expect(title, startsWith('Scramble ${steps[i].scramble} - '));
      }
    });

    test('con una lettera dice il pezzo al singolare', () {
      final edge = stepOf(TutorialTopic.setup, BlockKind.edge, ['L']);
      final corner = stepOf(TutorialTopic.setup, BlockKind.corner, ['J']);

      final edgeTitle = AppStrings.tutorialStepTitle(edge);
      final cornerTitle = AppStrings.tutorialStepTitle(corner);

      expect(edgeTitle, 'Scramble 1 - Setup spigolo L');
      expect(cornerTitle, 'Scramble 1 - Setup angolo J');
    });

    test('con più lettere dice il pezzo al plurale e le unisce con e', () {
      final two = stepOf(TutorialTopic.corners, BlockKind.corner, ['J', 'T']);
      final three = stepOf(TutorialTopic.repeat, BlockKind.edge, [
        'L',
        'R',
        'A',
      ]);

      expect(
        AppStrings.tutorialStepTitle(two),
        'Scramble 1 - Setup, scambio e undo setup angoli J e T',
      );
      expect(
        AppStrings.tutorialStepTitle(three),
        'Scramble 1 - Setup, scambio e undo setup spigoli L, R e A',
      );
    });

    test('una lettera ripetuta nelle parti si dice una volta sola', () {
      final step = stepOf(TutorialTopic.swap, BlockKind.edge, ['L', 'L']);

      final title = AppStrings.tutorialStepTitle(step);

      expect(title, 'Scramble 1 - Scambio spigolo L');
    });

    test('il numero dello scramble è quello del passo', () {
      final step = stepOf(TutorialTopic.undo, BlockKind.corner, [
        'J',
      ], scramble: 2);

      expect(
        AppStrings.tutorialStepTitle(step),
        'Scramble 2 - Undo setup angolo J',
      );
    });
  });

  group('AppStrings: tutorial, nomi delle parti', () {
    /// Il nome di una parte di mosse di tipo [kind] e ruolo [role].
    String label(BlockKind kind, BlockPart role, [String? letter]) {
      return AppStrings.tutorialPartLabel(
        TutorialPart(
          kind: kind,
          part: role,
          moves: readMoves('R'),
          letter: letter,
        ),
      );
    }

    test('spigoli: setup, T-perm e annullamento, con la lettera', () {
      expect(label(BlockKind.edge, BlockPart.setup, 'L'), 'Setup, lettera L');
      expect(
        label(BlockKind.edge, BlockPart.algorithm, 'L'),
        'T-perm, lettera L',
      );
      expect(
        label(BlockKind.edge, BlockPart.undo, 'L'),
        'Annullamento del setup, lettera L',
      );
    });

    test('angoli: setup, Y-perm ridotta e annullamento, con la lettera', () {
      expect(label(BlockKind.corner, BlockPart.setup, 'J'), 'Setup, lettera J');
      expect(
        label(BlockKind.corner, BlockPart.algorithm, 'J'),
        'Y-perm ridotta, lettera J',
      );
      expect(
        label(BlockKind.corner, BlockPart.undo, 'J'),
        'Annullamento del setup, lettera J',
      );
    });

    test('la parità non ha lettera', () {
      expect(label(BlockKind.parity, BlockPart.algorithm), 'Ra-perm (parità)');
    });

    test('senza lettera il nome è solo quello della parte', () {
      expect(label(BlockKind.edge, BlockPart.setup), 'Setup');
    });

    test('le parti dei passi veri hanno tutte un nome', () {
      for (final step in steps) {
        for (final stepPart in step.parts) {
          expect(AppStrings.tutorialPartLabel(stepPart), isNotEmpty);
        }
      }
    });
  });

  group('AppStrings: tutorial, testi dei passi', () {
    test('ogni passo ha un testo, e sono tutti diversi', () {
      final texts = [for (final step in steps) AppStrings.tutorialText(step)];

      expect(texts, hasLength(10));
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(10));
    });

    test('i testi non hanno il trattino lungo né la barra verticale', () {
      for (final step in steps) {
        final text = AppStrings.tutorialText(step);

        expect(text, isNot(contains(_dash)));
        expect(text, isNot(contains('|')));
      }
      for (final step in steps) {
        expect(AppStrings.tutorialStepTitle(step), isNot(contains(_dash)));
      }
      expect(AppStrings.tutorialDefaultsNote, isNot(contains(_dash)));
    });

    test('il primo passo dice i due buffer e li dà in evidenza', () {
      final text = AppStrings.tutorialText(steps[0]);

      expect(text, contains('UR'));
      expect(text, contains('LBU'));
      expect(text, contains('in evidenza'));
    });

    test('il passo del buffer dice le memo degli spigoli e degli angoli', () {
      final text = AppStrings.tutorialText(steps[1]);

      expect(text, contains(steps[1].edgeMemo.join(', ')));
      expect(text, contains(steps[1].cornerMemo.join(', ')));
    });

    test('il passo del buffer dice quali sticker sono in evidenza', () {
      final step = steps[1];
      final text = AppStrings.tutorialText(step);

      expect(text, contains('Nel buffer degli spigoli'));
      expect(text, contains('Nel buffer degli angoli'));
      expect(text, contains('lo sticker ${step.cornerMemo.first}'));
      expect(text, contains('posto ${step.cornerMemo.first}'));
      expect(text, contains('In evidenza ci sono gli sticker toccati dai due'));
      expect(text, contains('il buffer e i posti delle lettere della memo'));
    });

    test('il passo del setup dice le mosse del setup e il posto', () {
      final setup = steps[2].parts.single;
      final text = AppStrings.tutorialText(steps[2]);

      expect(text, contains(setup.moves.join(' ')));
      expect(text, contains('posto ${setup.letter}'));
    });

    test('il passo dello scambio dice la T-perm', () {
      final algorithm = steps[3].parts.single;

      expect(
        AppStrings.tutorialText(steps[3]),
        contains(algorithm.moves.join(' ')),
      );
      expect(AppStrings.tutorialText(steps[3]), contains('T-perm'));
    });

    test("il passo dell'annullamento dice le mosse che annullano il setup", () {
      final undo = steps[4].parts.single;

      expect(AppStrings.tutorialText(steps[4]), contains(undo.moves.join(' ')));
    });

    test('il passo delle altre lettere dice il setup della seconda', () {
      final setup = steps[5].parts.firstWhere(
        (part) => part.part == BlockPart.setup,
      );

      expect(
        AppStrings.tutorialText(steps[5]),
        contains(setup.moves.join(' ')),
      );
    });

    test('il passo degli angoli parla di E, V e della Y-perm', () {
      final text = AppStrings.tutorialText(steps[6]);

      expect(text, contains('LBU'));
      expect(text, contains('DFR'));
      expect(text, contains('Y-perm'));
      expect(text, contains(steps[6].cornerMemo.join(', ')));
    });

    test('il passo degli effetti collaterali parla degli angoli UBR e URF', () {
      final text = AppStrings.tutorialText(steps[7]);

      expect(text, contains('UBR'));
      expect(text, contains('URF'));
      expect(text, contains(steps[7].edgeMemo.join(', ')));
    });

    test('il passo della parità dice la Ra-perm', () {
      final parity = steps[8].parts.single;
      final text = AppStrings.tutorialText(steps[8]);

      expect(parity.kind, BlockKind.parity);
      expect(text, contains(parity.moves.join(' ')));
      expect(text, contains('Ra-perm'));
    });

    test("l'ultimo passo dice la lettera degli angoli e il cubo risolto", () {
      final text = AppStrings.tutorialText(steps[9]);

      expect(text, contains(steps[9].cornerMemo.join(', ')));
      expect(text, contains('Y-perm'));
      expect(text, contains('risolto'));
    });

    test('il passo degli effetti collaterali dice che cosa è in evidenza', () {
      final text = AppStrings.tutorialText(steps[7]);

      expect(text, contains('evidenza'));
      expect(text, contains('sticker degli spigoli'));
      expect(text, contains('angoli interi UBR e URF'));
    });

    test("l'ultimo passo dice che cosa è in evidenza", () {
      final text = AppStrings.tutorialText(steps[9]);

      expect(text, contains('evidenza'));
      expect(text, contains('sticker degli angoli'));
      expect(text, contains('spigoli interi UB e UL'));
    });

    test('i passi del secondo esempio dicono che è un altro scramble', () {
      expect(AppStrings.tutorialText(steps[7]), contains('altro scramble'));
    });

    test('il primo passo dice che la lettera segue lo sticker', () {
      final text = AppStrings.tutorialText(steps[0]);

      expect(text, contains('lo segue'));
      expect(text, contains('non sono in ordine'));
    });

    test('il suggerimento dello sviluppo piatto dice come si muovono', () {
      expect(AppStrings.tutorialFlatNetHint, contains('stanno sugli sticker'));
      expect(AppStrings.tutorialFlatNetHint, contains('si sposta con lui'));
    });
  });
}
