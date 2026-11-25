import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_rotation_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

const _x = RotationMove(RotationAxis.x, Turn.clockwise);
const _xBack = RotationMove(RotationAxis.x, Turn.counterclockwise);
const _x2 = RotationMove(RotationAxis.x, Turn.half);
const _y = RotationMove(RotationAxis.y, Turn.clockwise);
const _yBack = RotationMove(RotationAxis.y, Turn.counterclockwise);
const _z = RotationMove(RotationAxis.z, Turn.clockwise);
const _zBack = RotationMove(RotationAxis.z, Turn.counterclockwise);

/// Il centro della faccia in posizione [position], nel modello 3D.
Vec3 _center(Face position) => CubeModel3D.face(position).center;

/// La normale della faccia in posizione [position], nel modello 3D.
Vec3 _normal(Face position) => CubeModel3D.face(position).normal;

/// Il punto [point] dopo le [rotations] fatte una dopo l'altra con lo stesso
/// calcolo di [LayerTurn], senza fondere le rotazioni in un movimento solo.
Vec3 _oneByOne(Vec3 point, List<RotationMove> rotations) {
  var moved = point;
  for (final rotation in rotations) {
    moved = LayerTurn.rotateAbout(
      rotation.axis.index,
      -rotation.turn.quarters * math.pi / 2,
      moved,
    );
  }
  return moved;
}

/// Controlla che [actual] sia vicino a [expected], componente per componente.
void _expectNear(Vec3 actual, Vec3 expected, {String? reason}) {
  expect(actual.x, closeTo(expected.x, 1e-9), reason: reason);
  expect(actual.y, closeTo(expected.y, 1e-9), reason: reason);
  expect(actual.z, closeTo(expected.z, 1e-9), reason: reason);
}

/// Le posizioni delle facce che la camera vede quando il cubo ha fatto
/// [rotations] fino a [progress]. Ogni pannello porta gli sticker della sua
/// faccia, quindi si riconosce da quelli.
Set<Face> _visible(List<RotationMove> rotations, double progress) {
  final projection = CubeProjection();
  final panels = CubeRotation3D(rotations, progress).panels();
  return {
    for (final panel in panels)
      if (projection.isFacingCamera(panel.center, panel.normal))
        panel.stickers.first.position,
  };
}

void main() {
  group('CubeRotation3D: il movimento', () {
    test('senza rotazioni il cubo non si muove', () {
      final rotation = CubeRotation3D(const [], 1);

      expect(rotation.net.angle, 0);
      _expectNear(rotation.rotate(_center(Face.front)), _center(Face.front));
    });

    test('due rotazioni che si annullano non muovono il cubo', () {
      final rotation = CubeRotation3D(const [_x, _xBack], 1);

      expect(rotation.net.angle, closeTo(0, 1e-6));
      _expectNear(rotation.rotate(_center(Face.up)), _center(Face.up));
    });

    test('a inizio movimento ogni punto è fermo', () {
      for (final rotations in const [
        [_x],
        [_x, _y],
        [_yBack, _z],
        [_x2],
      ]) {
        final rotation = CubeRotation3D(rotations, 0);

        for (final face in Face.values) {
          _expectNear(
            rotation.rotate(_center(face)),
            _center(face),
            reason: '$rotations $face',
          );
        }
      }
    });

    test('x: la faccia davanti sale e quella in alto va dietro', () {
      final rotation = CubeRotation3D(const [_x], 1);

      _expectNear(rotation.rotate(_center(Face.front)), _center(Face.up));
      _expectNear(rotation.rotate(_center(Face.up)), _center(Face.back));
      _expectNear(rotation.rotate(_center(Face.back)), _center(Face.down));
      _expectNear(rotation.rotate(_center(Face.down)), _center(Face.front));
      _expectNear(rotation.rotate(_center(Face.right)), _center(Face.right));
      _expectNear(rotation.rotate(_center(Face.left)), _center(Face.left));
    });

    test('y: la faccia davanti va a sinistra e quella a destra davanti', () {
      final rotation = CubeRotation3D(const [_y], 1);

      _expectNear(rotation.rotate(_center(Face.front)), _center(Face.left));
      _expectNear(rotation.rotate(_center(Face.left)), _center(Face.back));
      _expectNear(rotation.rotate(_center(Face.back)), _center(Face.right));
      _expectNear(rotation.rotate(_center(Face.right)), _center(Face.front));
      _expectNear(rotation.rotate(_center(Face.up)), _center(Face.up));
    });

    test('z: la faccia in alto va a destra e quella a destra in basso', () {
      final rotation = CubeRotation3D(const [_z], 1);

      _expectNear(rotation.rotate(_center(Face.up)), _center(Face.right));
      _expectNear(rotation.rotate(_center(Face.right)), _center(Face.down));
      _expectNear(rotation.rotate(_center(Face.down)), _center(Face.left));
      _expectNear(rotation.rotate(_center(Face.left)), _center(Face.up));
      _expectNear(rotation.rotate(_center(Face.front)), _center(Face.front));
    });

    test("le rotazioni inverse girano dall'altra parte", () {
      _expectNear(
        CubeRotation3D(const [_xBack], 1).rotate(_center(Face.front)),
        _center(Face.down),
      );
      _expectNear(
        CubeRotation3D(const [_yBack], 1).rotate(_center(Face.front)),
        _center(Face.right),
      );
      _expectNear(
        CubeRotation3D(const [_zBack], 1).rotate(_center(Face.up)),
        _center(Face.left),
      );
    });

    test('un mezzo giro scambia tra loro le facce opposte', () {
      final rotation = CubeRotation3D(const [_x2], 1);

      _expectNear(rotation.rotate(_center(Face.front)), _center(Face.back));
      _expectNear(rotation.rotate(_center(Face.up)), _center(Face.down));
      _expectNear(rotation.rotate(_center(Face.right)), _center(Face.right));
    });

    test('a metà di un quarto di giro il cubo è a 45 gradi', () {
      final side = 1.5 * math.sin(math.pi / 4);

      _expectNear(
        CubeRotation3D(const [_x], 0.5).rotate(_center(Face.front)),
        Vec3(0, side, side),
      );
      _expectNear(
        CubeRotation3D(const [_y], 0.5).rotate(_center(Face.front)),
        Vec3(-side, 0, side),
      );
    });

    test('più rotazioni sono un solo movimento, che finisce uguale', () {
      for (final rotations in const [
        [_x, _y],
        [_y, _x],
        [_z, _xBack],
        [_x, _x],
        [_yBack, _zBack],
      ]) {
        final rotation = CubeRotation3D(rotations, 1);

        for (final face in Face.values) {
          _expectNear(
            rotation.rotate(_center(face)),
            _oneByOne(_center(face), rotations),
            reason: '$rotations $face',
          );
        }
      }
    });

    test('x e poi y girano di 120 gradi attorno a una diagonale', () {
      final net = CubeRotation3D(const [_x, _y], 1).net;
      final diagonal = 1 / math.sqrt(3);

      expect(net.angle, closeTo(2 * math.pi / 3, 1e-9));
      expect(net.axis.x.abs(), closeTo(diagonal, 1e-9));
      expect(net.axis.y.abs(), closeTo(diagonal, 1e-9));
      expect(net.axis.z.abs(), closeTo(diagonal, 1e-9));
    });

    test('a metà movimento il cubo ha fatto metà del giro', () {
      for (final rotations in const [
        [_x],
        [_x, _y],
        [_z, _yBack],
        [_y, _x2],
      ]) {
        final half = CubeRotation3D(rotations, 0.5);
        final whole = CubeRotation3D(rotations, 1);

        for (final face in Face.values) {
          final point = _center(face);
          _expectNear(
            half.rotate(half.rotate(point)),
            whole.rotate(point),
            reason: '$rotations $face',
          );
        }
      }
    });

    test('il movimento è un giro vero: le distanze non cambiano', () {
      final point = _center(Face.front) + _center(Face.right);
      final length = math.sqrt(point.dot(point));

      for (final progress in const [0.0, 0.25, 0.5, 0.8, 1.0]) {
        final moved = CubeRotation3D(const [_x, _y], progress).rotate(point);

        expect(math.sqrt(moved.dot(moved)), closeTo(length, 1e-9));
      }
    });

    test("l'angolo è sempre 0, 90, 120 o 180 gradi", () {
      final allowed = [0.0, math.pi / 2, 2 * math.pi / 3, math.pi];
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final angle = CubeRotation3D(from.rotationsTo(to), 1).net.angle;

          expect(
            allowed.any((value) => (value - angle).abs() < 1e-9),
            isTrue,
            reason: '${from.rotationsTo(to)}: $angle',
          );
        }
      }
    });

    test("l'asse del giro ha lunghezza 1", () {
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final axis = CubeRotation3D(from.rotationsTo(to), 1).net.axis;

          expect(axis.dot(axis), closeTo(1, 1e-9));
        }
      }
    });

    test("porta ogni faccia dove la manda l'orientazione di arrivo", () {
      // Il contenuto della posizione P è la faccia del cubo che l'orientazione
      // di partenza ci mette: alla fine sta nella posizione dove l'orientazione
      // di arrivo mette quella faccia.
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final rotation = CubeRotation3D(from.rotationsTo(to), 1);

          for (final position in Face.values) {
            final cubeFace = from.cubeFaceAt(position);
            _expectNear(
              rotation.rotate(_normal(position)),
              _normal(to.positionOf(cubeFace)),
              reason: '${from.rotationsTo(to)} $position',
            );
          }
        }
      }
    });
  });

  group('CubeRotation3D: i pannelli', () {
    test('sono sei, uno per faccia, con nove sticker ciascuno', () {
      final panels = CubeRotation3D(const [_x], 0.3).panels();

      expect(panels, hasLength(6));
      for (var i = 0; i < 6; i++) {
        expect(panels[i].stickers, hasLength(9), reason: '$i');
        expect(panels[i].stickers.map((sticker) => sticker.position).toSet(), {
          Face.values[i],
        }, reason: '$i');
        expect(panels[i].stickers.map((sticker) => sticker.index), [
          0,
          1,
          2,
          3,
          4,
          5,
          6,
          7,
          8,
        ], reason: '$i');
      }
    });

    test('a inizio movimento sono quelli del cubo fermo', () {
      final panels = CubeRotation3D(const [_x, _y], 0).panels();

      for (final face in CubeModel3D.faces) {
        final panel = panels[face.position.index];

        _expectNear(panel.center, face.center);
        _expectNear(panel.normal, face.normal);
        for (var i = 0; i < 4; i++) {
          _expectNear(panel.bodyCorners[i], face.bodyCorners[i]);
        }
        _expectNear(panel.stickers[4].corners[0], face.stickerCorners(4)[0]);
      }
    });

    test('a fine y la faccia davanti sta a sinistra, con i suoi sticker', () {
      final panel = CubeRotation3D(const [_y], 1).panels()[Face.front.index];

      _expectNear(panel.center, _center(Face.left));
      _expectNear(panel.normal, _normal(Face.left));
      final corners = CubeModel3D.face(Face.left).stickerCorners(4);
      final turned = panel.stickers[4].corners;
      // Lo sticker al centro è nello stesso posto, con gli angoli nello
      // stesso ordine o girati: bastano i quattro punti.
      for (final corner in turned) {
        expect(
          corners.any(
            (other) =>
                (other.x - corner.x).abs() < 1e-9 &&
                (other.y - corner.y).abs() < 1e-9 &&
                (other.z - corner.z).abs() < 1e-9,
          ),
          isTrue,
        );
      }
    });

    test('la camera vede a cubo fermo U, F e R', () {
      expect(_visible(const [], 0), {Face.up, Face.front, Face.right});
    });

    test('dopo y la camera vede U, la faccia R davanti e la B a destra', () {
      expect(_visible(const [_y], 1), {Face.up, Face.right, Face.back});
    });

    test('dopo x la camera vede la faccia D davanti e la F in alto', () {
      expect(_visible(const [_x], 1), {Face.down, Face.front, Face.right});
    });

    test('dopo z la camera vede F, la faccia L in alto e la U a destra', () {
      expect(_visible(const [_z], 1), {Face.front, Face.left, Face.up});
    });
  });

  group('CubeRotation3D: uguaglianza', () {
    test('è uguale con le stesse rotazioni e lo stesso punto', () {
      final a = CubeRotation3D(const [_x, _y], 0.4);
      final b = CubeRotation3D([_x, _y], 0.4);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('è diversa se cambia il punto o le rotazioni', () {
      final base = CubeRotation3D(const [_x], 0.4);

      expect(base, isNot(CubeRotation3D(const [_x], 0.5)));
      expect(base, isNot(CubeRotation3D(const [_xBack], 0.4)));
      expect(base, isNot(CubeRotation3D(const [_x, _y], 0.4)));
    });

    test('tiene una copia delle rotazioni, che non si può modificare', () {
      final list = [_x];
      final rotation = CubeRotation3D(list, 1);

      list.add(_y);

      expect(rotation.rotations, [_x]);
      expect(() => rotation.rotations.add(_z), throwsUnsupportedError);
    });

    test('si scrive con le rotazioni e il punto', () {
      final text = CubeRotation3D(const [_x, _yBack], 0.5).toString();

      expect(text, contains("x y'"));
    });
  });
}
