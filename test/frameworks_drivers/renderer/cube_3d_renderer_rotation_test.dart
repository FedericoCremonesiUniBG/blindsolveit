import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_rotation_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

import '../../fixtures/move_text.dart';

// La rotazione del cubo intero (card #82): il renderer la fa girare come un
// solido in una durata sua, e tiene in coda quella che arriva durante una
// mossa. I colori restano quelli di prima fino alla fine, perché gli sticker
// girano insieme al cubo.

const _x = RotationMove(RotationAxis.x, Turn.clockwise);
const _y = RotationMove(RotationAxis.y, Turn.clockwise);
const _right = Move(Face.right, Turn.clockwise);
const _up = Move(Face.up, Turn.clockwise);

/// Un cubo mescolato, perché i colori cambino con ogni orientazione.
final _scrambled = CubeState.solved.applyAll(readMoves("R U R' U'"));

/// Il cubo tenuto con la faccia R davanti, dopo `y`.
final _turnedY = Orientation.standard.rotated(RotationAxis.y, Turn.clockwise);

/// Il cubo dopo `y` e poi `x`.
final _turnedYX = _turnedY.rotated(RotationAxis.x, Turn.clockwise);

/// I 54 colori mostrati dal renderer, nell'ordine di Kociemba.
List<Color> _colorsOf(Cube3DRenderer renderer) => [
  for (final position in Face.values)
    for (var index = 0; index < 9; index++)
      renderer.stickerColor(position, index),
];

/// I colori di [userState] tenuto in [orientation], mostrati di colpo.
List<Color> _shown(CubeState userState, Orientation orientation) {
  final reference = Cube3DRenderer();
  reference.showState(userState, orientation);
  return _colorsOf(reference);
}

/// Un renderer che mostra [_scrambled] nell'orientazione standard.
Cube3DRenderer _newRenderer({Duration? rotationDuration}) {
  final renderer = rotationDuration == null
      ? Cube3DRenderer()
      : Cube3DRenderer(rotationDuration: rotationDuration);
  renderer.showState(_scrambled, Orientation.standard);
  return renderer;
}

void main() {
  group('Cube3DRenderer: rotazione del cubo intero', () {
    test("all'inizio nessuna rotazione è in corso e dura 250 ms", () {
      final renderer = Cube3DRenderer();

      expect(renderer.rotation, isNull);
      expect(renderer.rotationDuration, const Duration(milliseconds: 250));
    });

    test('una durata della rotazione che non è positiva non è ammessa', () {
      expect(
        () => Cube3DRenderer(rotationDuration: Duration.zero),
        throwsAssertionError,
      );
    });

    test("animateRotation avvia il giro dal cubo com'è, con un avviso", () {
      final renderer = _newRenderer();
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.animateRotation(const [_y], _scrambled, _turnedY);

      expect(renderer.isAnimating, isTrue);
      expect(renderer.rotation, CubeRotation3D(const [_y], 0));
      expect(renderer.turn, isNull);
      expect(_colorsOf(renderer), _shown(_scrambled, Orientation.standard));
      expect(notifications, 1);
    });

    test("l'orientazione è subito quella di arrivo", () {
      final renderer = _newRenderer();

      renderer.animateRotation(const [_y], _scrambled, _turnedY);

      expect(renderer.orientation, _turnedY);
    });

    test('a metà della durata la rotazione è a metà, con un avviso', () {
      final renderer = _newRenderer();
      renderer.animateRotation(const [_y], _scrambled, _turnedY);
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.advance(const Duration(milliseconds: 125));

      expect(renderer.isAnimating, isTrue);
      expect(renderer.rotation!.rotations, const [_y]);
      expect(renderer.rotation!.progress, closeTo(0.5, 0.01));
      expect(notifications, 1);
    });

    test('la rotazione parte e arriva piano e non torna mai indietro', () {
      final renderer = _newRenderer(
        rotationDuration: const Duration(milliseconds: 100),
      );
      renderer.animateRotation(const [_y], _scrambled, _turnedY);

      var last = 0.0;
      for (var step = 1; step < 10; step++) {
        renderer.advance(const Duration(milliseconds: 10));

        final progress = renderer.rotation!.progress;
        expect(progress, greaterThanOrEqualTo(last), reason: 'passo $step');
        if (step == 2) expect(progress, lessThan(0.2));
        if (step == 8) expect(progress, greaterThan(0.8));
        last = progress;
      }
      renderer.advance(const Duration(milliseconds: 10));

      expect(renderer.isAnimating, isFalse);
    });

    test('i colori restano quelli di prima fino alla fine del giro', () {
      final renderer = _newRenderer();
      final before = _shown(_scrambled, Orientation.standard);
      renderer.animateRotation(const [_y], _scrambled, _turnedY);

      renderer.advance(const Duration(milliseconds: 100));
      renderer.advance(const Duration(milliseconds: 100));

      expect(renderer.isAnimating, isTrue);
      expect(_colorsOf(renderer), before);
    });

    test('alla fine della durata il cubo è nello stato di arrivo', () {
      final renderer = _newRenderer();
      renderer.animateRotation(const [_y], _scrambled, _turnedY);

      renderer.advance(renderer.rotationDuration);

      expect(renderer.isAnimating, isFalse);
      expect(renderer.rotation, isNull);
      expect(renderer.orientation, _turnedY);
      expect(_colorsOf(renderer), _shown(_scrambled, _turnedY));
    });

    test('la rotazione dura più di una mossa', () {
      final renderer = _newRenderer();
      renderer.animateRotation(const [_y], _scrambled, _turnedY);

      renderer.advance(renderer.moveDuration);

      expect(renderer.isAnimating, isTrue);
      expect(renderer.rotation, isNotNull);

      renderer.advance(renderer.rotationDuration - renderer.moveDuration);

      expect(renderer.isAnimating, isFalse);
    });

    test('la durata della rotazione si può cambiare', () {
      final renderer = _newRenderer(
        rotationDuration: const Duration(milliseconds: 400),
      );
      renderer.animateRotation(const [_y], _scrambled, _turnedY);

      renderer.advance(const Duration(milliseconds: 250));

      expect(renderer.isAnimating, isTrue);

      renderer.advance(const Duration(milliseconds: 150));

      expect(renderer.isAnimating, isFalse);
    });

    test('due rotazioni di fila sono un giro solo, con i due passi', () {
      final renderer = _newRenderer();

      renderer.animateRotation(const [_y, _x], _scrambled, _turnedYX);

      expect(renderer.rotation!.rotations, const [_y, _x]);
      expect(renderer.orientation, _turnedYX);

      renderer.advance(renderer.rotationDuration);

      expect(renderer.isAnimating, isFalse);
      expect(_colorsOf(renderer), _shown(_scrambled, _turnedYX));
    });

    test('un tempo più lungo della durata chiude la rotazione una volta', () {
      final renderer = _newRenderer();
      renderer.animateRotation(const [_y], _scrambled, _turnedY);
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.advance(const Duration(seconds: 1));
      renderer.advance(const Duration(seconds: 1));

      expect(renderer.isAnimating, isFalse);
      expect(notifications, 1);
    });

    test('senza rotazioni da fare mostra lo stato di colpo, con un avviso', () {
      final renderer = _newRenderer();
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.animateRotation(const [], _scrambled, _turnedY);

      expect(renderer.isAnimating, isFalse);
      expect(renderer.rotation, isNull);
      expect(renderer.orientation, _turnedY);
      expect(_colorsOf(renderer), _shown(_scrambled, _turnedY));
      expect(notifications, 1);
    });

    test('mostrare uno stato annulla la rotazione in corso', () {
      final renderer = _newRenderer();
      renderer.animateRotation(const [_y], _scrambled, _turnedY);
      renderer.advance(const Duration(milliseconds: 100));
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.showState(CubeState.solved, Orientation.standard);

      expect(renderer.isAnimating, isFalse);
      expect(renderer.rotation, isNull);
      expect(renderer.orientation, Orientation.standard);
      expect(
        _colorsOf(renderer),
        _shown(CubeState.solved, Orientation.standard),
      );
      expect(notifications, 1);
    });

    test('una mossa nuova completa subito la rotazione in corso', () {
      final renderer = _newRenderer();
      renderer.animateRotation(const [_y], _scrambled, _turnedY);
      renderer.advance(const Duration(milliseconds: 100));

      renderer.animateMove(_right);

      expect(renderer.rotation, isNull);
      expect(renderer.turn, const LayerTurn(_right, 0));
      expect(renderer.orientation, _turnedY);
      expect(_colorsOf(renderer), _shown(_scrambled, _turnedY));

      renderer.advance(renderer.moveDuration);

      expect(renderer.isAnimating, isFalse);
      expect(_colorsOf(renderer), _shown(_scrambled.apply(_right), _turnedY));
    });

    test('una rotazione nuova completa subito quella in corso', () {
      final renderer = _newRenderer();
      renderer.animateRotation(const [_y], _scrambled, _turnedY);
      renderer.advance(const Duration(milliseconds: 100));

      renderer.animateRotation(const [_x], _scrambled, _turnedYX);

      expect(renderer.rotation, CubeRotation3D(const [_x], 0));
      expect(renderer.orientation, _turnedYX);
      expect(_colorsOf(renderer), _shown(_scrambled, _turnedY));

      renderer.advance(renderer.rotationDuration);

      expect(renderer.isAnimating, isFalse);
      expect(_colorsOf(renderer), _shown(_scrambled, _turnedYX));
    });
  });

  group('Cube3DRenderer: rotazione che arriva durante una mossa', () {
    final afterRight = _scrambled.apply(_right);

    /// Un renderer con la mossa R in corso e `y` che aspetta, come quando
    /// l'ultima mossa dello scramble è ancora in volo all'inizio del memo.
    Cube3DRenderer waiting() {
      final renderer = _newRenderer();
      renderer.animateMove(_right);
      renderer.animateRotation(const [_y], afterRight, _turnedY);
      return renderer;
    }

    test('una rotazione durante una mossa aspetta la fine della mossa', () {
      final renderer = _newRenderer();
      renderer.animateMove(_right);
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.animateRotation(const [_y], afterRight, _turnedY);

      expect(renderer.isAnimating, isTrue);
      expect(renderer.turn, const LayerTurn(_right, 0));
      expect(renderer.rotation, isNull);
      expect(renderer.orientation, Orientation.standard);
      expect(_colorsOf(renderer), _shown(_scrambled, Orientation.standard));
      expect(notifications, 0);
    });

    test('a fine mossa parte la rotazione in attesa', () {
      final renderer = waiting();
      var notifications = 0;
      renderer.addListener(() => notifications++);

      renderer.advance(renderer.moveDuration);

      expect(renderer.turn, isNull);
      expect(renderer.rotation, CubeRotation3D(const [_y], 0));
      expect(renderer.orientation, _turnedY);
      expect(_colorsOf(renderer), _shown(afterRight, Orientation.standard));
      expect(notifications, 1);
    });

    test('alla fine della rotazione il cubo ha mossa e orientazione', () {
      final renderer = waiting();

      renderer.advance(renderer.moveDuration);
      renderer.advance(renderer.rotationDuration);

      expect(renderer.isAnimating, isFalse);
      expect(renderer.rotation, isNull);
      expect(_colorsOf(renderer), _shown(afterRight, _turnedY));
    });

    test('un tempo lungo non salta la rotazione in attesa', () {
      final renderer = waiting();

      renderer.advance(const Duration(seconds: 1));

      expect(renderer.turn, isNull);
      expect(renderer.rotation, CubeRotation3D(const [_y], 0));
    });

    test('una mossa nuova completa la mossa e la rotazione in attesa', () {
      final renderer = waiting();

      renderer.animateMove(_up);

      expect(renderer.rotation, isNull);
      expect(renderer.turn, const LayerTurn(_up, 0));
      expect(renderer.orientation, _turnedY);
      expect(_colorsOf(renderer), _shown(afterRight, _turnedY));

      renderer.advance(renderer.moveDuration);

      expect(renderer.isAnimating, isFalse);
      expect(_colorsOf(renderer), _shown(afterRight.apply(_up), _turnedY));
    });

    test('una seconda rotazione completa la mossa e la prima rotazione', () {
      final renderer = waiting();

      renderer.animateRotation(const [_x], afterRight, _turnedYX);

      expect(renderer.turn, isNull);
      expect(renderer.rotation, CubeRotation3D(const [_x], 0));
      expect(renderer.orientation, _turnedYX);
      expect(_colorsOf(renderer), _shown(afterRight, _turnedY));
    });

    test('mostrare uno stato annulla anche la rotazione in attesa', () {
      final renderer = waiting();

      renderer.showState(_scrambled, Orientation.standard);
      renderer.advance(renderer.rotationDuration);

      expect(renderer.isAnimating, isFalse);
      expect(renderer.rotation, isNull);
      expect(renderer.orientation, Orientation.standard);
      expect(_colorsOf(renderer), _shown(_scrambled, Orientation.standard));
    });
  });
}
