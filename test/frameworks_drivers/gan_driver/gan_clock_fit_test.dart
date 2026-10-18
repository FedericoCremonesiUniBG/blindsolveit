import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_clock_fit.dart';

import '../../fixtures/gan_i4_capture.dart';

void main() {
  final capture = GanI4Capture.load();
  final recorded = [
    for (final m in capture.moves)
      GanTimedMove(
        move: m.move,
        localTimestamp: m.localTimestamp,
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
        fitted.map((m) => m.localTimestamp).toList(),
        recorded.map((m) => m.localTimestamp).toList(),
      );
    });

    test('ricava l\'istante di una mossa persa da quelle vicine', () {
      final fitted = fitCubeTimestamps(const [
        GanTimedMove(move: 'R', localTimestamp: 1000, cubeTimestamp: 5000),
        GanTimedMove(move: 'U', localTimestamp: null, cubeTimestamp: null),
        GanTimedMove(move: "R'", localTimestamp: 1200, cubeTimestamp: 5200),
      ]);
      expect(fitted.map((m) => m.cubeTimestamp).toList(), [0, 150, 200]);
    });

    test('una lista vuota resta vuota', () {
      expect(fitCubeTimestamps([]), isEmpty);
    });

    test('rifiuta una lista in cui nessuna mossa ha l\'istante del cubo', () {
      expect(
        () => fitCubeTimestamps(const [
          GanTimedMove(move: 'R', localTimestamp: 1000, cubeTimestamp: null),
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
        GanTimedMove(move: 'R', localTimestamp: 1000, cubeTimestamp: 5000),
        GanTimedMove(move: 'U', localTimestamp: 1500, cubeTimestamp: 5600),
        GanTimedMove(move: "R'", localTimestamp: 2000, cubeTimestamp: 6200),
      ]);
      expect(skew, closeTo(20, 1e-9));
    });

    test('senza mosse lo scarto è 0', () {
      expect(cubeClockSkewPercent([]), 0);
    });
  });
}
