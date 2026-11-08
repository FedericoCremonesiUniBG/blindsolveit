import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_scene_3d.dart';

import '../../fixtures/move_text.dart';

// I valori attesi vengono dallo stesso modello in Python della card #49: un
// cubo fisico con gli sticker nello spazio, tenuto da chi ha in alto e davanti
// le facce date. Per ogni caso il modello dà i 54 colori che l'utente vede.

/// Un caso del modello: lo stato dopo [moves], eseguite nel riferimento del
/// cubo, visto da chi tiene in alto la faccia del cubo [top] e davanti [front].
///
/// [seen] sono i 54 colori che l'utente vede, nell'ordine di Kociemba (facce
/// U, R, F, D, L, B dell'utente, nove caselle ciascuna), ognuno scritto con la
/// lettera della faccia del cubo a cui appartiene il centro di quel colore.
typedef _ModelCase = ({Face top, Face front, String moves, String seen});

const _modelCases = <_ModelCase>[
  (
    top: Face.down,
    front: Face.front,
    moves: 'R',
    seen: 'BDDBDDBDDLLLLLLLLLDFFDFFDFFFUUFUUFUURRRRRRRRRBBUBBUBBU',
  ),
  (
    top: Face.left,
    front: Face.up,
    moves: "U'",
    seen: 'LLLLLLBBBRBBRBBRBBUUUUUUUUUFFFRRRRRRFFLFFLFFLDDDDDDDDD',
  ),
  (
    top: Face.back,
    front: Face.left,
    moves: "R U R' U'",
    seen: 'BBBBBRBBRUULUUFUUFLLBLLLLLLFFFFFFFUDDDDDDDRDDURRRRRRBU',
  ),
  (
    top: Face.front,
    front: Face.right,
    moves: scrambleNotation,
    seen: 'RDDFFFBLFDRBLUULDLRBLRRFLLFDDUBBFRLUDUURDUURBRBFBLDBUF',
  ),
  (
    top: Face.right,
    front: Face.down,
    moves: "L2 D' F B2 R U' L' B D2 R2 F'",
    seen: 'BRFLRBLBRDDUFBUDUUDLFFDRDFFRLLDLFBDFUUBBFDULBLBLRUURRR',
  ),
  (
    top: Face.up,
    front: Face.front,
    moves: tPermNotation,
    seen: 'UUUUUUUUUBLFRRRRRRFFRFFFFFFDDDDDDDDDLRLLLLLLLRBBBBBBBB',
  ),
];

/// Mostra al renderer lo stato che il cubo ha dopo [notation], come lo manda un
/// presenter: nel riferimento dell'utente che tiene il cubo in [orientation].
void _show(Cube3DRenderer renderer, String notation, Orientation orientation) {
  final cubeState = CubeState.solved.applyAll(readMoves(notation));
  renderer.showState(orientation.userStateFor(cubeState), orientation);
}

/// I 54 colori del renderer, nell'ordine di Kociemba.
List<Color> _colorsOf(Cube3DRenderer renderer) => [
  for (final position in Face.values)
    for (var index = 0; index < 9; index++)
      renderer.stickerColor(position, index),
];

/// Il colore del centro della faccia del cubo che ha la lettera [letter].
Color _colorOfLetter(String letter) {
  final face = Face.values.firstWhere((face) => face.letter == letter);
  return cubeFaceColors[face]!;
}

void main() {
  group('Cube3DRenderer', () {
    test('è la scena 3D che usano i presenter', () {
      expect(Cube3DRenderer(), isA<IScene3D>());
    });

    test('all\'inizio mostra il cubo risolto con i colori standard', () {
      final renderer = Cube3DRenderer();

      for (final position in Face.values) {
        for (var index = 0; index < 9; index++) {
          expect(
            renderer.stickerColor(position, index),
            cubeFaceColors[position],
            reason: '$position, casella $index',
          );
        }
      }
    });

    test('mostra i colori che il cubo fisico ha davanti all\'utente', () {
      for (final c in _modelCases) {
        final renderer = Cube3DRenderer();
        final orientation = Orientation.fromTopAndFront(
          top: c.top,
          front: c.front,
        );

        _show(renderer, c.moves, orientation);

        expect(_colorsOf(renderer), [
          for (final letter in c.seen.split('')) _colorOfLetter(letter),
        ], reason: 'in alto ${c.top}, davanti ${c.front}, mosse ${c.moves}');
      }
    });

    test('il cubo risolto ha ogni faccia del colore del suo centro', () {
      for (final orientation in Orientation.all) {
        final renderer = Cube3DRenderer();

        renderer.showState(CubeState.solved, orientation);

        for (final position in Face.values) {
          final center = cubeFaceColors[orientation.cubeFaceAt(position)];
          for (var index = 0; index < 9; index++) {
            expect(
              renderer.stickerColor(position, index),
              center,
              reason: '$position, casella $index, in alto ${orientation.top}',
            );
          }
        }
      }
    });

    test('dopo R cambiano i colori vicini alla faccia R', () {
      final renderer = Cube3DRenderer();

      _show(renderer, 'R', Orientation.standard);

      expect(renderer.stickerColor(Face.up, 0), Colors.white);
      expect(renderer.stickerColor(Face.up, 2), Colors.green);
      expect(renderer.stickerColor(Face.front, 2), Colors.yellow);
      expect(renderer.stickerColor(Face.down, 2), Colors.blue);
      expect(renderer.stickerColor(Face.back, 0), Colors.white);
      expect(renderer.stickerColor(Face.right, 4), Colors.red);
    });

    test('un nuovo stato sostituisce il precedente', () {
      final renderer = Cube3DRenderer();
      _show(renderer, scrambleNotation, Orientation.standard);

      renderer.showState(CubeState.solved, Orientation.standard);

      expect(_colorsOf(renderer), [
        for (final position in Face.values)
          ...List.filled(9, cubeFaceColors[position]!),
      ]);
    });

    test('avvisa chi ascolta a ogni stato mostrato', () {
      final renderer = Cube3DRenderer();
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.showState(CubeState.solved, Orientation.standard);
      _show(renderer, 'R', Orientation.standard);

      expect(notifications, 2);
    });

    test('una casella fuori da 0..8 lancia RangeError', () {
      final renderer = Cube3DRenderer();

      expect(() => renderer.stickerColor(Face.up, -1), throwsRangeError);
      expect(() => renderer.stickerColor(Face.up, 9), throwsRangeError);
    });
  });

  group('Cube3DRendererView', () {
    Future<void> show(WidgetTester tester, Cube3DRenderer renderer) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: Cube3DRendererView(renderer: renderer),
              ),
            ),
          ),
        ),
      );
    }

    Cube3DPainter painterOf(WidgetTester tester) {
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(Cube3DView),
          matching: find.byType(CustomPaint),
        ),
      );
      return paint.painter! as Cube3DPainter;
    }

    testWidgets('mostra un Cube3DView con la vista del renderer', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer);

      expect(find.byType(Cube3DView), findsOneWidget);
      expect(painterOf(tester).projection, renderer.projection);
    });

    testWidgets('disegna con i colori del renderer', (tester) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer);

      final stickerColor = painterOf(tester).stickerColor;
      for (final position in Face.values) {
        expect(stickerColor(position, 4), cubeFaceColors[position]);
      }
    });

    testWidgets('ridisegna quando arriva uno stato nuovo', (tester) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);
      expect(painterOf(tester).stickerColor(Face.up, 2), Colors.white);

      _show(renderer, 'R', Orientation.standard);
      await tester.pump();

      expect(painterOf(tester).stickerColor(Face.up, 2), Colors.green);
    });
  });
}
