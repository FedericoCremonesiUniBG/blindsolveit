import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_touch_rotation.dart';

const _x = RotationMove(RotationAxis.x, Turn.clockwise);
const _xBack = RotationMove(RotationAxis.x, Turn.counterclockwise);
const _y = RotationMove(RotationAxis.y, Turn.clockwise);
const _yBack = RotationMove(RotationAxis.y, Turn.counterclockwise);
const _z = RotationMove(RotationAxis.z, Turn.clockwise);
const _zBack = RotationMove(RotationAxis.z, Turn.counterclockwise);

const _cubeKey = ValueKey('cube');

void main() {
  late List<RotationMove> calls;

  setUp(() => calls = []);

  void onRotate(RotationAxis axis, Turn turn) =>
      calls.add(RotationMove(axis, turn));

  /// Mostra un quadrato di 300 pixel che reagisce ai gesti, in cima a sinistra.
  Future<void> showCube(
    WidgetTester tester, {
    double areaFraction = CubeTouchRotation.defaultAreaFraction,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              CubeTouchRotation(
                onRotate: onRotate,
                areaFraction: areaFraction,
                child: const SizedBox(key: _cubeKey, width: 300, height: 300),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Il punto del cubo a [x] e [y] pixel dall'angolo in alto a sinistra.
  Offset inCube(WidgetTester tester, double x, double y) =>
      tester.getTopLeft(find.byKey(_cubeKey)) + Offset(x, y);

  /// Fa scorrere un dito da [from] di [total], a [steps] passi.
  Future<void> swipeFrom(
    WidgetTester tester,
    Offset from,
    Offset total, {
    int steps = 6,
  }) async {
    final gesture = await tester.startGesture(from);
    for (var i = 0; i < steps; i++) {
      await gesture.moveBy(total / steps.toDouble());
    }
    await gesture.up();
    await tester.pump();
  }

  /// Fa scorrere un dito dal centro del cubo di [total], a [steps] passi.
  Future<void> swipe(WidgetTester tester, Offset total, {int steps = 6}) {
    return swipeFrom(
      tester,
      tester.getCenter(find.byKey(_cubeKey)),
      total,
      steps: steps,
    );
  }

  /// Fa girare due dita attorno al centro del cubo di [angle] radianti (oltre
  /// zero in senso orario sullo schermo), a [steps] passi.
  Future<void> twist(WidgetTester tester, double angle, {int steps = 8}) async {
    final center = tester.getCenter(find.byKey(_cubeKey));
    Offset arm(double a) => Offset(math.cos(a), math.sin(a)) * 50;
    final first = await tester.startGesture(center - arm(0), pointer: 1);
    final second = await tester.startGesture(center + arm(0), pointer: 2);
    for (var i = 1; i <= steps; i++) {
      final a = angle * i / steps;
      await first.moveTo(center - arm(a));
      await second.moveTo(center + arm(a));
    }
    await first.up();
    await second.up();
    await tester.pump();
  }

  /// Sposta due dita insieme di [total], senza girarle.
  Future<void> dragTwoFingers(WidgetTester tester, Offset total) async {
    final center = tester.getCenter(find.byKey(_cubeKey));
    final first = await tester.startGesture(
      center + const Offset(-50, 0),
      pointer: 1,
    );
    final second = await tester.startGesture(
      center + const Offset(50, 0),
      pointer: 2,
    );
    for (var i = 0; i < 6; i++) {
      await first.moveBy(total / 6);
      await second.moveBy(total / 6);
    }
    await first.up();
    await second.up();
    await tester.pump();
  }

  group('CubeTouchRotation: scorrimento con un dito', () {
    testWidgets("a destra gira la vista con y'", (tester) async {
      await showCube(tester);

      await swipe(tester, const Offset(90, 0));

      expect(calls, [_yBack]);
    });

    testWidgets('a sinistra gira la vista con y', (tester) async {
      await showCube(tester);

      await swipe(tester, const Offset(-90, 0));

      expect(calls, [_y]);
    });

    testWidgets('in alto gira la vista con x', (tester) async {
      await showCube(tester);

      await swipe(tester, const Offset(0, -90));

      expect(calls, [_x]);
    });

    testWidgets("in basso gira la vista con x'", (tester) async {
      await showCube(tester);

      await swipe(tester, const Offset(0, 90));

      expect(calls, [_xBack]);
    });

    testWidgets('uno scorrimento in diagonale vale per il lato più lungo', (
      tester,
    ) async {
      await showCube(tester);

      await swipe(tester, const Offset(40, -100));

      expect(calls, [_x]);
    });

    testWidgets('un dito che continua a scorrere dà una rotazione sola', (
      tester,
    ) async {
      await showCube(tester);

      await swipe(tester, const Offset(300, 0), steps: 20);

      expect(calls, [_yBack]);
    });

    testWidgets("ogni gesto dà una rotazione, uno dopo l'altro", (
      tester,
    ) async {
      await showCube(tester);

      await swipe(tester, const Offset(90, 0));
      await swipe(tester, const Offset(0, -90));
      await swipe(tester, const Offset(-90, 0));

      expect(calls, [_yBack, _x, _y]);
    });

    testWidgets('un tocco senza spostamento non gira niente', (tester) async {
      await showCube(tester);

      await tester.tap(find.byKey(_cubeKey), warnIfMissed: false);
      await tester.pump();

      expect(calls, isEmpty);
    });

    testWidgets('uno spostamento troppo corto non gira niente', (tester) async {
      await showCube(tester);

      await swipe(tester, const Offset(10, 0), steps: 2);

      expect(calls, isEmpty);
    });
  });

  group('CubeTouchRotation: torsione con due dita', () {
    testWidgets('in senso orario gira la vista con z', (tester) async {
      await showCube(tester);

      await twist(tester, 0.9);

      expect(calls, [_z]);
    });

    testWidgets("in senso antiorario gira la vista con z'", (tester) async {
      await showCube(tester);

      await twist(tester, -0.9);

      expect(calls, [_zBack]);
    });

    testWidgets('una torsione che continua dà una rotazione sola', (
      tester,
    ) async {
      await showCube(tester);

      await twist(tester, 2.5, steps: 20);

      expect(calls, [_z]);
    });

    testWidgets('una torsione piccola non gira niente', (tester) async {
      await showCube(tester);

      await twist(tester, 0.1, steps: 2);

      expect(calls, isEmpty);
    });

    testWidgets('due dita che si spostano insieme non girano niente', (
      tester,
    ) async {
      await showCube(tester);

      await dragTwoFingers(tester, const Offset(120, 60));

      expect(calls, isEmpty);
    });

    testWidgets('dopo una torsione un gesto nuovo gira ancora', (tester) async {
      await showCube(tester);

      await twist(tester, 0.9);
      await swipe(tester, const Offset(-90, 0));

      expect(calls, [_z, _y]);
    });
  });

  group('CubeTouchRotation: area dei gesti', () {
    testWidgets('di solito è il sei decimi del lato, al centro', (
      tester,
    ) async {
      await showCube(tester);

      final area = find.descendant(
        of: find.byType(CubeTouchRotation),
        matching: find.byType(RawGestureDetector),
      );

      expect(CubeTouchRotation.defaultAreaFraction, 0.6);
      expect(tester.getSize(area).width, closeTo(180, 0.001));
      expect(tester.getSize(area).height, closeTo(180, 0.001));
      final apart =
          tester.getCenter(area) - tester.getCenter(find.byKey(_cubeKey));
      expect(apart.distance, lessThan(0.001));
    });

    testWidgets('la sua grandezza si può cambiare', (tester) async {
      await showCube(tester, areaFraction: 0.5);

      final area = find.descendant(
        of: find.byType(CubeTouchRotation),
        matching: find.byType(RawGestureDetector),
      );

      expect(tester.getSize(area), const Size(150, 150));
    });

    testWidgets("un dito appena dentro l'area gira la vista", (tester) async {
      await showCube(tester);

      await swipeFrom(tester, inCube(tester, 65, 150), const Offset(0, -90));

      expect(calls, [_x]);
    });

    testWidgets("un dito appena fuori dall'area non gira niente", (
      tester,
    ) async {
      await showCube(tester);

      await swipeFrom(tester, inCube(tester, 55, 150), const Offset(0, -90));
      await swipeFrom(tester, inCube(tester, 150, 55), const Offset(90, 0));
      await swipeFrom(tester, inCube(tester, 245, 150), const Offset(0, 90));
      await swipeFrom(tester, inCube(tester, 150, 245), const Offset(-90, 0));

      expect(calls, isEmpty);
    });

    testWidgets("un gesto che parte dall'area può uscirne", (tester) async {
      await showCube(tester);

      await swipeFrom(
        tester,
        inCube(tester, 150, 150),
        const Offset(0, -140),
        steps: 14,
      );

      expect(calls, [_x]);
    });

    testWidgets("con l'area intera il margine gira la vista", (tester) async {
      await showCube(tester, areaFraction: 1);

      await swipeFrom(tester, inCube(tester, 10, 150), const Offset(0, -90));

      expect(calls, [_x]);
    });

    test('deve essere più di zero e al più uno', () {
      CubeTouchRotation withArea(double fraction) => CubeTouchRotation(
        onRotate: (_, _) {},
        areaFraction: fraction,
        child: const SizedBox(),
      );

      expect(() => withArea(0), throwsAssertionError);
      expect(() => withArea(1.1), throwsAssertionError);
      expect(withArea(1), isA<CubeTouchRotation>());
    });
  });

  group('CubeTouchRotation: il tocco', () {
    late int taps;

    setUp(() => taps = 0);

    /// Il cubo dentro una schermata che con un tocco, in qualunque punto, conta
    /// un tocco: come la schermata di memo ed esecuzione.
    Future<void> showTappable(WidgetTester tester) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => taps++,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CubeTouchRotation(
                    onRotate: onRotate,
                    child: const SizedBox(
                      key: _cubeKey,
                      width: 300,
                      height: 300,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('un tocco al centro del cubo arriva alla schermata', (
      tester,
    ) async {
      await showTappable(tester);

      await tester.tap(find.byKey(_cubeKey), warnIfMissed: false);
      await tester.pump();

      expect(taps, 1);
      expect(calls, isEmpty);
    });

    testWidgets('un tocco con il dito che trema arriva alla schermata', (
      tester,
    ) async {
      await showTappable(tester);

      final gesture = await tester.startGesture(
        tester.getCenter(find.byKey(_cubeKey)),
      );
      await gesture.moveBy(const Offset(3, -2));
      await gesture.up();
      await tester.pump();

      expect(taps, 1);
      expect(calls, isEmpty);
    });

    testWidgets('un tocco sul margine del cubo arriva alla schermata', (
      tester,
    ) async {
      await showTappable(tester);

      await tester.tapAt(inCube(tester, 20, 150));
      await tester.pump();

      expect(taps, 1);
    });

    testWidgets('uno scorrimento sul cubo non è un tocco', (tester) async {
      await showTappable(tester);

      await swipe(tester, const Offset(0, -90));

      expect(calls, [_x]);
      expect(taps, 0);
    });

    testWidgets('una torsione sul cubo non è un tocco', (tester) async {
      await showTappable(tester);

      await twist(tester, 0.9);

      expect(calls, [_z]);
      expect(taps, 0);
    });

    testWidgets('dopo un gesto sul cubo un tocco arriva ancora', (
      tester,
    ) async {
      await showTappable(tester);
      await swipe(tester, const Offset(0, -90));

      await tester.tap(find.byKey(_cubeKey), warnIfMissed: false);
      await tester.pump();

      expect(taps, 1);
      expect(calls, [_x]);
    });
  });

  group('CubeTouchRotation: la pagina', () {
    late ScrollController controller;

    setUp(() => controller = ScrollController());
    tearDown(() => controller.dispose());

    /// Il cubo in cima a una pagina che scorre, con sotto molto spazio.
    Future<void> showPage(WidgetTester tester) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              controller: controller,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CubeTouchRotation(
                    onRotate: onRotate,
                    child: const SizedBox(
                      key: _cubeKey,
                      width: 300,
                      height: 300,
                    ),
                  ),
                  const SizedBox(width: 800, height: 2000),
                ],
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('con il dito sul cubo la pagina non scorre', (tester) async {
      await showPage(tester);

      await swipe(tester, const Offset(0, -120));

      expect(calls, [_x]);
      expect(controller.offset, 0);
    });

    testWidgets('con due dita sul cubo la pagina non scorre', (tester) async {
      await showPage(tester);

      await dragTwoFingers(tester, const Offset(0, -150));

      expect(controller.offset, 0);
    });

    testWidgets('fuori dal cubo la pagina scorre e il cubo non gira', (
      tester,
    ) async {
      await showPage(tester);

      await tester.dragFrom(const Offset(500, 450), const Offset(0, -150));
      await tester.pump();

      expect(controller.offset, greaterThan(0));
      expect(calls, isEmpty);
    });

    testWidgets("sul margine del cubo, fuori dall'area, la pagina scorre", (
      tester,
    ) async {
      await showPage(tester);

      await tester.dragFrom(const Offset(20, 150), const Offset(0, -150));
      await tester.pump();

      expect(controller.offset, greaterThan(0));
      expect(calls, isEmpty);
    });

    testWidgets('dopo un gesto sul cubo la pagina scorre ancora', (
      tester,
    ) async {
      await showPage(tester);
      await swipe(tester, const Offset(0, -120));

      await tester.dragFrom(const Offset(500, 450), const Offset(0, -150));
      await tester.pump();

      expect(controller.offset, greaterThan(0));
    });
  });
}
