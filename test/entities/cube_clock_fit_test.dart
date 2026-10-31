import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_clock_fit.dart';
import 'package:blindsolveit/entities/move.dart';

import '../fixtures/gan_i4_capture.dart';
import '../fixtures/move_text.dart';

const _r = Move(Face.right, Turn.clockwise);
const _rPrime = Move(Face.right, Turn.counterclockwise);
const _u = Move(Face.up, Turn.clockwise);

void main() {
  final capture = GanI4Capture.load();
  final recorded = [
    for (final m in capture.moves)
      ClockedMove(
        move: readMoves(m.move).single,
        phoneTimestamp: m.localTimestamp,
        cubeTimestamp: m.cubeTimestamp,
      ),
  ];

  group('linearRegression', () {
    test('trova la retta che passa per punti allineati', () {
      final line = linearRegression([0, 1, 2, 3], [1, 3, 5, 7]);
      expect(line.slope, 2);
      expect(line.intercept, 1);
    });

    test('ignora le coppie in cui manca un valore', () {
      final line = linearRegression([0, null, 2], [1, 5, 5]);
      expect(line.slope, 2);
      expect(line.intercept, 1);
    });

    test('con i valori x tutti uguali la pendenza è 1', () {
      final line = linearRegression([5, 5], [8, 10]);
      expect(line.slope, 1);
      expect(line.intercept, 4);
    });

    test('senza coppie valide la pendenza è 1 e l\'intercetta 0', () {
      final line = linearRegression([null, 3], [4, null]);
      expect(line.slope, 1);
      expect(line.intercept, 0);
    });
  });

  group('fitCubeTimestamps', () {
    test('porta l\'orologio del cubo sulla scala del telefono', () {
      final fitted = fitCubeTimestamps(recorded);
      expect(fitted.map((m) => m.cubeTimestamp).toList(), [
        0,
        173,
        272,
        374,
        487,
        598,
        692,
        752,
        851,
        968,
        1130,
        1224,
        1316,
        1480,
        1576,
        1788,
        1925,
        2053,
        2124,
        2231,
        2366,
        2473,
        2540,
        2628,
        2740,
        2903,
        2988,
        3111,
        3266,
        3382,
      ]);
    });

    test('conserva le mosse e gli istanti del telefono', () {
      final fitted = fitCubeTimestamps(recorded);
      expect(
        fitted.map((m) => m.move).toList(),
        recorded.map((m) => m.move).toList(),
      );
      expect(
        fitted.map((m) => m.phoneTimestamp).toList(),
        recorded.map((m) => m.phoneTimestamp).toList(),
      );
    });

    test('ricava l\'istante di una mossa persa da quelle vicine', () {
      final fitted = fitCubeTimestamps(const [
        ClockedMove(move: _r, phoneTimestamp: 1000, cubeTimestamp: 5000),
        ClockedMove(move: _u, phoneTimestamp: null, cubeTimestamp: null),
        ClockedMove(move: _rPrime, phoneTimestamp: 1200, cubeTimestamp: 5200),
      ]);
      expect(fitted.map((m) => m.cubeTimestamp).toList(), [0, 150, 200]);
    });

    test('una lista vuota resta vuota', () {
      expect(fitCubeTimestamps([]), isEmpty);
    });

    test('rifiuta una lista in cui nessuna mossa ha l\'istante del cubo', () {
      expect(
        () => fitCubeTimestamps(const [
          ClockedMove(move: _r, phoneTimestamp: 1000, cubeTimestamp: null),
        ]),
        throwsArgumentError,
      );
    });
  });

  group('cubeClockSkewPercent', () {
    test('misura lo scarto tra l\'orologio del cubo e quello del telefono', () {
      expect(cubeClockSkewPercent(recorded), closeTo(-0.343, 1e-9));
    });

    test('un cubo più veloce del telefono dà uno scarto positivo', () {
      final skew = cubeClockSkewPercent(const [
        ClockedMove(move: _r, phoneTimestamp: 1000, cubeTimestamp: 5000),
        ClockedMove(move: _u, phoneTimestamp: 1500, cubeTimestamp: 5600),
        ClockedMove(move: _rPrime, phoneTimestamp: 2000, cubeTimestamp: 6200),
      ]);
      expect(skew, closeTo(20, 1e-9));
    });

    test('senza mosse lo scarto è 0', () {
      expect(cubeClockSkewPercent([]), 0);
    });
  });
}
