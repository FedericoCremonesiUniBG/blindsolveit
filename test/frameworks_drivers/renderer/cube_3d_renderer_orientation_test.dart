import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';

// L'orientamento con cui il renderer mostra il cubo (card #77): la schermata
// del tutorial lo legge per sapere dove si vedono gli sticker in evidenza.

void main() {
  final turned = Orientation.standard.rotated(RotationAxis.y, Turn.clockwise);

  group('Cube3DRenderer: orientation', () {
    test("parte con l'orientamento standard", () {
      expect(Cube3DRenderer().orientation, Orientation.standard);
    });

    test('showState lo cambia', () {
      final renderer = Cube3DRenderer();

      renderer.showState(CubeState.solved, turned);

      expect(renderer.orientation, turned);
    });

    test('un altro showState lo sostituisce', () {
      final renderer = Cube3DRenderer();
      renderer.showState(CubeState.solved, turned);

      renderer.showState(CubeState.solved, Orientation.standard);

      expect(renderer.orientation, Orientation.standard);
    });

    test('una mossa animata non lo cambia', () {
      final renderer = Cube3DRenderer();
      renderer.showState(CubeState.solved, turned);

      renderer.animateMove(const Move(Face.up, Turn.clockwise));

      expect(renderer.orientation, turned);
      expect(renderer.isAnimating, isTrue);

      renderer.advance(renderer.moveDuration);

      expect(renderer.orientation, turned);
      expect(renderer.isAnimating, isFalse);
    });

    test('avvisa chi ascolta quando cambia', () {
      final renderer = Cube3DRenderer();
      var calls = 0;
      renderer.addListener(() => calls++);

      renderer.showState(CubeState.solved, turned);

      expect(calls, 1);
    });
  });
}
