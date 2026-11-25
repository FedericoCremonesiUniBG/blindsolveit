import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/rotation_arrow.dart';

/// Le sei rotazioni con la loro scritta, nell'ordine dei pulsanti.
const _rotations = <(String, RotationMove)>[
  ('x', RotationMove(RotationAxis.x, Turn.clockwise)),
  ("x'", RotationMove(RotationAxis.x, Turn.counterclockwise)),
  ('y', RotationMove(RotationAxis.y, Turn.clockwise)),
  ("y'", RotationMove(RotationAxis.y, Turn.counterclockwise)),
  ('z', RotationMove(RotationAxis.z, Turn.clockwise)),
  ("z'", RotationMove(RotationAxis.z, Turn.counterclockwise)),
];

const _size = 20.0;

/// L'area con segno del poligono dei [points], sullo schermo (y verso il
/// basso): positiva se i punti vanno in senso orario, negativa se antiorario.
double _signedArea(List<Offset> points) {
  var twice = 0.0;
  for (var i = 0; i < points.length; i++) {
    final a = points[i];
    final b = points[(i + 1) % points.length];
    twice += a.dx * b.dy - b.dx * a.dy;
  }
  return twice / 2;
}

/// Il rettangolo che contiene tutti i [points].
Rect _boundsOf(Iterable<Offset> points) {
  var left = double.infinity;
  var top = double.infinity;
  var right = -double.infinity;
  var bottom = -double.infinity;
  for (final point in points) {
    left = point.dx < left ? point.dx : left;
    top = point.dy < top ? point.dy : top;
    right = point.dx > right ? point.dx : right;
    bottom = point.dy > bottom ? point.dy : bottom;
  }
  return Rect.fromLTRB(left, top, right, bottom);
}

/// La forma di [rotation] nel quadrato di lato [size].
RotationArrowShape _shapeOf(RotationMove rotation, [double size = _size]) =>
    RotationArrowShape(rotation, size);

void main() {
  group('RotationArrowShape', () {
    test("l'arco ha un punto in più dei tratti e la punta tre vertici", () {
      for (final (label, rotation) in _rotations) {
        final shape = _shapeOf(rotation);

        expect(
          shape.arc,
          hasLength(RotationArrowShape.segments + 1),
          reason: label,
        );
        expect(shape.head, hasLength(3), reason: label);
      }
    });

    test('tutta la figura sta dentro il quadrato, lontano dai bordi', () {
      for (final (label, rotation) in _rotations) {
        final shape = _shapeOf(rotation);

        final bounds = _boundsOf([...shape.arc, ...shape.head]);

        expect(bounds.left, greaterThan(_size * 0.1), reason: label);
        expect(bounds.top, greaterThan(_size * 0.1), reason: label);
        expect(bounds.right, lessThan(_size * 0.9), reason: label);
        expect(bounds.bottom, lessThan(_size * 0.9), reason: label);
      }
    });

    test('tratto e punta insieme sono al centro del quadrato', () {
      for (final (label, rotation) in _rotations) {
        final shape = _shapeOf(rotation);

        final center = _boundsOf([...shape.arc, ...shape.head]).center;

        expect(center.dx, closeTo(_size / 2, 1e-9), reason: label);
        expect(center.dy, closeTo(_size / 2, 1e-9), reason: label);
      }
    });

    test('x è un arco alto e stretto, y largo e basso, z quasi tondo', () {
      final x = _boundsOf(_shapeOf(_rotations[0].$2).arc);
      final y = _boundsOf(_shapeOf(_rotations[2].$2).arc);
      final z = _boundsOf(_shapeOf(_rotations[4].$2).arc);

      expect(x.height, greaterThan(x.width * 2));
      expect(y.width, greaterThan(y.height * 2));
      expect(z.width / z.height, inInclusiveRange(0.8, 1.25));
    });

    test("x guarda in su e x' in giù", () {
      expect(_shapeOf(_rotations[0].$2).direction.dy, lessThan(-0.7));
      expect(_shapeOf(_rotations[1].$2).direction.dy, greaterThan(0.7));
    });

    test("y guarda a sinistra e y' a destra", () {
      expect(_shapeOf(_rotations[2].$2).direction.dx, lessThan(-0.7));
      expect(_shapeOf(_rotations[3].$2).direction.dx, greaterThan(0.7));
    });

    test("z gira in senso orario e z' in senso antiorario", () {
      expect(_signedArea(_shapeOf(_rotations[4].$2).arc), greaterThan(0));
      expect(_signedArea(_shapeOf(_rotations[5].$2).arc), lessThan(0));
    });

    test('il verso è un vettore di lunghezza 1', () {
      for (final (label, rotation) in _rotations) {
        expect(
          _shapeOf(rotation).direction.distance,
          closeTo(1, 1e-9),
          reason: label,
        );
      }
    });

    test("l'apice della punta sta davanti alla fine dell'arco", () {
      for (final (label, rotation) in _rotations) {
        final shape = _shapeOf(rotation);

        final ahead = shape.head[0] - shape.arc.last;

        expect(ahead.distance, greaterThan(0), reason: label);
        expect(
          (ahead / ahead.distance - shape.direction).distance,
          closeTo(0, 1e-9),
          reason: label,
        );
      }
    });

    test("la base della punta è di traverso e centrata sull'arco", () {
      for (final (label, rotation) in _rotations) {
        final shape = _shapeOf(rotation);

        final base = shape.head[1] - shape.head[2];
        final middle = (shape.head[1] + shape.head[2]) / 2;

        final dir = shape.direction;
        final along = base.dx * dir.dx + base.dy * dir.dy;
        expect(along, closeTo(0, 1e-9), reason: label);
        expect(base.distance, greaterThan(0), reason: label);
        expect(
          (middle - shape.arc.last).distance,
          closeTo(0, 1e-9),
          reason: label,
        );
      }
    });

    test('il giro opposto è lo specchio del giro diretto', () {
      for (final axis in RotationAxis.values) {
        final forward = _shapeOf(RotationMove(axis, Turn.clockwise));
        final inverse = _shapeOf(RotationMove(axis, Turn.counterclockwise));

        for (var i = 0; i < forward.arc.length; i++) {
          final a = forward.arc[i];
          final b = inverse.arc[i];
          if (axis == RotationAxis.x) {
            expect(b.dx, closeTo(a.dx, 1e-9), reason: '$axis $i');
            expect(b.dy, closeTo(_size - a.dy, 1e-9), reason: '$axis $i');
          } else {
            expect(b.dx, closeTo(_size - a.dx, 1e-9), reason: '$axis $i');
            expect(b.dy, closeTo(a.dy, 1e-9), reason: '$axis $i');
          }
        }
      }
    });

    test('cresce con il lato del quadrato', () {
      for (final (label, rotation) in _rotations) {
        final small = _shapeOf(rotation, 20);
        final large = _shapeOf(rotation, 40);

        for (var i = 0; i < small.arc.length; i++) {
          expect(
            (large.arc[i] - small.arc[i] * 2).distance,
            closeTo(0, 1e-9),
            reason: '$label $i',
          );
        }
      }
    });

    test('il mezzo giro si disegna come il giro orario', () {
      for (final axis in RotationAxis.values) {
        final half = _shapeOf(RotationMove(axis, Turn.half));
        final clockwise = _shapeOf(RotationMove(axis, Turn.clockwise));

        expect(half.arc, clockwise.arc, reason: '$axis');
        expect(half.head, clockwise.head, reason: '$axis');
      }
    });
  });

  group('RotationArrowPainter', () {
    const x = RotationMove(RotationAxis.x, Turn.clockwise);
    const y = RotationMove(RotationAxis.y, Turn.clockwise);

    test('ridisegna se cambia la rotazione o il colore', () {
      const base = RotationArrowPainter(rotation: x, color: Colors.black);

      expect(
        base.shouldRepaint(
          const RotationArrowPainter(rotation: y, color: Colors.black),
        ),
        isTrue,
      );
      expect(
        base.shouldRepaint(
          const RotationArrowPainter(rotation: x, color: Colors.white),
        ),
        isTrue,
      );
    });

    test('non ridisegna se rotazione e colore sono gli stessi', () {
      const base = RotationArrowPainter(rotation: x, color: Colors.black);

      expect(
        base.shouldRepaint(
          const RotationArrowPainter(rotation: x, color: Colors.black),
        ),
        isFalse,
      );
    });
  });

  group('RotationArrow', () {
    /// La freccia dentro un'app minima, al centro dello schermo.
    Future<void> showArrow(WidgetTester tester, Widget arrow) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(body: Center(child: arrow)),
        ),
      );
    }

    /// Il pittore della freccia mostrata.
    RotationArrowPainter painterOf(WidgetTester tester) {
      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(RotationArrow),
          matching: find.byType(CustomPaint),
        ),
      );
      return paint.painter! as RotationArrowPainter;
    }

    testWidgets('si disegna per tutte e sei le rotazioni, senza errori', (
      tester,
    ) async {
      await showArrow(
        tester,
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (_, rotation) in _rotations)
              RotationArrow(rotation: rotation),
          ],
        ),
      );

      expect(tester.takeException(), isNull);
      expect(find.byType(RotationArrow), findsNWidgets(6));
    });

    testWidgets('è un quadrato del lato predefinito', (tester) async {
      await showArrow(tester, RotationArrow(rotation: _rotations[0].$2));

      expect(
        tester.getSize(find.byType(RotationArrow)),
        const Size.square(RotationArrow.defaultSize),
      );
    });

    testWidgets('prende il lato dato', (tester) async {
      await showArrow(
        tester,
        RotationArrow(rotation: _rotations[0].$2, size: 32),
      );

      expect(tester.getSize(find.byType(RotationArrow)), const Size.square(32));
    });

    testWidgets('disegna la rotazione data', (tester) async {
      await showArrow(tester, RotationArrow(rotation: _rotations[3].$2));

      expect(painterOf(tester).rotation, _rotations[3].$2);
    });

    testWidgets('usa il colore dato', (tester) async {
      await showArrow(
        tester,
        RotationArrow(rotation: _rotations[0].$2, color: Colors.red),
      );

      expect(painterOf(tester).color, Colors.red);
    });

    testWidgets('senza colore usa quello delle icone', (tester) async {
      await showArrow(
        tester,
        IconTheme(
          data: const IconThemeData(color: Colors.green),
          child: RotationArrow(rotation: _rotations[0].$2),
        ),
      );

      expect(painterOf(tester).color, Colors.green);
    });

    testWidgets('non dice niente a chi legge lo schermo', (tester) async {
      await showArrow(tester, RotationArrow(rotation: _rotations[0].$2));

      expect(
        find.descendant(
          of: find.byType(RotationArrow),
          matching: find.byType(ExcludeSemantics),
        ),
        findsOneWidget,
      );
    });
  });
}
