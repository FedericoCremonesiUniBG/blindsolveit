import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';

import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/move_text.dart';

// La vista che gira come un solido (card #82): ogni rotazione, ogni ritorno
// alla vista di partenza e ogni cambio di orientazione è una sola chiamata
// alla scena, con le rotazioni più corte che portano da come il cubo è
// mostrato a come va mostrato. Lo stato del cubo non cambia.

/// Tutte le rotazioni della vista: i tre assi, nei tre giri.
final _allRotations = <RotationMove>[
  for (final axis in RotationAxis.values)
    for (final turn in Turn.values) RotationMove(axis, turn),
];

/// Un cubo mescolato, perché lo stato mostrato cambi con ogni orientazione.
final _scrambled = CubeState.solved.applyAll(readMoves("R U R' U' F"));

/// La chiamata alla scena per far girare il cubo di [rotations].
String _rotationCall(List<RotationMove> rotations) =>
    'animateRotation ${rotations.join(' ')}';

void main() {
  late FakeScene3D scene;
  late Cube3DPresenter presenter;

  setUp(() {
    scene = FakeScene3D();
    presenter = Cube3DPresenter(scene);
    presenter.showState(_scrambled, Orientation.standard);
    scene.calls.clear();
    scene.rotationCalls.clear();
  });

  group('Cube3DPresenter: rotateView gira il cubo intero', () {
    test('ognuna delle nove rotazioni è una sola animateRotation', () {
      for (final rotation in _allRotations) {
        final single = FakeScene3D();
        final other = Cube3DPresenter(single);
        other.showState(_scrambled, Orientation.standard);
        single.calls.clear();

        other.rotateView(rotation.axis, rotation.turn);

        expect(single.calls, [
          _rotationCall([rotation]),
        ], reason: '$rotation');
      }
    });

    test('la scena finisce con la vista che il presenter dichiara', () {
      for (final rotation in _allRotations) {
        final single = FakeScene3D();
        final other = Cube3DPresenter(single);
        other.showState(_scrambled, Orientation.standard);

        other.rotateView(rotation.axis, rotation.turn);

        expect(single.orientation, other.view, reason: '$rotation');
        expect(
          single.userState,
          other.view.userStateFor(_scrambled),
          reason: '$rotation',
        );
      }
    });

    test('lo stato del cubo non cambia', () {
      presenter.rotateView(RotationAxis.x, Turn.clockwise);
      presenter.rotateView(RotationAxis.y, Turn.half);

      expect(presenter.cubeState, _scrambled);
    });

    test("le rotazioni di fila partono ognuna da dov'era la vista", () {
      presenter.rotateView(RotationAxis.x, Turn.clockwise);
      presenter.rotateView(RotationAxis.y, Turn.clockwise);
      presenter.rotateView(RotationAxis.z, Turn.counterclockwise);

      expect(scene.calls, [
        'animateRotation x',
        'animateRotation y',
        "animateRotation z'",
      ]);
    });

    test("quattro x di fila riportano la vista com'era, uno alla volta", () {
      for (var i = 0; i < 4; i++) {
        presenter.rotateView(RotationAxis.x, Turn.clockwise);
      }

      expect(scene.calls, List.filled(4, 'animateRotation x'));
      expect(presenter.view, Orientation.standard);
      expect(presenter.isViewTurned, isFalse);
    });

    test('la rotazione contraria torna indietro con un giro solo', () {
      presenter.rotateView(RotationAxis.z, Turn.clockwise);

      presenter.rotateView(RotationAxis.z, Turn.counterclockwise);

      expect(scene.calls.last, "animateRotation z'");
      expect(presenter.view, Orientation.standard);
    });
  });

  group('Cube3DPresenter: resetView gira il cubo intero', () {
    test('riporta la vista con le rotazioni più corte, al massimo due', () {
      presenter.rotateView(RotationAxis.x, Turn.clockwise);
      presenter.rotateView(RotationAxis.y, Turn.clockwise);
      final before = presenter.view;
      scene.calls.clear();
      scene.rotationCalls.clear();

      presenter.resetView();

      expect(scene.calls, hasLength(1));
      expect(scene.rotationCalls, hasLength(1));
      final rotations = scene.rotationCalls.single;
      expect(rotations.length, lessThanOrEqualTo(2));
      var turned = before;
      for (final rotation in rotations) {
        turned = turned.rotated(rotation.axis, rotation.turn);
      }
      expect(turned, presenter.hand);
      expect(scene.orientation, presenter.hand);
    });

    test('senza una vista girata non fa niente', () {
      presenter.resetView();

      expect(scene.calls, isEmpty);
    });
  });

  group('Cube3DPresenter: holdAs gira il cubo intero', () {
    test('dallo standard dà le rotazioni di partenza di ogni orientazione', () {
      for (final orientation in Orientation.all) {
        final single = FakeScene3D();
        final other = Cube3DPresenter(single);
        other.showState(_scrambled, Orientation.standard);
        single.calls.clear();

        other.holdAs(orientation);

        expect(
          single.calls,
          orientation == Orientation.standard
              ? ['showState']
              : [_rotationCall(orientation.startRotations)],
          reason: '$orientation',
        );
        expect(single.orientation, orientation);
      }
    });

    test("da un'orientazione a un'altra gira solo della differenza", () {
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final single = FakeScene3D();
          final other = Cube3DPresenter(single);
          other.showState(_scrambled, from);
          single.calls.clear();

          other.holdAs(to);

          final rotations = from.rotationsTo(to);
          expect(
            single.calls,
            rotations.isEmpty ? ['showState'] : [_rotationCall(rotations)],
            reason: '$from -> $to',
          );
          expect(single.orientation, to, reason: '$from -> $to');
          expect(
            single.userState,
            to.userStateFor(_scrambled),
            reason: '$from -> $to',
          );
        }
      }
    });

    test('dopo una rotazione della vista torna indietro con la contraria', () {
      presenter.rotateView(RotationAxis.x, Turn.clockwise);
      scene.calls.clear();

      presenter.holdAs(Orientation.standard);

      expect(scene.calls, ["animateRotation x'"]);
      expect(presenter.isViewTurned, isFalse);
    });

    test('con la stessa orientazione e la vista dritta mostra di colpo', () {
      presenter.holdAs(Orientation.standard);

      expect(scene.calls, ['showState']);
      expect(scene.rotationCalls, isEmpty);
    });
  });

  group('Cube3DPresenter: quello che resta senza movimento', () {
    test('showState mostra di colpo anche con la vista girata', () {
      presenter.rotateView(RotationAxis.x, Turn.clockwise);
      scene.calls.clear();

      presenter.showState(_scrambled, Orientation.standard);

      expect(scene.calls, ['showState']);
      expect(scene.orientation, presenter.view);
      expect(presenter.isViewTurned, isTrue);
    });

    test('dopo una rotazione una mossa del cubo usa la vista nuova', () {
      presenter.rotateView(RotationAxis.y, Turn.clockwise);
      scene.calls.clear();

      presenter.showCubeMove(const Move(Face.right, Turn.clockwise));

      // Dopo y la faccia R del cubo sta davanti.
      expect(scene.calls, ['animateMove F']);
    });

    test('una mossa scritta gira la faccia che la vista mostra lì', () {
      presenter.rotateView(RotationAxis.y, Turn.clockwise);
      scene.calls.clear();

      presenter.showWrittenMove(const FaceMove(Face.right, Turn.clockwise));

      expect(scene.calls, ['animateMove F']);
    });
  });
}
