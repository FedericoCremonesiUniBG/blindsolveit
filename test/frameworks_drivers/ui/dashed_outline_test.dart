import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/dashed_outline.dart';

// Il contorno tratteggiato delle voci della Guida (card #77).

void main() {
  /// Il disegnatore del contorno costruito da [DashedOutline].
  DashedOutlinePainter painterOf(WidgetTester tester) {
    final paint = tester.widget<CustomPaint>(
      find
          .descendant(
            of: find.byType(DashedOutline),
            matching: find.byType(CustomPaint),
          )
          .first,
    );
    return paint.foregroundPainter! as DashedOutlinePainter;
  }

  Future<void> show(WidgetTester tester, Widget outline) {
    return tester.pumpWidget(MaterialApp(home: Center(child: outline)));
  }

  group('DashedOutlinePainter.dashesOf', () {
    test('un tratto corto ha un solo trattino, tagliato alla sua fine', () {
      expect(DashedOutlinePainter.dashesOf(4), [(0.0, 4.0)]);
    });

    test("i trattini partono a distanza fissa e l'ultimo si accorcia", () {
      expect(DashedOutlinePainter.dashesOf(25), [
        (0.0, 6.0),
        (10.0, 16.0),
        (20.0, 25.0),
      ]);
    });

    test('uno spazio che finisce il tratto non ha un trattino', () {
      expect(DashedOutlinePainter.dashesOf(10), [(0.0, 6.0)]);
    });

    test('un tratto senza lunghezza non ha trattini', () {
      expect(DashedOutlinePainter.dashesOf(0), isEmpty);
    });
  });

  group('DashedOutlinePainter: ridisegno', () {
    const base = DashedOutlinePainter(color: Colors.red, radius: 12);

    test('non si ridisegna se colore e raggio non cambiano', () {
      const same = DashedOutlinePainter(color: Colors.red, radius: 12);

      expect(same.shouldRepaint(base), isFalse);
    });

    test('si ridisegna se cambia il colore', () {
      const other = DashedOutlinePainter(color: Colors.blue, radius: 12);

      expect(other.shouldRepaint(base), isTrue);
    });

    test('si ridisegna se cambia il raggio', () {
      const other = DashedOutlinePainter(color: Colors.red, radius: 8);

      expect(other.shouldRepaint(base), isTrue);
    });
  });

  group('DashedOutline', () {
    testWidgets('senza colore usa quello dei contorni del tema', (
      tester,
    ) async {
      await show(tester, const DashedOutline(child: SizedBox(width: 80)));

      final scheme = Theme.of(tester.element(find.byType(DashedOutline)))
          .colorScheme;

      expect(painterOf(tester).color, scheme.outline);
    });

    testWidgets('con un colore usa quello', (tester) async {
      await show(
        tester,
        const DashedOutline(color: Colors.red, child: SizedBox(width: 80)),
      );

      expect(painterOf(tester).color, Colors.red);
    });

    testWidgets('passa il raggio al disegnatore', (tester) async {
      await show(
        tester,
        const DashedOutline(radius: 5, child: SizedBox(width: 80)),
      );

      expect(painterOf(tester).radius, 5);
    });

    testWidgets('lascia al contenuto la sua dimensione', (tester) async {
      await show(
        tester,
        const DashedOutline(child: SizedBox(width: 120, height: 40)),
      );

      expect(tester.getSize(find.byType(DashedOutline)), const Size(120, 40));
    });

    testWidgets('disegna il contorno a tratti, sopra al contenuto', (
      tester,
    ) async {
      await show(
        tester,
        const DashedOutline(
          color: Colors.red,
          child: SizedBox(width: 200, height: 50),
        ),
      );

      final render = tester.renderObject(
        find
            .descendant(
              of: find.byType(DashedOutline),
              matching: find.byType(CustomPaint),
            )
            .first,
      );

      expect(
        render,
        paints
          ..path(
            color: Colors.red,
            strokeWidth: DashedOutlinePainter.strokeWidth,
            style: PaintingStyle.stroke,
          )
          ..path(),
      );
    });

    testWidgets('non disegna niente se è troppo piccolo', (tester) async {
      await show(
        tester,
        const DashedOutline(child: SizedBox(width: 1, height: 1)),
      );

      final render = tester.renderObject(
        find
            .descendant(
              of: find.byType(DashedOutline),
              matching: find.byType(CustomPaint),
            )
            .first,
      );

      expect(render, paintsNothing);
    });
  });
}
