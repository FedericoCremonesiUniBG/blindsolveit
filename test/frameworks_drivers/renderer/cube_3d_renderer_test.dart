import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_scene_3d.dart';

import '../../fixtures/move_text.dart';
import '../../fixtures/recording_canvas.dart';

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

/// Una mossa di faccia nel riferimento dell'utente, in tutti i giri possibili.
final _allMoves = [
  for (final face in Face.values)
    for (final turn in Turn.values) Move(face, turn),
];

/// I colori che il cubo deve avere dopo [move], scritta nel riferimento
/// dell'utente, partendo da [cubeState] tenuto in [orientation]: la mossa si
/// traduce nel riferimento del cubo e si mostra lo stato, senza animazione.
List<Color> _colorsAfter(
  CubeState cubeState,
  Orientation orientation,
  Move move,
) {
  final renderer = Cube3DRenderer();
  final cubeMove = orientation.cubeMoveFor(FaceMove(move.face, move.turn));
  renderer.showState(
    orientation.userStateFor(cubeState.apply(cubeMove)),
    orientation,
  );
  return _colorsOf(renderer);
}

/// Gli sticker disegnati (non i corpi), ognuno con il colore e il rettangolo
/// che lo racchiude.
List<(int, Rect)> _stickerRects(List<(Path, int)> painted) {
  final body = Cube3DPainter.bodyColor.toARGB32();
  return [
    for (final (path, color) in painted)
      if (color != body) (color, path.getBounds()),
  ];
}

/// Se [a] e [b] hanno gli stessi sticker, ognuno con il suo colore e nello
/// stesso posto (a meno di 0,05 pixel).
bool _sameStickers(List<(int, Rect)> a, List<(int, Rect)> b) {
  if (a.length != b.length) return false;
  final remaining = [...b];
  for (final (color, rect) in a) {
    final at = remaining.indexWhere(
      (other) =>
          other.$1 == color &&
          (other.$2.topLeft - rect.topLeft).distance +
                  (other.$2.bottomRight - rect.bottomRight).distance <
              0.05,
    );
    if (at < 0) return false;
    remaining.removeAt(at);
  }
  return true;
}

/// La mossa e come l'utente tiene il cubo, per i messaggi dei test.
String _describe(Move move, Orientation orientation) =>
    '$move, in alto ${orientation.top}, davanti ${orientation.front}';

const _right = Move(Face.right, Turn.clockwise);
const _up = Move(Face.up, Turn.clockwise);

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

  group('Cube3DRenderer: animazione delle mosse', () {
    test('all\'inizio nessuna mossa è in corso, e un giro dura 150 ms', () {
      final renderer = Cube3DRenderer();

      expect(renderer.isAnimating, isFalse);
      expect(renderer.turn, isNull);
      expect(renderer.moveDuration, const Duration(milliseconds: 150));
    });

    test('una durata che non è positiva non è ammessa', () {
      expect(
        () => Cube3DRenderer(moveDuration: Duration.zero),
        throwsAssertionError,
      );
    });

    test('animateMove avvia il giro dal cubo com\'è, con un avviso', () {
      final renderer = Cube3DRenderer();
      var notifications = 0;
      renderer.addListener(() => notifications++);
      final before = _colorsOf(renderer);

      renderer.animateMove(_right);

      expect(renderer.isAnimating, isTrue);
      expect(renderer.turn, const LayerTurn(_right, 0));
      expect(_colorsOf(renderer), before);
      expect(notifications, 1);
    });

    test('a metà della durata il giro è a metà, con un avviso', () {
      final renderer = Cube3DRenderer();
      renderer.animateMove(_right);
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.advance(const Duration(milliseconds: 75));

      expect(renderer.isAnimating, isTrue);
      expect(renderer.turn!.move, _right);
      expect(renderer.turn!.progress, closeTo(0.5, 0.01));
      expect(notifications, 1);
    });

    test('il giro parte e arriva piano e non torna mai indietro', () {
      final renderer = Cube3DRenderer(
        moveDuration: const Duration(milliseconds: 100),
      );
      renderer.animateMove(_right);

      var last = 0.0;
      for (var step = 1; step < 10; step++) {
        renderer.advance(const Duration(milliseconds: 10));

        final progress = renderer.turn!.progress;
        expect(progress, greaterThanOrEqualTo(last), reason: 'passo $step');
        if (step == 2) expect(progress, lessThan(0.2));
        if (step == 8) expect(progress, greaterThan(0.8));
        last = progress;
      }
      renderer.advance(const Duration(milliseconds: 10));

      expect(renderer.isAnimating, isFalse);
    });

    test('alla fine della durata il cubo è nello stato dopo la mossa', () {
      final renderer = Cube3DRenderer();
      renderer.animateMove(_right);

      renderer.advance(renderer.moveDuration);

      expect(renderer.isAnimating, isFalse);
      expect(renderer.turn, isNull);
      expect(renderer.stickerColor(Face.up, 2), Colors.green);
      expect(renderer.stickerColor(Face.front, 2), Colors.yellow);
      expect(renderer.stickerColor(Face.down, 2), Colors.blue);
      expect(renderer.stickerColor(Face.back, 0), Colors.white);
      expect(
        _colorsOf(renderer),
        _colorsAfter(CubeState.solved, Orientation.standard, _right),
      );
    });

    test('un tempo più lungo della durata chiude la mossa una volta sola', () {
      final renderer = Cube3DRenderer();
      renderer.animateMove(_right);
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.advance(const Duration(seconds: 1));
      renderer.advance(const Duration(seconds: 1));

      expect(renderer.isAnimating, isFalse);
      expect(notifications, 1);
    });

    test('senza una mossa in corso advance non fa nulla e non avvisa', () {
      final renderer = Cube3DRenderer();
      var notifications = 0;
      renderer.addListener(() => notifications++);
      final before = _colorsOf(renderer);

      renderer.advance(const Duration(milliseconds: 50));

      expect(notifications, 0);
      expect(_colorsOf(renderer), before);
    });

    test('ogni mossa, in ogni orientazione, dà lo stato che dà la fisica', () {
      final cubeState = CubeState.solved.applyAll(readMoves(scrambleNotation));

      for (final orientation in Orientation.all) {
        for (final move in _allMoves) {
          final renderer = Cube3DRenderer();
          renderer.showState(orientation.userStateFor(cubeState), orientation);

          renderer.animateMove(move);
          renderer.advance(renderer.moveDuration);

          expect(
            _colorsOf(renderer),
            _colorsAfter(cubeState, orientation, move),
            reason: _describe(move, orientation),
          );
        }
      }
    });

    test('R e poi R\' riportano il cubo com\'era', () {
      final renderer = Cube3DRenderer();
      _show(renderer, scrambleNotation, Orientation.standard);
      final before = _colorsOf(renderer);

      renderer.animateMove(_right);
      renderer.advance(renderer.moveDuration);
      renderer.animateMove(_right.inverse);
      renderer.advance(renderer.moveDuration);

      expect(_colorsOf(renderer), before);
    });

    test('una mossa nuova completa subito quella in corso', () {
      final renderer = Cube3DRenderer();
      renderer.animateMove(_right);
      renderer.advance(const Duration(milliseconds: 50));

      renderer.animateMove(_up);

      // La vista parte dal cubo dopo R, e la mossa in corso è U.
      expect(renderer.turn, const LayerTurn(_up, 0));
      expect(
        _colorsOf(renderer),
        _colorsAfter(CubeState.solved, Orientation.standard, _right),
      );

      renderer.advance(renderer.moveDuration);

      expect(renderer.isAnimating, isFalse);
      expect(
        _colorsOf(renderer),
        _colorsAfter(CubeState.solved.apply(_right), Orientation.standard, _up),
      );
    });

    test('mostrare uno stato annulla la mossa in corso', () {
      final renderer = Cube3DRenderer();
      renderer.animateMove(_right);
      renderer.advance(const Duration(milliseconds: 50));
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.showState(CubeState.solved, Orientation.standard);

      expect(renderer.isAnimating, isFalse);
      expect(renderer.turn, isNull);
      expect(_colorsOf(renderer), [
        for (final position in Face.values)
          ...List.filled(9, cubeFaceColors[position]!),
      ]);
      expect(notifications, 1);
    });

    test('a giro finito il disegno è quello del cubo dopo la mossa', () {
      final cubeState = CubeState.solved.applyAll(readMoves(scrambleNotation));
      final projection = CubeProjection();

      for (final orientation in Orientation.all) {
        for (final move in _allMoves) {
          final renderer = Cube3DRenderer();
          renderer.showState(orientation.userStateFor(cubeState), orientation);
          final before = _colorsOf(renderer);

          renderer.animateMove(move);
          final turning = paintCube(
            projection,
            (position, index) => before[position.index * 9 + index],
            turn: LayerTurn(move, 1),
          );
          renderer.advance(renderer.moveDuration);
          final still = paintCube(projection, renderer.stickerColor);

          expect(
            _sameStickers(_stickerRects(turning), _stickerRects(still)),
            isTrue,
            reason: _describe(move, orientation),
          );
        }
      }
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

    testWidgets('con il cubo fermo non c\'è nessuna animazione', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer);

      expect(painterOf(tester).turn, isNull);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('durante una mossa lo strato gira, fotogramma per fotogramma', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);

      renderer.animateMove(_right);
      await tester.pump();

      expect(painterOf(tester).turn, const LayerTurn(_right, 0));
      expect(painterOf(tester).stickerColor(Face.up, 2), Colors.white);

      await tester.pump(const Duration(milliseconds: 75));

      expect(painterOf(tester).turn!.progress, closeTo(0.5, 0.01));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('a fine mossa il cubo è fermo e il ticker si ferma', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);
      renderer.animateMove(_right);
      await tester.pump();

      await tester.pump(renderer.moveDuration);

      expect(painterOf(tester).turn, isNull);
      expect(painterOf(tester).stickerColor(Face.up, 2), Colors.green);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('una mossa nuova completa quella in corso e riparte', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);
      renderer.animateMove(_right);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));

      renderer.animateMove(_up);
      await tester.pump();

      expect(painterOf(tester).turn, const LayerTurn(_up, 0));

      await tester.pumpAndSettle();

      expect(painterOf(tester).turn, isNull);
      final afterBoth = CubeState.solved.applyAll([_right, _up]);
      final expected = Cube3DRenderer();
      expected.showState(afterBoth, Orientation.standard);
      for (final position in Face.values) {
        for (var index = 0; index < 9; index++) {
          expect(
            painterOf(tester).stickerColor(position, index),
            expected.stickerColor(position, index),
            reason: '$position, casella $index',
          );
        }
      }
    });

    testWidgets('una mossa dopo una conclusa fa ripartire il ticker', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);
      renderer.animateMove(_right);
      await tester.pumpAndSettle();

      renderer.animateMove(_up);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 75));

      expect(painterOf(tester).turn!.move, _up);
      expect(painterOf(tester).turn!.progress, closeTo(0.5, 0.01));
    });

    testWidgets('togliere il widget durante una mossa non dà errori', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);
      renderer.animateMove(_right);
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      renderer.animateMove(_up);
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
    });
  });
}
