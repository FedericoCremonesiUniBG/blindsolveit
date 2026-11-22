import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';

import '../../fixtures/move_text.dart';

// Gli sticker in evidenza nella vista 3D (card #77): quelli che non fanno
// parte dell'insieme si vedono scuriti, gli altri hanno il loro colore.

void main() {
  group('dimmedStickerColor', () {
    test('scurisce ognuno dei sei colori del cubo', () {
      for (final color in cubeFaceColors.values) {
        expect(
          dimmedStickerColor(color).computeLuminance(),
          lessThan(color.computeLuminance()),
          reason: '$color',
        );
      }
    });

    test('il nero resta nero', () {
      expect(dimmedStickerColor(Colors.black), Colors.black);
    });

    test('i sei colori scuriti restano diversi tra loro', () {
      final dimmed = {
        for (final color in cubeFaceColors.values) dimmedStickerColor(color),
      };

      expect(dimmed, hasLength(6));
    });
  });

  group('Cube3DRendererView con highlight', () {
    Future<void> show(
      WidgetTester tester,
      Cube3DRenderer renderer, {
      Set<StickerCell>? highlight,
    }) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: Cube3DRendererView(
                  renderer: renderer,
                  highlight: highlight,
                ),
              ),
            ),
          ),
        ),
      );
    }

    StickerColor stickerColorOf(WidgetTester tester) {
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(Cube3DView),
          matching: find.byType(CustomPaint),
        ),
      );
      return (paint.painter! as Cube3DPainter).stickerColor;
    }

    testWidgets('gli sticker in evidenza hanno il loro colore', (tester) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer, highlight: {const StickerCell(Face.up, 5)});

      expect(stickerColorOf(tester)(Face.up, 5), Colors.white);
    });

    testWidgets('gli altri sono scuriti', (tester) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer, highlight: {const StickerCell(Face.up, 5)});

      final stickerColor = stickerColorOf(tester);
      expect(stickerColor(Face.up, 4), dimmedStickerColor(Colors.white));
      expect(stickerColor(Face.right, 0), dimmedStickerColor(Colors.red));
      expect(stickerColor(Face.front, 8), dimmedStickerColor(Colors.green));
    });

    testWidgets('conta anche la faccia, non solo il posto', (tester) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer, highlight: {const StickerCell(Face.up, 5)});

      expect(
        stickerColorOf(tester)(Face.front, 5),
        dimmedStickerColor(Colors.green),
      );
    });

    testWidgets('senza insieme il cubo ha tutti i suoi colori', (tester) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer);

      final stickerColor = stickerColorOf(tester);
      for (final position in Face.values) {
        for (var index = 0; index < 9; index++) {
          expect(stickerColor(position, index), cubeFaceColors[position]);
        }
      }
    });

    testWidgets('con un insieme vuoto il cubo ha tutti i suoi colori', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer, highlight: const {});

      expect(stickerColorOf(tester)(Face.up, 4), Colors.white);
      expect(stickerColorOf(tester)(Face.right, 0), Colors.red);
    });

    testWidgets('un insieme nuovo cambia gli sticker in evidenza', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer, highlight: {const StickerCell(Face.up, 5)});
      expect(stickerColorOf(tester)(Face.right, 0), isNot(Colors.red));

      await show(
        tester,
        renderer,
        highlight: {const StickerCell(Face.right, 0)},
      );

      expect(stickerColorOf(tester)(Face.right, 0), Colors.red);
      expect(
        stickerColorOf(tester)(Face.up, 5),
        dimmedStickerColor(Colors.white),
      );
    });

    testWidgets("l'evidenza tiene il colore che il renderer dà allo sticker", (
      tester,
    ) async {
      final renderer = Cube3DRenderer()
        ..showState(
          CubeState.solved.applyAll(readMoves('R')),
          Orientation.standard,
        );
      addTearDown(renderer.dispose);

      await show(tester, renderer, highlight: {const StickerCell(Face.up, 2)});

      // Dopo una R lo sticker U2 è verde: in evidenza resta verde.
      expect(stickerColorOf(tester)(Face.up, 2), Colors.green);
      expect(
        stickerColorOf(tester)(Face.up, 8),
        dimmedStickerColor(Colors.green),
      );
    });
  });
}
