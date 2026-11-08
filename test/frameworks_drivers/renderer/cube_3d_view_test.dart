import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

import '../../fixtures/recording_canvas.dart';

/// Un colore per ogni faccia, diverso dal colore del corpo del cubo.
const _faceColors = <Face, Color>{
  Face.up: Color(0xFFFFFFFF),
  Face.right: Color(0xFFFF0000),
  Face.front: Color(0xFF00FF00),
  Face.down: Color(0xFFFFFF00),
  Face.left: Color(0xFFFF8000),
  Face.back: Color(0xFF0000FF),
};

/// Le facce che la vista predefinita mostra, nell'ordine in cui si disegnano.
const _visible = [Face.up, Face.right, Face.front];

Color _colorByFace(Face position, int index) => _faceColors[position]!;

/// Un colore diverso per ognuna delle 54 caselle.
Color _colorByCell(Face position, int index) =>
    Color(0xFF000000 | (position.index << 8) | index);

/// I percorsi che il pittore disegna su una tela di dimensione [size], ognuno
/// con il colore ARGB.
List<(Path, int)> _paint(
  CubeProjection projection,
  StickerColor stickerColor, [
  Size size = const Size(300, 300),
]) => paintCube(projection, stickerColor, size: size);

/// Solo i colori ARGB dei percorsi disegnati con la vista predefinita.
List<int> _colorsPainted(StickerColor stickerColor) => [
  for (final (_, color) in _paint(CubeProjection(), stickerColor)) color,
];

void main() {
  group('Cube3DPainter', () {
    test('con la vista predefinita disegna le tre facce visibili', () {
      // Per ogni faccia: il corpo e i nove sticker.
      expect(_paint(CubeProjection(), _colorByFace), hasLength(30));
    });

    test('ogni faccia visibile ha un corpo e nove sticker del suo colore', () {
      final colors = _colorsPainted(_colorByFace);
      final body = Cube3DPainter.bodyColor.toARGB32();

      expect(colors.where((c) => c == body), hasLength(3));
      for (final face in _visible) {
        final argb = _faceColors[face]!.toARGB32();

        expect(
          colors.where((c) => c == argb),
          hasLength(9),
          reason: 'faccia $face',
        );
      }
      for (final face in [Face.down, Face.left, Face.back]) {
        expect(colors, isNot(contains(_faceColors[face]!.toARGB32())));
      }
    });

    test('il corpo di una faccia è disegnato prima dei suoi sticker', () {
      final expected = [
        for (final face in _visible) ...[
          Cube3DPainter.bodyColor.toARGB32(),
          for (var i = 0; i < 9; i++) _faceColors[face]!.toARGB32(),
        ],
      ];

      expect(_colorsPainted(_colorByFace), expected);
    });

    test('con la camera di fronte disegna soltanto F', () {
      final painted = _paint(
        CubeProjection(azimuthDegrees: 0, elevationDegrees: 0),
        _colorByFace,
      );

      expect(painted, hasLength(10));
      expect(painted.first.$2, Cube3DPainter.bodyColor.toARGB32());
      expect(
        painted.skip(1).map((p) => p.$2),
        everyElement(_faceColors[Face.front]!.toARGB32()),
      );
    });

    test('lo sticker i riceve il colore che stickerColor dà a i', () {
      final colors = _colorsPainted(_colorByCell);

      var at = 0;
      for (final face in _visible) {
        at++; // Il corpo della faccia.
        for (var index = 0; index < 9; index++) {
          expect(colors[at++], _colorByCell(face, index).toARGB32());
        }
      }
    });

    test('dentro una faccia le caselle crescono a destra e in basso', () {
      final painted = _paint(CubeProjection(), _colorByCell);

      for (var i = 0; i < _visible.length; i++) {
        // Dieci percorsi per faccia: il corpo e poi gli sticker da 0 a 8.
        final stickers = painted.skip(10 * i + 1).take(9);
        final middles = [
          for (final (path, _) in stickers) path.getBounds().center,
        ];

        for (var index = 0; index < 9; index++) {
          final reason = 'faccia ${_visible[i]}, casella $index';
          if (index % 3 < 2) {
            expect(
              middles[index + 1].dx,
              greaterThan(middles[index].dx),
              reason: '$reason verso destra',
            );
          }
          if (index < 6) {
            expect(
              middles[index + 3].dy,
              greaterThan(middles[index].dy),
              reason: '$reason verso il basso',
            );
          }
        }
      }
    });

    test('nella vista predefinita F sta a sinistra di R e U sopra', () {
      final painted = _paint(CubeProjection(), _colorByFace);

      // Il primo percorso di ogni faccia è il suo corpo: U, R, F.
      final up = painted[0].$1.getBounds().center;
      final right = painted[10].$1.getBounds().center;
      final front = painted[20].$1.getBounds().center;

      expect(front.dx, lessThan(right.dx));
      expect(up.dy, lessThan(front.dy));
      expect(up.dy, lessThan(right.dy));
    });

    test('il disegno resta nella tela e occupa lo spazio previsto', () {
      const views = [
        (30.0, 25.0),
        (0.0, 0.0),
        (180.0, 0.0),
        (-90.0, 0.0),
        (30.0, -25.0),
        (210.0, 25.0),
        (0.0, 80.0),
        (45.0, 60.0),
      ];
      const sizes = [Size(300, 300), Size(200, 400), Size(400, 200)];

      for (final (azimuth, elevation) in views) {
        for (final size in sizes) {
          final projection = CubeProjection(
            azimuthDegrees: azimuth,
            elevationDegrees: elevation,
          );
          final reason = 'azimut $azimuth, elevazione $elevation, $size';

          final bounds = [
            for (final (path, _) in _paint(projection, _colorByFace, size))
              path.getBounds(),
          ].reduce((a, b) => a.expandToInclude(b));

          final canvas = (Offset.zero & size).inflate(1e-3);
          expect(canvas.contains(bounds.topLeft), isTrue, reason: reason);
          expect(canvas.contains(bounds.bottomRight), isTrue, reason: reason);

          // La scala è fissata da turnExtent: il punto più lontano che uno
          // strato raggiunge girando sta a 0,48 del lato più corto, e un cubo
          // fermo arriva a extent / turnExtent di questa distanza.
          final center = size.center(Offset.zero);
          final reach = [
            center.dx - bounds.left,
            bounds.right - center.dx,
            center.dy - bounds.top,
            bounds.bottom - center.dy,
          ].reduce((a, b) => a > b ? a : b);
          final share = projection.extent / projection.turnExtent;
          expect(
            reach,
            closeTo(0.48 * size.shortestSide * share, 1e-2),
            reason: reason,
          );
        }
      }
    });

    test('shouldRepaint è vero solo se cambiano vista, colori o strato', () {
      const turn = LayerTurn(Move(Face.right, Turn.clockwise), 0.5);
      final painter = Cube3DPainter(
        projection: CubeProjection(),
        stickerColor: _colorByFace,
        turn: turn,
      );

      bool repaintFor(
        CubeProjection projection,
        StickerColor colors,
        LayerTurn? layerTurn,
      ) {
        final newer = Cube3DPainter(
          projection: projection,
          stickerColor: colors,
          turn: layerTurn,
        );
        return painter.shouldRepaint(newer);
      }

      expect(repaintFor(CubeProjection(), _colorByFace, turn), isFalse);
      expect(
        repaintFor(CubeProjection(azimuthDegrees: 40), _colorByFace, turn),
        isTrue,
      );
      expect(repaintFor(CubeProjection(), _colorByCell, turn), isTrue);
      expect(
        repaintFor(
          CubeProjection(),
          _colorByFace,
          const LayerTurn(Move(Face.right, Turn.clockwise), 0.6),
        ),
        isTrue,
      );
      expect(repaintFor(CubeProjection(), _colorByFace, null), isTrue);
    });
  });

  group('Cube3DView', () {
    Future<void> show(WidgetTester tester, double width) {
      return tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: width,
                child: Cube3DView(
                  projection: CubeProjection(),
                  stickerColor: _colorByFace,
                ),
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('è un quadrato grande quanto la larghezza', (tester) async {
      await show(tester, 240);

      expect(tester.getSize(find.byType(Cube3DView)), const Size(240, 240));
    });

    testWidgets('segue la larghezza quando cambia', (tester) async {
      await show(tester, 120);

      expect(tester.getSize(find.byType(Cube3DView)), const Size(120, 120));
    });

    testWidgets('disegna con Cube3DPainter e i valori dati', (tester) async {
      await show(tester, 240);

      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(Cube3DView),
          matching: find.byType(CustomPaint),
        ),
      );

      expect(paint.painter, isA<Cube3DPainter>());
      final painter = paint.painter! as Cube3DPainter;
      expect(painter.projection, CubeProjection());
      expect(painter.stickerColor, _colorByFace);
      expect(painter.turn, isNull);
    });

    testWidgets('passa al pittore lo strato che gira', (tester) async {
      const turn = LayerTurn(Move(Face.up, Turn.half), 0.25);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: SizedBox(
                width: 240,
                child: Cube3DView(
                  projection: CubeProjection(),
                  stickerColor: _colorByFace,
                  turn: turn,
                ),
              ),
            ),
          ),
        ),
      );

      final paint = tester.widget<CustomPaint>(
        find.descendant(
          of: find.byType(Cube3DView),
          matching: find.byType(CustomPaint),
        ),
      );

      expect((paint.painter! as Cube3DPainter).turn, turn);
    });
  });
}
