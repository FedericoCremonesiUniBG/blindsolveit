import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/tutorial_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

// La schermata del tutorial (card #77): un passo alla volta, con il cubo in
// 3D, i comandi, le mosse e lo sviluppo piatto. I passi sono quelli veri del
// ContentService: 0 le lettere (nessuna mossa), 1 il buffer (nessuna mossa),
// 2 il setup (1 mossa), 3 lo scambio (14 mosse), 4 l'annullamento (1 mossa),
// 5 le altre lettere (16 mosse), 6 gli angoli (34 mosse), 7 gli effetti
// collaterali (16 mosse), 8 la parità (16 mosse), 9 l'ultimo angolo (17
// mosse).

/// Un passo di tempo, per far scattare il timer di una mossa.
Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);

void main() {
  final steps = ContentService().tutorialSteps;

  /// Apre la schermata su uno schermo molto alto, perché il cubo, i comandi e
  /// lo sviluppo piatto stiano tutti nello schermo di prova.
  Future<void> showScreen(
    WidgetTester tester, {
    List<TutorialStep>? only,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: TutorialScreen(steps: only)));
  }

  /// Il testo con la chiave [key].
  String textOf(WidgetTester tester, Key key) =>
      tester.widget<Text>(find.byKey(key)).data!;

  /// La vista 3D della schermata.
  Cube3DRendererView viewOf(WidgetTester tester) =>
      tester.widget<Cube3DRendererView>(find.byType(Cube3DRendererView));

  /// Il renderer che la schermata dà alla vista 3D.
  Cube3DRenderer rendererOf(WidgetTester tester) => viewOf(tester).renderer;

  /// Le caselle che la schermata mette in evidenza sul cubo 3D.
  Set<StickerCell>? highlightOf(WidgetTester tester) =>
      viewOf(tester).highlight;

  /// Controlla il testo della posizione, per esempio `Mossa 2 di 14`.
  void expectPosition(WidgetTester tester, int position, int length) {
    expect(
      textOf(tester, tutorialPositionKey),
      AppStrings.reviewPosition(position, length),
    );
  }

  /// Se il pulsante con la chiave [key] è premibile.
  bool isEnabled(WidgetTester tester, Key key) {
    final widget = tester.widget(find.byKey(key));
    return switch (widget) {
      IconButton(:final onPressed) => onPressed != null,
      OutlinedButton(:final onPressed) => onPressed != null,
      FilledButton(:final onPressed) => onPressed != null,
      _ => throw StateError('Non è un pulsante: $widget'),
    };
  }

  /// Va al passo [index] con il pulsante del passo successivo.
  Future<void> goToStep(WidgetTester tester, int index) async {
    for (var i = 0; i < index; i++) {
      await tester.tap(find.byKey(tutorialNextKey));
      await tester.pump();
    }
  }

  group('TutorialScreen: primo passo', () {
    testWidgets('mostra il titolo della schermata e il primo passo', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.text(AppStrings.tutorialTitle), findsOneWidget);
      expect(textOf(tester, tutorialStepKey), AppStrings.tutorialStepOf(1, 10));
      expect(
        textOf(tester, tutorialTitleKey),
        AppStrings.tutorialStepTitle(steps[0]),
      );
      expect(
        textOf(tester, tutorialTextKey),
        AppStrings.tutorialText(steps[0]),
      );
    });

    testWidgets('mostra il cubo in 3D e lo sviluppo piatto', (tester) async {
      await showScreen(tester);

      expect(find.byType(Cube3DRendererView), findsOneWidget);
      expect(find.byType(FlatNetView), findsOneWidget);
      expect(find.text(AppStrings.tutorialFlatNetTitle), findsOneWidget);
      expect(find.text(AppStrings.tutorialFlatNetHint), findsOneWidget);
      expect(find.text(AppStrings.tutorialDefaultsNote), findsOneWidget);
    });

    testWidgets('il cubo parte risolto, con i due buffer in evidenza', (
      tester,
    ) async {
      await showScreen(tester);

      final renderer = rendererOf(tester);
      for (final position in Face.values) {
        for (var index = 0; index < 9; index++) {
          expect(
            renderer.stickerColor(position, index),
            cubeFaceColors[position],
          );
        }
      }
      expect(highlightOf(tester), {
        const StickerCell(Face.up, 5),
        const StickerCell(Face.left, 0),
      });
    });

    testWidgets('senza mosse non ci sono i comandi né le parti', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.text(AppStrings.tutorialNoMoves), findsOneWidget);
      expect(find.byKey(tutorialPositionKey), findsNothing);
      expect(find.byKey(tutorialSliderKey), findsNothing);
      expect(find.byKey(tutorialPlayKey), findsNothing);
      expect(find.byKey(tutorialSpeedKey), findsNothing);
      expect(find.text(AppStrings.tutorialMovesTitle), findsNothing);
    });

    testWidgets('il passo precedente non si può premere, il successivo sì', (
      tester,
    ) async {
      await showScreen(tester);

      expect(isEnabled(tester, tutorialPreviousKey), isFalse);
      expect(isEnabled(tester, tutorialNextKey), isTrue);
    });

    testWidgets('non ha barra in basso né collegamenti ad altre sezioni', (
      tester,
    ) async {
      await showScreen(tester);

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      for (final title in [
        AppStrings.sectionCube,
        AppStrings.sectionAttempt,
        AppStrings.sectionReview,
        AppStrings.sectionTranscription,
        AppStrings.sectionAlgorithms,
        AppStrings.sectionAssociations,
        AppStrings.sectionData,
        AppStrings.connectionTitle,
      ]) {
        expect(find.text(title), findsNothing, reason: title);
      }
    });
  });

  group('TutorialScreen: passi', () {
    testWidgets('il passo successivo cambia numero, titolo e testo', (
      tester,
    ) async {
      await showScreen(tester);

      await tester.tap(find.byKey(tutorialNextKey));
      await tester.pump();

      expect(textOf(tester, tutorialStepKey), AppStrings.tutorialStepOf(2, 10));
      expect(
        textOf(tester, tutorialTitleKey),
        AppStrings.tutorialStepTitle(steps[1]),
      );
      expect(
        textOf(tester, tutorialTextKey),
        AppStrings.tutorialText(steps[1]),
      );
      expect(isEnabled(tester, tutorialPreviousKey), isTrue);
    });

    testWidgets('il passo precedente torna indietro', (tester) async {
      await showScreen(tester);
      await goToStep(tester, 2);

      await tester.tap(find.byKey(tutorialPreviousKey));
      await tester.pump();

      expect(textOf(tester, tutorialStepKey), AppStrings.tutorialStepOf(2, 10));
    });

    testWidgets("all'ultimo passo il successivo non si può premere", (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 9);

      expect(
        textOf(tester, tutorialStepKey),
        AppStrings.tutorialStepOf(10, 10),
      );
      expect(isEnabled(tester, tutorialNextKey), isFalse);
      expect(isEnabled(tester, tutorialPreviousKey), isTrue);
    });

    testWidgets('ogni passo ha il suo titolo e il suo testo', (tester) async {
      await showScreen(tester);

      for (var i = 0; i < steps.length; i++) {
        expect(
          textOf(tester, tutorialTitleKey),
          AppStrings.tutorialStepTitle(steps[i]),
          reason: 'passo ${i + 1}',
        );
        expect(
          textOf(tester, tutorialTextKey),
          AppStrings.tutorialText(steps[i]),
          reason: 'passo ${i + 1}',
        );
        if (i < steps.length - 1) {
          await tester.tap(find.byKey(tutorialNextKey));
          await tester.pump();
        }
      }
    });

    testWidgets('con un passo solo i due pulsanti non si possono premere', (
      tester,
    ) async {
      await showScreen(tester, only: [steps[3]]);

      expect(textOf(tester, tutorialStepKey), AppStrings.tutorialStepOf(1, 1));
      expect(isEnabled(tester, tutorialPreviousKey), isFalse);
      expect(isEnabled(tester, tutorialNextKey), isFalse);
    });

    testWidgets('il cubo in 3D mostra lo stato di partenza del passo', (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 2);

      final net = FlatNet.fromState(steps[2].start);
      final renderer = rendererOf(tester);
      for (final position in Face.values) {
        for (var index = 0; index < 9; index++) {
          expect(
            renderer.stickerColor(position, index),
            cubeFaceColors[net.colorsOf(position)[index]],
            reason: '${position.letter}$index',
          );
        }
      }
    });

    testWidgets('nel passo della memo sono il buffer e i posti della memo', (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 1);

      // Spigoli: il buffer UR (U5) e i posti L (F3) e R (B5). Angoli: il
      // buffer LBU (L0) e i posti W (D8) e D (U6).
      final expected = {
        const StickerCell(Face.up, 5),
        const StickerCell(Face.front, 3),
        const StickerCell(Face.back, 5),
        const StickerCell(Face.left, 0),
        const StickerCell(Face.down, 8),
        const StickerCell(Face.up, 6),
      };
      expect(highlightOf(tester), expected);
      expect(
        tester.widget<FlatNetView>(find.byType(FlatNetView)).highlight,
        expected,
      );
    });

    testWidgets('le caselle in evidenza cambiano con il passo', (tester) async {
      await showScreen(tester);
      expect(highlightOf(tester), hasLength(2));

      await goToStep(tester, 2);

      expect(highlightOf(tester), {const StickerCell(Face.front, 3)});
      expect(tester.widget<FlatNetView>(find.byType(FlatNetView)).highlight, {
        const StickerCell(Face.front, 3),
      });
    });
  });

  group('TutorialScreen: posizione dei pulsanti', () {
    testWidgets('i pulsanti dei passi restano nello stesso punto', (
      tester,
    ) async {
      await showScreen(tester);
      final previous = tester.getTopLeft(find.byKey(tutorialPreviousKey));
      final next = tester.getTopLeft(find.byKey(tutorialNextKey));

      for (var i = 1; i < steps.length; i++) {
        await tester.tap(find.byKey(tutorialNextKey));
        await tester.pump();

        expect(
          tester.getTopLeft(find.byKey(tutorialPreviousKey)),
          previous,
          reason: 'passo ${i + 1}',
        );
        expect(
          tester.getTopLeft(find.byKey(tutorialNextKey)),
          next,
          reason: 'passo ${i + 1}',
        );
      }
    });

    testWidgets('i titoli hanno altezze diverse ma i pulsanti non si muovono', (
      tester,
    ) async {
      await showScreen(tester);
      final shortHeight = tester.getSize(find.byKey(tutorialTitleKey)).height;
      final next = tester.getTopLeft(find.byKey(tutorialNextKey));

      await goToStep(tester, 6);

      final longHeight = tester.getSize(find.byKey(tutorialTitleKey)).height;
      expect(longHeight, greaterThan(shortHeight));
      expect(tester.getTopLeft(find.byKey(tutorialNextKey)), next);
    });

    testWidgets('il titolo sta sotto i pulsanti e il testo sotto il titolo', (
      tester,
    ) async {
      await showScreen(tester);

      final buttons = tester.getBottomLeft(find.byKey(tutorialNextKey)).dy;
      final title = tester.getTopLeft(find.byKey(tutorialTitleKey)).dy;
      final titleEnd = tester.getBottomLeft(find.byKey(tutorialTitleKey)).dy;
      final text = tester.getTopLeft(find.byKey(tutorialTextKey)).dy;

      expect(title, greaterThanOrEqualTo(buttons));
      expect(text, greaterThanOrEqualTo(titleEnd));
    });

    testWidgets('il numero del passo sta sopra i pulsanti', (tester) async {
      await showScreen(tester);

      final number = tester.getBottomLeft(find.byKey(tutorialStepKey)).dy;
      final buttons = tester.getTopLeft(find.byKey(tutorialNextKey)).dy;

      expect(number, lessThanOrEqualTo(buttons));
    });
  });

  group('TutorialScreen: mosse del passo', () {
    testWidgets('mostra la posizione, la barra, i pulsanti e la velocità', (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 3);

      expect(find.text(AppStrings.tutorialNoMoves), findsNothing);
      expectPosition(tester, 0, 14);
      expect(find.byKey(tutorialSliderKey), findsOneWidget);
      expect(find.byKey(tutorialRestartKey), findsOneWidget);
      expect(find.byKey(tutorialBackKey), findsOneWidget);
      expect(find.byKey(tutorialPlayKey), findsOneWidget);
      expect(find.byKey(tutorialForwardKey), findsOneWidget);
      expect(find.byKey(tutorialSpeedKey), findsOneWidget);
    });

    testWidgets('elenca le parti delle mosse con il loro nome', (tester) async {
      await showScreen(tester);

      await goToStep(tester, 3);

      expect(find.text(AppStrings.tutorialMovesTitle), findsOneWidget);
      for (final part in steps[3].parts) {
        expect(find.text(AppStrings.tutorialPartLabel(part)), findsOneWidget);
        expect(find.text(part.moves.join(' ')), findsOneWidget);
      }
    });

    testWidgets('nel passo del setup la parte è una e ha una mossa', (
      tester,
    ) async {
      await showScreen(tester);

      await goToStep(tester, 2);

      expectPosition(tester, 0, 1);
      expect(find.text("L'"), findsOneWidget);
    });

    testWidgets("all'inizio indietro e ricominciare non si possono premere", (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 3);

      expect(isEnabled(tester, tutorialBackKey), isFalse);
      expect(isEnabled(tester, tutorialRestartKey), isFalse);
      expect(isEnabled(tester, tutorialForwardKey), isTrue);
    });

    testWidgets('avanti mostra la mossa successiva con il suo giro', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 3);

      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();

      expectPosition(tester, 1, 14);
      expect(rendererOf(tester).isAnimating, isTrue);
      expect(isEnabled(tester, tutorialBackKey), isTrue);
      expect(isEnabled(tester, tutorialRestartKey), isTrue);

      await tester.pump(rendererOf(tester).moveDuration);

      expect(rendererOf(tester).isAnimating, isFalse);
    });

    testWidgets('alla fine del passo avanti non si può premere', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);

      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();

      expectPosition(tester, 1, 1);
      expect(isEnabled(tester, tutorialForwardKey), isFalse);
    });

    testWidgets('a fine passo il cubo e lo sviluppo piatto sono nello stato '
        'di fine', (tester) async {
      await showScreen(tester);
      await goToStep(tester, 2);

      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();
      await tester.pump(rendererOf(tester).moveDuration);
      await tester.pump();

      final net = FlatNet.fromState(steps[2].end);
      final renderer = rendererOf(tester);
      final shown = tester.widget<FlatNetView>(find.byType(FlatNetView)).net;
      for (final position in Face.values) {
        expect(shown.colorsOf(position), net.colorsOf(position));
        for (var index = 0; index < 9; index++) {
          expect(
            renderer.stickerColor(position, index),
            cubeFaceColors[net.colorsOf(position)[index]],
            reason: '${position.letter}$index',
          );
        }
      }
    });

    testWidgets('indietro annulla la mossa', (tester) async {
      await showScreen(tester);
      await goToStep(tester, 3);
      await tester.tap(find.byKey(tutorialForwardKey));
      await tester.pump();

      await tester.tap(find.byKey(tutorialBackKey));
      await tester.pump();

      expectPosition(tester, 0, 14);
    });

    testWidgets('la barra porta il passo a un punto', (tester) async {
      await showScreen(tester);
      await goToStep(tester, 3);

      tester.widget<Slider>(find.byKey(tutorialSliderKey)).onChanged!(5.0);
      await tester.pump();

      expectPosition(tester, 5, 14);
      expect(tester.widget<Slider>(find.byKey(tutorialSliderKey)).value, 5.0);
    });

    testWidgets("ricominciare riporta il passo all'inizio", (tester) async {
      await showScreen(tester);
      await goToStep(tester, 3);
      tester.widget<Slider>(find.byKey(tutorialSliderKey)).onChanged!(5.0);
      await tester.pump();

      await tester.tap(find.byKey(tutorialRestartKey));
      await tester.pump();

      expectPosition(tester, 0, 14);
    });

    testWidgets("cambiando passo il cubo riparte dall'inizio del nuovo", (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 3);
      tester.widget<Slider>(find.byKey(tutorialSliderKey)).onChanged!(5.0);
      await tester.pump();

      await tester.tap(find.byKey(tutorialNextKey));
      await tester.pump();

      expectPosition(tester, 0, 1);
    });
  });

  group('TutorialScreen: riproduzione', () {
    testWidgets('play fa andare le mosse da sole, pausa le ferma', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 3);

      await tester.tap(find.byKey(tutorialPlayKey));
      await tester.pump();
      expect(find.byIcon(Icons.pause), findsOneWidget);

      await tester.pump(_ms(500));
      expectPosition(tester, 1, 14);
      await tester.pump(_ms(400));
      expectPosition(tester, 2, 14);

      await tester.tap(find.byKey(tutorialPlayKey));
      await tester.pump();
      await tester.pump(_ms(5000));

      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      expectPosition(tester, 2, 14);
    });

    testWidgets('a fine passo la riproduzione si ferma da sola', (
      tester,
    ) async {
      await showScreen(tester);
      await goToStep(tester, 2);

      await tester.tap(find.byKey(tutorialPlayKey));
      await tester.pump(_ms(500));
      await tester.pump();

      expectPosition(tester, 1, 1);
      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
    });

    testWidgets('un altro passo ferma la riproduzione', (tester) async {
      await showScreen(tester);
      await goToStep(tester, 3);
      await tester.tap(find.byKey(tutorialPlayKey));
      await tester.pump(_ms(500));

      await tester.tap(find.byKey(tutorialNextKey));
      await tester.pump();
      await tester.pump(_ms(5000));

      expect(find.byIcon(Icons.play_arrow), findsOneWidget);
      expectPosition(tester, 0, 1);
    });

    testWidgets('le velocità offerte sono quelle del lettore', (tester) async {
      await showScreen(tester);
      await goToStep(tester, 3);

      for (final speed in [0.5, 1.0, 2.0, 4.0]) {
        expect(find.text(AppStrings.reviewSpeed(speed)), findsOneWidget);
      }
      final button = tester.widget<SegmentedButton<double>>(
        find.byKey(tutorialSpeedKey),
      );
      expect(button.selected, {1.0});
    });

    testWidgets('scegliere una velocità la applica ai ritardi', (tester) async {
      await showScreen(tester);
      await goToStep(tester, 3);

      await tester.tap(find.text(AppStrings.reviewSpeed(2.0)));
      await tester.pump();

      final button = tester.widget<SegmentedButton<double>>(
        find.byKey(tutorialSpeedKey),
      );
      expect(button.selected, {2.0});

      await tester.tap(find.byKey(tutorialPlayKey));
      await tester.pump(_ms(500));
      await tester.pump(_ms(200));
      expectPosition(tester, 2, 14);

      await tester.tap(find.byKey(tutorialPlayKey));
      await tester.pump();
    });

    testWidgets('chiudendo la schermata il timer si ferma', (tester) async {
      await showScreen(tester);
      await goToStep(tester, 3);
      await tester.tap(find.byKey(tutorialPlayKey));
      await tester.pump(_ms(500));

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));
      await tester.pump(_ms(5000));

      expect(tester.takeException(), isNull);
      expect(find.byType(TutorialScreen), findsNothing);
    });
  });
}
