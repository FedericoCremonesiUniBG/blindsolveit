import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';

// I valori attesi vengono da un modello in Python: un cubo fisico con gli
// sticker nello spazio, numerati come nella stringa di Kociemba (lo stesso
// modello usato per la card #49). Da lì si leggono le coordinate del centro di
// ogni casella: 1,5 lungo la normale della faccia e -1, 0 o 1 sugli altri assi.

/// Per ogni faccia, il centro delle nove caselle nell'ordine 0..8.
const _expectedCenters = <Face, List<(double, double, double)>>{
  Face.up: [
    (-1.0, 1.5, -1.0),
    (0.0, 1.5, -1.0),
    (1.0, 1.5, -1.0),
    (-1.0, 1.5, 0.0),
    (0.0, 1.5, 0.0),
    (1.0, 1.5, 0.0),
    (-1.0, 1.5, 1.0),
    (0.0, 1.5, 1.0),
    (1.0, 1.5, 1.0),
  ],
  Face.right: [
    (1.5, 1.0, 1.0),
    (1.5, 1.0, 0.0),
    (1.5, 1.0, -1.0),
    (1.5, 0.0, 1.0),
    (1.5, 0.0, 0.0),
    (1.5, 0.0, -1.0),
    (1.5, -1.0, 1.0),
    (1.5, -1.0, 0.0),
    (1.5, -1.0, -1.0),
  ],
  Face.front: [
    (-1.0, 1.0, 1.5),
    (0.0, 1.0, 1.5),
    (1.0, 1.0, 1.5),
    (-1.0, 0.0, 1.5),
    (0.0, 0.0, 1.5),
    (1.0, 0.0, 1.5),
    (-1.0, -1.0, 1.5),
    (0.0, -1.0, 1.5),
    (1.0, -1.0, 1.5),
  ],
  Face.down: [
    (-1.0, -1.5, 1.0),
    (0.0, -1.5, 1.0),
    (1.0, -1.5, 1.0),
    (-1.0, -1.5, 0.0),
    (0.0, -1.5, 0.0),
    (1.0, -1.5, 0.0),
    (-1.0, -1.5, -1.0),
    (0.0, -1.5, -1.0),
    (1.0, -1.5, -1.0),
  ],
  Face.left: [
    (-1.5, 1.0, -1.0),
    (-1.5, 1.0, 0.0),
    (-1.5, 1.0, 1.0),
    (-1.5, 0.0, -1.0),
    (-1.5, 0.0, 0.0),
    (-1.5, 0.0, 1.0),
    (-1.5, -1.0, -1.0),
    (-1.5, -1.0, 0.0),
    (-1.5, -1.0, 1.0),
  ],
  Face.back: [
    (1.0, 1.0, -1.5),
    (0.0, 1.0, -1.5),
    (-1.0, 1.0, -1.5),
    (1.0, 0.0, -1.5),
    (0.0, 0.0, -1.5),
    (-1.0, 0.0, -1.5),
    (1.0, -1.0, -1.5),
    (0.0, -1.0, -1.5),
    (-1.0, -1.0, -1.5),
  ],
};

Vec3 _cross(Vec3 a, Vec3 b) =>
    Vec3(a.y * b.z - a.z * b.y, a.z * b.x - a.x * b.z, a.x * b.y - a.y * b.x);

double _distance(Vec3 a, Vec3 b) {
  final d = a - b;
  return math.sqrt(d.dot(d));
}

void main() {
  group('Vec3', () {
    test('somma, differenza, prodotto per un numero e prodotto scalare', () {
      const a = Vec3(1, 2, 3);
      const b = Vec3(4, -5, 6);

      expect(a + b, const Vec3(5, -3, 9));
      expect(a - b, const Vec3(-3, 7, -3));
      expect(a.scaled(2), const Vec3(2, 4, 6));
      expect(a.dot(b), 12);
    });

    test('uguaglianza e hashCode seguono le tre coordinate', () {
      expect(const Vec3(1, 2, 3), const Vec3(1, 2, 3));
      expect(const Vec3(1, 2, 3).hashCode, const Vec3(1, 2, 3).hashCode);
      expect(const Vec3(1, 2, 3), isNot(const Vec3(1, 2, 4)));
    });
  });

  group('CubeModel3D', () {
    test('ha le sei facce nell\'ordine di Face.values', () {
      expect(CubeModel3D.faces.map((face) => face.position), Face.values);
      for (final position in Face.values) {
        expect(CubeModel3D.face(position).position, position);
      }
    });

    test('le 54 caselle stanno dove le mette il cubo fisico', () {
      for (final MapEntry(key: position, value: centers)
          in _expectedCenters.entries) {
        final face = CubeModel3D.face(position);
        for (var index = 0; index < 9; index++) {
          final (x, y, z) = centers[index];

          expect(
            face.cellCenter(index),
            Vec3(x, y, z),
            reason: '$position, casella $index',
          );
        }
      }
    });

    test('gli assi di ogni faccia sono unitari e non specchiati', () {
      for (final face in CubeModel3D.faces) {
        final reason = 'faccia ${face.position}';

        expect(face.normal.dot(face.normal), 1, reason: reason);
        expect(face.columnAxis.dot(face.columnAxis), 1, reason: reason);
        expect(face.rowAxis.dot(face.rowAxis), 1, reason: reason);
        expect(face.normal.dot(face.columnAxis), 0, reason: reason);
        expect(face.normal.dot(face.rowAxis), 0, reason: reason);
        expect(face.columnAxis.dot(face.rowAxis), 0, reason: reason);
        // Guardando la faccia da fuori, colonne verso destra e righe verso il
        // basso: il prodotto vettoriale punta dentro il cubo.
        expect(
          _cross(face.columnAxis, face.rowAxis),
          face.normal.scaled(-1),
          reason: reason,
        );
      }
    });

    test('una casella fuori da 0..8 lancia RangeError', () {
      final face = CubeModel3D.face(Face.front);

      expect(() => face.cellCenter(-1), throwsRangeError);
      expect(() => face.cellCenter(9), throwsRangeError);
    });

    test('uno sticker è un quadrato di lato 0,92 sulla casella', () {
      for (final face in CubeModel3D.faces) {
        for (var index = 0; index < 9; index++) {
          final corners = face.stickerCorners(index);
          final side = 2 * CubeFace3D.stickerHalfSize;
          final reason = '${face.position}, casella $index';

          expect(corners, hasLength(4), reason: reason);
          for (var i = 0; i < 4; i++) {
            // I vertici stanno sul piano della faccia, a 1,5 dal centro.
            expect(corners[i].dot(face.normal), closeTo(1.5, 1e-12));
            // Ogni lato misura quanto uno sticker.
            expect(
              _distance(corners[i], corners[(i + 1) % 4]),
              closeTo(side, 1e-12),
              reason: reason,
            );
          }
          // Le diagonali hanno la stessa lunghezza e si incontrano al centro.
          expect(
            _distance(corners[0], corners[2]),
            closeTo(_distance(corners[1], corners[3]), 1e-12),
            reason: reason,
          );
          expect(
            (corners[0] + corners[2]).scaled(0.5),
            face.cellCenter(index),
            reason: reason,
          );
        }
      }
    });

    test('il corpo è il quadrato 3x3 dell\'intera faccia', () {
      for (final face in CubeModel3D.faces) {
        final corners = face.bodyCorners;

        expect(corners, hasLength(4));
        for (var i = 0; i < 4; i++) {
          expect(corners[i].dot(face.normal), closeTo(1.5, 1e-12));
          expect(
            _distance(corners[i], corners[(i + 1) % 4]),
            closeTo(3, 1e-12),
          );
        }
        expect((corners[0] + corners[2]).scaled(0.5), face.center);
      }
    });

    test('i vertici partono da in alto a sinistra e vanno in senso orario', () {
      // Per la casella 0 il primo vertice è l'angolo in alto a sinistra e il
      // secondo quello in alto a destra: il lato va nel verso delle colonne.
      for (final face in CubeModel3D.faces) {
        final corners = face.stickerCorners(0);

        expect(
          (corners[1] - corners[0]).dot(face.columnAxis),
          greaterThan(0),
          reason: 'faccia ${face.position}',
        );
        expect(
          (corners[3] - corners[0]).dot(face.rowAxis),
          greaterThan(0),
          reason: 'faccia ${face.position}',
        );
      }
    });
  });
}
