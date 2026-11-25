import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/tutorial_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

// La schermata del tutorial con la vista girata, gli sticker che seguono i
// pezzi e le lettere dello sviluppo piatto (card #77). Passi: 0 le lettere, 2
// il setup (L', 1 mossa), 3 lo scambio (T-perm, 14 mosse).

void main() {
  /// Apre la schermata su uno schermo molto alto.
  Future<void> showScreen(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: TutorialScreen()));
  }

  /// La vista 3D della schermata.
  Cube3DRendererView viewOf(WidgetTester tester) =>
      tester.widget<Cube3DRendererView>(find.byType(Cube3DRendererView));

  /// Il renderer che la schermata dà alla vista 3D.
  Cube3DRenderer rendererOf(WidgetTester tester) => viewOf(tester).renderer;

  /// Le caselle in evidenza sul cubo 3D.
  Set<StickerCell>? highlightOf(WidgetTester tester) =>
      viewOf(tester).highlight;

  /// Le caselle in evidenza sullo sviluppo piatto.
  Set<StickerCell>? flatHighlightOf(WidgetTester tester) =>
      tester.widget<FlatNetView>(find.byType(FlatNetView)).highlight;

  /// Va al passo [index] con il pulsante del passo successivo.
  Future<void> goToStep(WidgetTester tester, int index) async {
    for (var i = 0; i < index; i++) {
      await tester.tap(find.byKey(tutorialNextKey));
      await tester.pump();
    }
  }

  /// Preme la rotazione della vista con la scritta [label], per esempio `x'`.
  Future<void> rotate(WidgetTester tester, String label) async {
    await tester.tap(find.byTooltip(AppStrings.viewRotate(label)));
    await tester.pump();
  }

  /// Fa scorrere un dito sul cubo 3D di [total] e ridisegna.
  Future<void> swipeOnCube(WidgetTester tester, Offset total) async {
    final cube = find.byType(Cube3DRendererView);
    await tester.ensureVisible(cube);
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(cube));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(total / 6);
    }
    await gesture.up();
    await tester.pump();
  }

  /// La lettera scritta sopra la casella [key] dello sviluppo piatto, o `null`.
  String? letterAt(WidgetTester tester, String key) {
    final texts = find.descendant(
      of: find.byKey(ValueKey(key)),
      matching: find.byType(Text),
    );
    return texts.evaluate().isEmpty
        ? null
        : tester.widget<Text>(texts.first).data;
  }

  /// Il pulsante del ripristino della vista.
  TextButton resetButton(WidgetTester tester) => tester.widget<TextButton>(
    find.widgetWithText(TextButton, AppStrings.viewReset),
  );

  group('TutorialScreen: rotazione della vista', () {
    testWidgets('ha i comandi per girare la vista, come la vista del cubo', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.byType(ViewRotationControls), findsOneWidget);
      expect(find.text(AppStrings.viewRotationTitle), findsOneWidget);
      for (final rotation in ViewRotationControls.rotations) {
        final label = ViewRotationControls.labelOf(rotation);

        expect(
          find.byTooltip(AppStrings.viewRotate(label)),
          findsOneWidget,
          reason: label,
        );
      }
    });

    testWidgets('la vista parte dritta e il ripristino non si può premere', (
      tester,
    ) async {
      await showScreen(tester);

      expect(rendererOf(tester).orientation, Orientation.standard);
      expect(resetButton(tester).onPressed, isNull);
    });

    testWidgets('una rotazione gira il cubo in 3D e abilita il ripristino', (
      tester,
    ) async {
      await showScreen(tester);

      await rotate(tester, 'x');

      expect(
        rendererOf(tester).orientation,
        Orientation.standard.rotated(RotationAxis.x, Turn.clockwise),
      );
      expect(resetButton(tester).onPressed, isNotNull);
    });

    testWidgets('uno scorrimento in alto sul cubo gira la vista come x', (
      tester,
    ) async {
      await showScreen(tester);

      await swipeOnCube(tester, const Offset(0, -90));

      expect(
        rendererOf(tester).orientation,
        Orientation.standard.rotated(RotationAxis.x, Turn.clockwise),
      );
      expect(resetButton(tester).onPressed, isNotNull);
    });

    testWidgets("uno scorrimento a destra sul cubo gira la vista come y'", (
      tester,
    ) async {
      await showScreen(tester);

      await swipeOnCube(tester, const Offset(90, 0));

      expect(
        rendererOf(tester).orientation,
        Orientation.standard.rotated(RotationAxis.y, Turn.counterclockwise),
      );
    });

    testWidgets("le rotazioni si sommano, nell'ordine in cui si premono", (
      tester,
    ) async {
      await showScreen(tester);

      await rotate(tester, 'x');
      await rotate(tester, 'y');
      await rotate(tester, "z'");

      final expected = Orientation.standard
          .rotated(RotationAxis.x, Turn.clockwise)
          .rotated(RotationAxis.y, Turn.clockwise)
          .rotated(RotationAxis.z, Turn.counterclockwise);
      expect(rendererOf(tester).orientation, expected);
    });

    testWidgets("il ripristino riporta la vista com'era", (tester) async {
      await showScreen(tester);
      await rotate(tester, 'y');

      await tester.tap(find.text(AppStrings.viewReset));
      await tester.pump();

      expect(rendererOf(tester).orientation, Orientation.standard);
      expect(resetButton(tester).onPressed, isNull);
    });

    testWidgets('con la vista girata gli sticker in evidenza la seguono', (
      tester,
    ) async {
      await showScreen(tester);
      expect(highlightOf(tester), {
        const StickerCell(Face.up, 5),
        const StickerCell(Face.left, 0),
      });

      await rotate(tester, 'x');

      // Con x lo sticker U5 si vede in B3 e lo sticker L0 in L6.
      expect(highlightOf(tester), {
        const StickerCell(Face.back, 3),
        const StickerCell(Face.left, 6),
      });
    });

    testWidgets('con y gli sticker in evidenza si vedono in U7 e B0', (
      tester,
    ) async {
      await showScreen(tester);

      await rotate(tester, 'y');

      expect(highlightOf(tester), {
        const StickerCell(Face.up, 7),
        const StickerCell(Face.back, 0),
      });
    });

    testWidgets('lo sviluppo piatto non gira con la vista', (tester) async {
      await showScreen(tester);
      final before = flatHighlightOf(tester);
      final letter = letterAt(tester, 'U5');

      await rotate(tester, 'x');
      await rotate(tester, 'z');

      expect(flatHighlightOf(tester), before);
      expect(letterAt(tester, 'U5'), letter);
    });

    testWidgets('la vista resta girata cambiando passo', (tester) async {
      await showScreen(tester);
      await rotate(tester, 'y');

      await goToStep(tester, 2);

      final turned = Orientation.standard.rotated(
        RotationAxis.y,
        Turn.clockwise,
      );
      expect(rendererOf(tester).orientation, turned);
      // Nel setup è in evidenza lo sticker F3, che con y si vede in L3.
      expect(highlightOf(tester), {const StickerCell(Face.left, 3)});
    });

    testWidgets('girare la vista non cambia il passo né le mosse', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 3);

      await rotate(tester, 'x');
      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        tester.widget<Text>(find.byKey(tutorialPositionKey)).data,
        AppStrings.reviewPosition(1, 14),
      );
      expect(
        tester.widget<Text>(find.byKey(tutorialStepKey)).data,
        AppStrings.tutorialStepOf(4, 10),
      );
    });
  });

  group('TutorialScreen: sticker che seguono i pezzi', () {
    testWidgets('con una mossa gli sticker in evidenza vanno dove i pezzi', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);
      expect(highlightOf(tester), {const StickerCell(Face.front, 3)});

      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // La mossa L' porta lo sticker F3 in U3.
      expect(highlightOf(tester), {const StickerCell(Face.up, 3)});
      expect(flatHighlightOf(tester), {const StickerCell(Face.up, 3)});
    });

    testWidgets('mentre la mossa gira il 3D ha ancora gli sticker di prima', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);

      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();

      expect(rendererOf(tester).isAnimating, isTrue);
      expect(highlightOf(tester), {const StickerCell(Face.front, 3)});
      // Lo sviluppo piatto è già nello stato dopo la mossa.
      expect(flatHighlightOf(tester), {const StickerCell(Face.up, 3)});

      await tester.pump(const Duration(milliseconds: 300));

      expect(rendererOf(tester).isAnimating, isFalse);
      expect(highlightOf(tester), {const StickerCell(Face.up, 3)});
    });

    testWidgets('nello scambio i due sticker si muovono con la T-perm', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 3);
      expect(highlightOf(tester), {
        const StickerCell(Face.up, 5),
        const StickerCell(Face.up, 3),
      });

      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // La prima mossa è R: lo sticker U5 va in B3, il bersaglio resta.
      expect(highlightOf(tester), {
        const StickerCell(Face.back, 3),
        const StickerCell(Face.up, 3),
      });
    });

    testWidgets('tornare indietro rimette gli sticker in evidenza di prima', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);
      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(tutorialBackKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(highlightOf(tester), {const StickerCell(Face.front, 3)});
    });

    testWidgets('con la vista girata una mossa porta gli sticker in vista', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);
      await rotate(tester, 'y');

      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // Lo sticker è in U3, che con y si vede in U1.
      expect(highlightOf(tester), {const StickerCell(Face.up, 1)});
    });
  });

  group('TutorialScreen: lettere nello sviluppo piatto', () {
    testWidgets('le lettere di Speffz stanno sopra gli sticker', (
      tester,
    ) async {
      await showScreen(tester);

      // B: spigolo UR (sticker U), E: angolo LBU (sticker L), L: FL (sticker
      // F), D: UL (sticker U), V: DFR (sticker D), C e J: URF (U e F).
      expect(letterAt(tester, 'U5'), 'B');
      expect(letterAt(tester, 'L0'), 'E');
      expect(letterAt(tester, 'F3'), 'L');
      expect(letterAt(tester, 'U3'), 'D');
      expect(letterAt(tester, 'D2'), 'V');
      expect(letterAt(tester, 'U8'), 'C');
      expect(letterAt(tester, 'F2'), 'J');
    });

    testWidgets('i centri non hanno lettera', (tester) async {
      await showScreen(tester);

      for (final face in Face.values) {
        expect(letterAt(tester, '${face.letter}4'), isNull);
      }
    });

    testWidgets('ci sono 48 lettere in ogni passo', (tester) async {
      await showScreen(tester);

      for (var step = 0; step < 10; step++) {
        final letters = find.descendant(
          of: find.byType(FlatNetView),
          matching: find.byType(Text),
        );

        expect(letters, findsNWidgets(48), reason: 'passo $step');

        if (step < 9) {
          await tester.tap(find.byKey(tutorialNextKey));
          await tester.pump();
        }
      }
    });

    testWidgets('a cubo mescolato la memo si legge sugli sticker', (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 1);

      // Nel buffer c'è lo sticker L, nel posto L lo sticker R. Per gli angoli
      // sono la W nel buffer e la D nel posto W.
      expect(letterAt(tester, 'U5'), 'L');
      expect(letterAt(tester, 'F3'), 'R');
      expect(letterAt(tester, 'L0'), 'W');
      expect(letterAt(tester, 'D8'), 'D');
    });

    testWidgets('dopo una mossa la lettera si sposta con lo sticker', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);
      expect(letterAt(tester, 'F3'), 'R');
      expect(letterAt(tester, 'U3'), 'D');

      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();

      // La mossa L' porta F3 in U3 e U3 in B5.
      expect(letterAt(tester, 'U3'), 'R');
      expect(letterAt(tester, 'B5'), 'D');
    });

    testWidgets("con il passo da capo le lettere tornano com'erano", (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);
      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();

      await tester.tap(find.byKey(tutorialRestartKey));
      await tester.pump();

      expect(letterAt(tester, 'F3'), 'R');
      expect(letterAt(tester, 'U3'), 'D');
    });

    testWidgets('le lettere non cambiano da un passo al successivo', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);
      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();

      await tester.tap(find.byKey(tutorialNextKey));
      await tester.pump();

      // Il passo dello scambio parte dove è finito il setup: lo sticker che
      // era in F3 è in U3 e ha ancora la sua lettera.
      expect(letterAt(tester, 'U3'), 'R');
      expect(letterAt(tester, 'U5'), 'L');
      expect(letterAt(tester, 'B5'), 'D');
    });

    testWidgets('la lettera ha un colore che si legge sullo sticker', (
      tester,
    ) async {
      await showScreen(tester);

      final text = tester.widget<Text>(
        find.descendant(
          of: find.byKey(const ValueKey('U5')),
          matching: find.byType(Text),
        ),
      );

      // Gli sticker di U sono bianchi: la lettera è nera.
      expect(text.style?.color, Colors.black);
    });
  });

  group('TutorialScreen: titoli e ultimi passi', () {
    testWidgets('i titoli dicono lo scramble e che cosa si fa', (tester) async {
      await showScreen(tester);
      const titles = [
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
      ];

      for (var i = 0; i < titles.length; i++) {
        expect(
          tester.widget<Text>(find.byKey(tutorialTitleKey)).data,
          titles[i],
          reason: 'passo ${i + 1}',
        );
        if (i < titles.length - 1) {
          await tester.tap(find.byKey(tutorialNextKey));
          await tester.pump();
        }
      }
    });

    testWidgets('la parità ha una sola parte, la Ra-perm', (tester) async {
      final steps = ContentService().tutorialSteps;
      await showScreen(tester);

      await goToStep(tester, 8);

      expect(
        tester.widget<Text>(find.byKey(tutorialPositionKey)).data,
        AppStrings.reviewPosition(0, 16),
      );
      expect(
        find.text(AppStrings.tutorialPartLabel(steps[8].parts.single)),
        findsOneWidget,
      );
      expect(find.text('Ra-perm (parità)'), findsOneWidget);
    });

    testWidgets("l'ultimo passo ha le tre parti dell'angolo W", (tester) async {
      final steps = ContentService().tutorialSteps;
      await showScreen(tester);

      await goToStep(tester, 9);

      expect(
        tester.widget<Text>(find.byKey(tutorialPositionKey)).data,
        AppStrings.reviewPosition(0, 17),
      );
      for (final part in steps[9].parts) {
        expect(
          find.text(AppStrings.tutorialPartLabel(part)),
          findsOneWidget,
          reason: part.part.name,
        );
      }
    });
  });

  group('TutorialScreen: sticker in evidenza degli ultimi passi', () {
    testWidgets('il passo 8: due sticker di spigoli e due angoli interi', (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 7);

      // Il buffer UR (U5) e lo sticker del posto L (F3), poi gli angoli UBR
      // (U2, B0, R2) e URF (U8, R0, F2) interi.
      final expected = {
        const StickerCell(Face.up, 5),
        const StickerCell(Face.front, 3),
        const StickerCell(Face.up, 2),
        const StickerCell(Face.back, 0),
        const StickerCell(Face.right, 2),
        const StickerCell(Face.up, 8),
        const StickerCell(Face.right, 0),
        const StickerCell(Face.front, 2),
      };
      expect(highlightOf(tester), expected);
      expect(flatHighlightOf(tester), expected);
    });

    testWidgets('il passo 9: quattro pezzi interi, due spigoli e due angoli', (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 8);

      // Gli spigoli UB (U1, B1) e UL (U3, L1) e gli angoli UBR e URF.
      final expected = {
        const StickerCell(Face.up, 1),
        const StickerCell(Face.back, 1),
        const StickerCell(Face.up, 3),
        const StickerCell(Face.left, 1),
        const StickerCell(Face.up, 2),
        const StickerCell(Face.back, 0),
        const StickerCell(Face.right, 2),
        const StickerCell(Face.up, 8),
        const StickerCell(Face.right, 0),
        const StickerCell(Face.front, 2),
      };
      expect(highlightOf(tester), expected);
      expect(flatHighlightOf(tester), expected);
    });

    testWidgets('il passo 10: due spigoli interi e due sticker di angoli', (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 9);

      // Gli spigoli UB (U1, B1) e UL (U3, L1) interi, il buffer degli angoli
      // (L0) e lo sticker del posto W (D8).
      final expected = {
        const StickerCell(Face.up, 1),
        const StickerCell(Face.back, 1),
        const StickerCell(Face.up, 3),
        const StickerCell(Face.left, 1),
        const StickerCell(Face.left, 0),
        const StickerCell(Face.down, 8),
      };
      expect(highlightOf(tester), expected);
      expect(flatHighlightOf(tester), expected);
    });
  });
}
