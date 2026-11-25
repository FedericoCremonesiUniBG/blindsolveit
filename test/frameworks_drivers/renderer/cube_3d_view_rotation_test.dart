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
import 'package:blindsolveit/frameworks_drivers/renderer/cube_rotation_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

import '../../fixtures/recording_canvas.dart';

// Il cubo intero che gira (card #82) nel pittore e nella vista: si disegnano i
// sei pannelli girati, e quelli rivolti alla camera come a cubo fermo.

const _x = RotationMove(RotationAxis.x, Turn.clockwise);
const _x2 = RotationMove(RotationAxis.x, Turn.half);
const _y = RotationMove(RotationAxis.y, Turn.clockwise);
const _z = RotationMove(RotationAxis.z, Turn.clockwise);

/// Un colore per ogni faccia, diverso dal colore del corpo del cubo.
const _faceColors = <Face, Color>{
  Face.up: Color(0xFFFFFFFF),
  Face.right: Color(0xFFFF0000),
  Face.front: Color(0xFF00FF00),
  Face.down: Color(0xFFFFFF00),
  Face.left: Color(0xFFFF8000),
  Face.back: Color(0xFF0000FF),
};

Color _colorByFace(Face position, int index) => _faceColors[position]!;

/// Un colore diverso per ognuna delle 54 caselle.
Color _colorByCell(Face position, int index) =>
    Color(0xFF000000 | (position.index << 8) | index);

/// I percorsi che il pittore disegna con [rotation] su una tela di 300 x 300,
/// ognuno con il colore ARGB.
List<(Path, int)> _paint(
  CubeRotation3D rotation, [
  StickerColor stickerColor = _colorByFace,
]) {
  final canvas = RecordingCanvas();
  Cube3DPainter(
    projection: CubeProjection(),
    stickerColor: stickerColor,
    rotation: rotation,
  ).paint(canvas, const Size(300, 300));
  return canvas.painted;
}

/// Solo i colori ARGB dei percorsi disegnati.
List<int> _colorsOf(List<(Path, int)> painted) => [
  for (final (_, color) in painted) color,
];

/// Il corpo e i nove sticker di ogni faccia di [faces], nell'ordine in cui il
/// pittore li disegna.
List<int> _expectedColors(List<Face> faces) => [
  for (final face in faces) ...[
    Cube3DPainter.bodyColor.toARGB32(),
    for (var i = 0; i < 9; i++) _faceColors[face]!.toARGB32(),
  ],
];

void main() {
  group('Cube3DPainter: cubo intero che gira', () {
    test('a inizio movimento disegna come il cubo fermo', () {
      final still = paintCube(CubeProjection(), _colorByFace);

      final turning = _paint(CubeRotation3D(const [_y], 0));

      expect(_colorsOf(turning), _colorsOf(still));
      for (var i = 0; i < still.length; i++) {
        expect(turning[i].$1.getBounds(), still[i].$1.getBounds());
      }
    });

    test('a fine y si vedono U, R e B, ognuna con il suo colore', () {
      final painted = _paint(CubeRotation3D(const [_y], 1));

      expect(
        _colorsOf(painted),
        _expectedColors([Face.up, Face.right, Face.back]),
      );
    });

    test('a fine x si vedono R, F e D, ognuna con il suo colore', () {
      final painted = _paint(CubeRotation3D(const [_x], 1));

      expect(
        _colorsOf(painted),
        _expectedColors([Face.right, Face.front, Face.down]),
      );
    });

    test('a fine z si vedono U, F e L, ognuna con il suo colore', () {
      final painted = _paint(CubeRotation3D(const [_z], 1));

      expect(
        _colorsOf(painted),
        _expectedColors([Face.up, Face.front, Face.left]),
      );
    });

    test('lo sticker porta con sé il suo colore, dove va a finire', () {
      final painted = _paint(CubeRotation3D(const [_y], 1), _colorByCell);

      final expected = [
        for (final face in [Face.up, Face.right, Face.back]) ...[
          Cube3DPainter.bodyColor.toARGB32(),
          for (var i = 0; i < 9; i++) _colorByCell(face, i).toARGB32(),
        ],
      ];
      expect(_colorsOf(painted), expected);
    });

    test('a ogni punto del giro si vedono da una a tre facce intere', () {
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final rotations = from.rotationsTo(to);

          for (final progress in const [0.0, 0.3, 0.5, 0.7, 1.0]) {
            final count = _paint(CubeRotation3D(rotations, progress)).length;

            expect(
              const [10, 20, 30],
              contains(count),
              reason: '$rotations $progress',
            );
          }
        }
      }
    });

    test('il disegno resta dentro la tela a ogni punto del giro', () {
      const screen = Rect.fromLTWH(0, 0, 300, 300);
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final rotations = from.rotationsTo(to);

          for (final progress in const [0.25, 0.5, 0.75]) {
            for (final (path, _) in _paint(
              CubeRotation3D(rotations, progress),
            )) {
              final bounds = path.getBounds();

              expect(
                screen.contains(bounds.topLeft) &&
                    screen.contains(bounds.bottomRight),
                isTrue,
                reason: '$rotations $progress $bounds',
              );
            }
          }
        }
      }
    });

    test('un mezzo giro resta sempre dentro la tela', () {
      for (var step = 0; step <= 20; step++) {
        final painted = _paint(CubeRotation3D(const [_x2], step / 20));

        expect(painted, isNotEmpty);
        for (final (path, _) in painted) {
          final bounds = path.getBounds();

          expect(bounds.left, greaterThanOrEqualTo(0));
          expect(bounds.top, greaterThanOrEqualTo(0));
          expect(bounds.right, lessThanOrEqualTo(300));
          expect(bounds.bottom, lessThanOrEqualTo(300));
        }
      }
    });

    test('shouldRepaint è vero se cambia la rotazione', () {
      final painter = Cube3DPainter(
        projection: CubeProjection(),
        stickerColor: _colorByFace,
        rotation: CubeRotation3D(const [_y], 0.5),
      );

      bool repaintFor(CubeRotation3D? rotation) {
        final newer = Cube3DPainter(
          projection: painter.projection,
          stickerColor: painter.stickerColor,
          rotation: rotation,
        );
        return painter.shouldRepaint(newer);
      }

      expect(repaintFor(CubeRotation3D(const [_y], 0.5)), isFalse);
      expect(repaintFor(CubeRotation3D(const [_y], 0.6)), isTrue);
      expect(repaintFor(CubeRotation3D(const [_x], 0.5)), isTrue);
      expect(repaintFor(null), isTrue);
    });

    test('una rotazione e uno strato che gira non stanno insieme', () {
      expect(
        () => Cube3DPainter(
          projection: CubeProjection(),
          stickerColor: _colorByFace,
          turn: const LayerTurn(Move(Face.right, Turn.clockwise), 0.5),
          rotation: CubeRotation3D(const [_y], 0.5),
        ),
        throwsAssertionError,
      );
    });
  });

  group('Cube3DView: cubo intero che gira', () {
    testWidgets('passa al pittore la rotazione', (tester) async {
      final rotation = CubeRotation3D(const [_z], 0.25);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: Cube3DView(
                  projection: CubeProjection(),
                  stickerColor: _colorByFace,
                  rotation: rotation,
                ),
              ),
            ),
          ),
        ),
      );

      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(Cube3DView),
          matching: find.byType(CustomPaint),
        ),
      );

      expect((paint.painter! as Cube3DPainter).rotation, rotation);
    });
  });

  group('Cube3DRendererView: cubo intero che gira', () {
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

    final turnedY = Orientation.standard.rotated(
      RotationAxis.y,
      Turn.clockwise,
    );

    testWidgets('con il cubo fermo il pittore non ha rotazione', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);

      await show(tester, renderer);

      expect(painterOf(tester).rotation, isNull);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('durante la rotazione il pittore la riceve a ogni fotogramma', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);

      renderer.animateRotation(const [_y], CubeState.solved, turnedY);
      await tester.pump();

      expect(painterOf(tester).rotation, CubeRotation3D(const [_y], 0));
      expect(painterOf(tester).turn, isNull);

      await tester.pump(const Duration(milliseconds: 125));

      expect(painterOf(tester).rotation!.progress, closeTo(0.5, 0.01));
      expect(tester.hasRunningAnimations, isTrue);
    });

    testWidgets('a fine rotazione il cubo è fermo e il ticker si ferma', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);
      renderer.animateRotation(const [_y], CubeState.solved, turnedY);
      await tester.pump();

      await tester.pump(renderer.rotationDuration);

      expect(painterOf(tester).rotation, isNull);
      expect(tester.hasRunningAnimations, isFalse);
      final expected = Cube3DRenderer();
      expected.showState(CubeState.solved, turnedY);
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

    testWidgets('durante la rotazione i colori sono quelli di prima', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);
      renderer.animateRotation(const [_y], CubeState.solved, turnedY);
      await tester.pump();

      await tester.pump(const Duration(milliseconds: 100));

      for (final position in Face.values) {
        expect(
          painterOf(tester).stickerColor(position, 4),
          cubeFaceColors[position],
          reason: 'faccia $position',
        );
      }
    });

    testWidgets('la rotazione che aspetta una mossa parte alla sua fine', (
      tester,
    ) async {
      final renderer = Cube3DRenderer();
      addTearDown(renderer.dispose);
      await show(tester, renderer);
      const move = Move(Face.right, Turn.clockwise);
      renderer.animateMove(move);
      renderer.animateRotation(
        const [_y],
        CubeState.solved.apply(move),
        turnedY,
      );
      await tester.pump();

      expect(painterOf(tester).turn, const LayerTurn(move, 0));
      expect(painterOf(tester).rotation, isNull);

      await tester.pump(renderer.moveDuration);

      expect(painterOf(tester).turn, isNull);
      expect(painterOf(tester).rotation, isNotNull);
      expect(tester.hasRunningAnimations, isTrue);

      await tester.pump(renderer.rotationDuration);

      expect(painterOf(tester).rotation, isNull);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
