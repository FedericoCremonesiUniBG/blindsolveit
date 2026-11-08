import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

import '../../fixtures/move_text.dart';
import '../../fixtures/recording_canvas.dart';

// I valori attesi vengono da due modelli in Python. Il primo è un cubo fisico
// di 27 cubetti, con lo strato che gira ruotato, e un raggio dalla camera per
// ogni pixel: l'immagine che il pittore deve dare. Il secondo è una copia
// fedele del codice, che dà quali pannelli si disegnano, in che ordine e dove
// cadono gli sticker, e coincide pixel per pixel con il primo (1080 casi: le 18
// mosse, 12 viste e 5 avanzamenti).

/// Un colore diverso per ognuna delle 54 caselle.
Color _colorByCell(Face position, int index) =>
    Color(0xFF000000 | (position.index << 8) | index);

/// Il colore ARGB della casella con numero [id]: posizione * 9 + indice.
int _argb(int id) => _colorByCell(Face.values[id ~/ 9], id % 9).toARGB32();

/// Una mossa a metà giro e una camera, con quello che il modello dice del
/// disegno: quanti corpi, quali sticker (come posizione * 9 + indice), quali di
/// questi sono dello strato che gira e se lo strato si disegna per primo.
typedef _Scene = ({
  String move,
  double progress,
  double azimuth,
  double elevation,
  int bodies,
  List<int> stickers,
  List<int> layer,
  bool layerFirst,
});

const _scenes = <_Scene>[
  (
    move: 'R',
    progress: 0.5,
    azimuth: 30.0,
    elevation: 25.0,
    bodies: 6,
    stickers: [
      0,
      1,
      3,
      4,
      6,
      7,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      29,
      32,
      35,
    ],
    layer: [9, 10, 11, 12, 13, 14, 15, 16, 17, 20, 23, 26, 29, 32, 35],
    layerFirst: false,
  ),
  (
    move: "U'",
    progress: 0.4,
    azimuth: 30.0,
    elevation: 25.0,
    bodies: 5,
    stickers: [
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
    ],
    layer: [0, 1, 2, 3, 4, 5, 6, 7, 8, 18, 19, 20],
    layerFirst: false,
  ),
  (
    move: 'L',
    progress: 0.5,
    azimuth: 30.0,
    elevation: 25.0,
    bodies: 6,
    stickers: [
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      9,
      10,
      11,
      12,
      13,
      14,
      15,
      16,
      17,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
    ],
    layer: [0, 3, 6, 18, 21, 24],
    layerFirst: true,
  ),
  (
    move: 'F2',
    progress: 0.6,
    azimuth: 0.0,
    elevation: 0.0,
    bodies: 2,
    stickers: [18, 19, 20, 21, 22, 23, 24, 25, 26],
    layer: [18, 19, 20, 21, 22, 23, 24, 25, 26],
    layerFirst: true,
  ),
  (
    move: 'D',
    progress: 0.3,
    azimuth: 30.0,
    elevation: -25.0,
    bodies: 5,
    stickers: [
      9,
      10,
      11,
      12,
      13,
      14,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      27,
      28,
      29,
      30,
      31,
      32,
      33,
      34,
      35,
    ],
    layer: [24, 25, 26, 27, 28, 29, 30, 31, 32, 33, 34, 35],
    layerFirst: false,
  ),
  (
    move: 'B',
    progress: 0.5,
    azimuth: 210.0,
    elevation: 25.0,
    bodies: 5,
    stickers: [
      0,
      1,
      2,
      3,
      4,
      5,
      6,
      7,
      8,
      37,
      38,
      40,
      41,
      43,
      44,
      45,
      46,
      47,
      48,
      49,
      50,
      51,
      52,
      53,
    ],
    layer: [0, 1, 2, 45, 46, 47, 48, 49, 50, 51, 52, 53],
    layerFirst: false,
  ),
  (
    move: "L'",
    progress: 0.7,
    azimuth: -60.0,
    elevation: 35.0,
    bodies: 5,
    stickers: [
      1,
      2,
      4,
      5,
      7,
      8,
      18,
      19,
      20,
      21,
      22,
      23,
      24,
      25,
      26,
      36,
      37,
      38,
      39,
      40,
      41,
      42,
      43,
      44,
    ],
    layer: [18, 21, 24, 36, 37, 38, 39, 40, 41, 42, 43, 44],
    layerFirst: false,
  ),
];

/// Con la vista predefinita su una tela di 300x300: una mossa a metà giro, la
/// casella e dove cade il centro del suo percorso.
const _screenCenters = <(String, double, Face, int, double, double)>[
  ('R', 0.5, Face.down, 2, 147.907254, 226.623939),
  ('R', 0.5, Face.front, 5, 172.52834, 127.68417),
  ('R', 0.5, Face.right, 0, 229.354269, 88.960863),
  ('R', 0.5, Face.up, 0, 131.297044, 54.134142),
  ("U'", 0.4, Face.front, 0, 92.804373, 133.856106),
  ("U'", 0.4, Face.right, 8, 240.005441, 193.498565),
  ('F', 0.5, Face.up, 6, 135.693749, 75.668779),
];

/// La mossa scritta in [notation] con avanzamento [progress].
LayerTurn _turn(String notation, double progress) =>
    LayerTurn(readMoves(notation).single, progress);

List<(Path, int)> _paintScene(_Scene scene) => paintCube(
  CubeProjection(
    azimuthDegrees: scene.azimuth,
    elevationDegrees: scene.elevation,
  ),
  _colorByCell,
  turn: _turn(scene.move, scene.progress),
);

String _describe(_Scene scene) =>
    '${scene.move} a ${scene.progress}, azimut ${scene.azimuth}, '
    'elevazione ${scene.elevation}';

/// I colori degli sticker disegnati (non dei corpi), nell'ordine di disegno.
List<int> _stickerColors(List<(Path, int)> painted) {
  final body = Cube3DPainter.bodyColor.toARGB32();
  return [
    for (final (_, color) in painted)
      if (color != body) color,
  ];
}

/// Il rettangolo che racchiude ogni sticker disegnato, per colore.
Map<int, Rect> _stickerBounds(List<(Path, int)> painted) {
  final body = Cube3DPainter.bodyColor.toARGB32();
  return {
    for (final (path, color) in painted)
      if (color != body) color: path.getBounds(),
  };
}

/// Quanto due rettangoli differiscono: la somma di quanto si spostano i due
/// vertici opposti.
double _distance(Rect a, Rect b) =>
    (a.topLeft - b.topLeft).distance + (a.bottomRight - b.bottomRight).distance;

void main() {
  group('Cube3DPainter con uno strato che gira', () {
    test('disegna i pannelli visibili: corpi e sticker del modello', () {
      final body = Cube3DPainter.bodyColor.toARGB32();

      for (final scene in _scenes) {
        final painted = _paintScene(scene);

        final reason = _describe(scene);
        expect(
          painted.where((item) => item.$2 == body),
          hasLength(scene.bodies),
          reason: reason,
        );
        final drawn = _stickerColors(painted);
        drawn.sort();
        expect(drawn, [
          for (final id in scene.stickers) _argb(id),
        ], reason: reason);
      }
    });

    test('comincia dal corpo di un pannello', () {
      for (final scene in _scenes) {
        final painted = _paintScene(scene);

        expect(
          painted.first.$2,
          Cube3DPainter.bodyColor.toARGB32(),
          reason: _describe(scene),
        );
      }
    });

    test('disegna per primo il solido più lontano dalla camera', () {
      var checked = 0;
      for (final scene in _scenes) {
        final layerColors = {for (final id in scene.layer) _argb(id)};
        // Serve che ci siano sticker dello strato e del resto.
        final onlyOneSolid =
            scene.layer.isEmpty || scene.layer.length == scene.stickers.length;
        if (onlyOneSolid) continue;
        checked++;

        final inLayer = [
          for (final color in _stickerColors(_paintScene(scene)))
            layerColors.contains(color),
        ];

        // Prima tutti gli sticker di un solido, poi tutti quelli dell'altro.
        final firstGroup = inLayer.takeWhile((value) => value == inLayer.first);
        final secondGroup = inLayer.skip(firstGroup.length);
        expect(inLayer.first, scene.layerFirst, reason: _describe(scene));
        expect(
          secondGroup.every((value) => value != inLayer.first),
          isTrue,
          reason: _describe(scene),
        );
      }
      expect(checked, greaterThanOrEqualTo(5));
      expect(_scenes.where((s) => s.layerFirst), isNotEmpty);
      expect(_scenes.where((s) => !s.layerFirst), isNotEmpty);
    });

    test('a avanzamento 0 gli sticker sono dove li mette il cubo fermo', () {
      const views = [(30.0, 25.0), (-60.0, 35.0), (210.0, 25.0), (30.0, -25.0)];

      for (final face in Face.values) {
        for (final turn in Turn.values) {
          final move = Move(face, turn);
          for (final (azimuth, elevation) in views) {
            final projection = CubeProjection(
              azimuthDegrees: azimuth,
              elevationDegrees: elevation,
            );

            final still = _stickerBounds(paintCube(projection, _colorByCell));
            final turning = _stickerBounds(
              paintCube(projection, _colorByCell, turn: LayerTurn(move, 0)),
            );

            expect(
              turning.keys.toSet(),
              still.keys.toSet(),
              reason: '$move, azimut $azimuth, elevazione $elevation',
            );
            for (final color in still.keys) {
              expect(
                _distance(turning[color]!, still[color]!),
                lessThan(1e-3),
                reason: '$move, azimut $azimuth, elevazione $elevation',
              );
            }
          }
        }
      }
    });

    test('a metà giro si muovono solo gli sticker dello strato', () {
      final scene = _scenes.first;
      final layerColors = {for (final id in scene.layer) _argb(id)};
      final still = _stickerBounds(paintCube(CubeProjection(), _colorByCell));
      final turning = _stickerBounds(_paintScene(scene));

      var moved = 0;
      var fixed = 0;
      for (final color in still.keys.where(turning.containsKey)) {
        final distance = _distance(turning[color]!, still[color]!);
        if (layerColors.contains(color)) {
          expect(distance, greaterThan(0.1), reason: 'sticker $color');
          moved++;
        } else {
          expect(distance, lessThan(1e-3), reason: 'sticker $color');
          fixed++;
        }
      }
      expect(moved, greaterThanOrEqualTo(10));
      expect(fixed, greaterThanOrEqualTo(10));
    });

    test('gli sticker dello strato cadono dove li porta il modello', () {
      for (final (notation, progress, face, index, x, y) in _screenCenters) {
        final painted = paintCube(
          CubeProjection(),
          _colorByCell,
          turn: _turn(notation, progress),
        );

        final color = _colorByCell(face, index).toARGB32();
        final path = painted.singleWhere((item) => item.$2 == color).$1;

        final reason = '$notation a $progress, $face $index';
        expect(path.getBounds().center.dx, closeTo(x, 1e-3), reason: reason);
        expect(path.getBounds().center.dy, closeTo(y, 1e-3), reason: reason);
      }
    });

    test('il disegno resta nella tela per tutta la mossa', () {
      const views = [(30.0, 25.0), (0.0, 0.0), (-90.0, 0.0), (45.0, 60.0)];
      const size = Size(300, 300);
      final canvas = (Offset.zero & size).inflate(1e-2);

      for (final face in Face.values) {
        for (final turn in Turn.values) {
          final move = Move(face, turn);
          for (final (azimuth, elevation) in views) {
            final projection = CubeProjection(
              azimuthDegrees: azimuth,
              elevationDegrees: elevation,
            );
            for (var step = 1; step < 10; step++) {
              final painted = paintCube(
                projection,
                _colorByCell,
                turn: LayerTurn(move, step / 10),
                size: size,
              );

              for (final (path, _) in painted) {
                final bounds = path.getBounds();
                final reason =
                    '$move a ${step / 10}, azimut $azimuth, '
                    'elevazione $elevation';
                expect(canvas.contains(bounds.topLeft), isTrue, reason: reason);
                expect(
                  canvas.contains(bounds.bottomRight),
                  isTrue,
                  reason: reason,
                );
              }
            }
          }
        }
      }
    });
  });
}
