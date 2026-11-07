import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';

// I valori attesi vengono da un modello in Python con le formule scritte per
// esteso: due rotazioni, la prospettiva e il controllo della faccia rivolta
// verso la camera. Nel codice la vista è una Matrix4.

/// Azimut, elevazione e le facce che la camera vede con distanza 9.
const _visibleFaces = <(double, double, List<Face>)>[
  (30.0, 25.0, [Face.up, Face.right, Face.front]),
  (0.0, 0.0, [Face.front]),
  (180.0, 0.0, [Face.back]),
  (90.0, 0.0, [Face.right]),
  (-90.0, 0.0, [Face.left]),
  (30.0, -25.0, [Face.right, Face.front, Face.down]),
  (-30.0, 25.0, [Face.up, Face.front, Face.left]),
  (210.0, 25.0, [Face.up, Face.left, Face.back]),
  (0.0, 80.0, [Face.up, Face.front]),
  (45.0, 60.0, [Face.up, Face.right, Face.front]),
];

/// Con la vista predefinita (azimut 30, elevazione 25, distanza 9): un punto
/// del cubo e dove cade sullo schermo.
const _projected = <(Vec3, double, double)>[
  (Vec3(0.0, 0.0, 1.5), -0.8628765596620679, 0.6316224503593437),
  (Vec3(1.5, 0.0, 0.0), 1.4051640309530369, 0.342858291238845),
  (Vec3(0.0, 1.5, 0.0), 0.0, -1.4624729785620834),
  (Vec3(1.5, 1.5, 1.5), 0.7591539047578818, -0.68236252390149),
  (Vec3(-1.5, -1.5, 1.5), -2.0184629045967712, 1.5677473425932245),
  (Vec3(1.0, 1.5, -1.0), 1.4134864658642776, -1.566758214337135),
];

Set<Face> _facing(CubeProjection projection) => {
  for (final face in CubeModel3D.faces)
    if (projection.isFacing(face)) face.position,
};

void main() {
  group('CubeProjection: facce visibili', () {
    test('una camera vede le facce rivolte verso di sé', () {
      for (final (azimuth, elevation, faces) in _visibleFaces) {
        final projection = CubeProjection(
          azimuthDegrees: azimuth,
          elevationDegrees: elevation,
        );

        expect(
          _facing(projection),
          faces.toSet(),
          reason: 'azimut $azimuth, elevazione $elevation',
        );
      }
    });

    test('la vista predefinita mostra U, F e R', () {
      expect(_facing(CubeProjection()), {Face.up, Face.front, Face.right});
    });

    test('con la camera di fronte si vede solo F', () {
      final projection = CubeProjection(azimuthDegrees: 0, elevationDegrees: 0);

      expect(_facing(projection), {Face.front});
    });
  });

  group('CubeProjection: proiezione', () {
    test('i punti del cubo cadono dove dice il modello', () {
      final projection = CubeProjection();

      for (final (point, x, y) in _projected) {
        final screen = projection.project(point);

        expect(screen.dx, closeTo(x, 1e-9), reason: '$point, x');
        expect(screen.dy, closeTo(y, 1e-9), reason: '$point, y');
      }
    });

    test('con un\'altra camera il punto cade dove dice il modello', () {
      final projection = CubeProjection(
        azimuthDegrees: 60,
        elevationDegrees: 10,
        distance: 12,
      );

      final screen = projection.project(const Vec3(1, -0.5, 1.5));

      expect(screen.dx, closeTo(-0.91359101923376, 1e-9));
      expect(screen.dy, closeTo(0.8838471459423172, 1e-9));
    });

    test('di fronte il centro della faccia F cade al centro dello schermo', () {
      final projection = CubeProjection(azimuthDegrees: 0, elevationDegrees: 0);

      final center = projection.project(CubeModel3D.face(Face.front).center);

      expect(center.dx, closeTo(0, 1e-12));
      expect(center.dy, closeTo(0, 1e-12));
    });

    test('di fronte l\'angolo in alto a destra di F sta in alto a destra', () {
      final projection = CubeProjection(azimuthDegrees: 0, elevationDegrees: 0);

      final corner = projection.project(const Vec3(1.5, 1.5, 1.5));

      expect(corner.dx, closeTo(1.7999999999999998, 1e-9));
      expect(corner.dy, closeTo(-1.7999999999999998, 1e-9));
    });

    test('nella vista predefinita F sta a sinistra di R e U in alto', () {
      final projection = CubeProjection();

      final front = projection.project(CubeModel3D.face(Face.front).center);
      final right = projection.project(CubeModel3D.face(Face.right).center);
      final up = projection.project(CubeModel3D.face(Face.up).center);

      expect(front.dx, lessThan(right.dx));
      expect(up.dy, lessThan(front.dy));
      expect(up.dy, lessThan(right.dy));
    });

    test('la vista gira soltanto: le distanze dal centro non cambiano', () {
      for (final (azimuth, elevation, _) in _visibleFaces) {
        final projection = CubeProjection(
          azimuthDegrees: azimuth,
          elevationDegrees: elevation,
        );
        const point = Vec3(1.5, -0.5, 1);

        final view = projection.toView(point);

        expect(
          math.sqrt(view.dot(view)),
          closeTo(math.sqrt(point.dot(point)), 1e-12),
          reason: 'azimut $azimuth, elevazione $elevation',
        );
      }
    });
  });

  group('CubeProjection: estensione', () {
    test('è il vertice più lontano dal centro dello schermo', () {
      expect(CubeProjection().extent, closeTo(2.5754330545657913, 1e-9));
      expect(
        CubeProjection(azimuthDegrees: 0, elevationDegrees: 0).extent,
        closeTo(1.7999999999999998, 1e-9),
      );
      expect(
        CubeProjection(distance: 20).extent,
        closeTo(2.370387414061464, 1e-9),
      );
    });
  });

  group('CubeProjection: uguaglianza', () {
    test('due viste con gli stessi valori sono uguali', () {
      expect(CubeProjection(), CubeProjection());
      expect(CubeProjection().hashCode, CubeProjection().hashCode);
      expect(CubeProjection(), isNot(CubeProjection(azimuthDegrees: 31)));
      expect(CubeProjection(), isNot(CubeProjection(elevationDegrees: 26)));
      expect(CubeProjection(), isNot(CubeProjection(distance: 10)));
    });
  });
}
