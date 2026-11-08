import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

import '../../fixtures/move_text.dart';

// I valori attesi vengono da un modello in Python che non usa il codice: un
// cubo fisico di 27 cubetti, con lo strato che gira ruotato con la formula di
// Rodrigues attorno all'asse, e il raggio dalla camera per ogni pixel.

/// Per ogni faccia l'asse del giro (0 per x, 1 per y, 2 per z) e da che parte
/// dell'asse sta lo strato (1 positiva, -1 negativa).
const _axisAndSide = <Face, (int, int)>{
  Face.up: (1, 1),
  Face.right: (0, 1),
  Face.front: (2, 1),
  Face.down: (1, -1),
  Face.left: (0, -1),
  Face.back: (2, -1),
};

/// Il giro intero di ogni mossa, in quarti di giro attorno all'asse positivo
/// (positivo è antiorario visto dalla punta dell'asse): R, U e F girano in
/// senso orario visto da loro, che dall'asse positivo è il verso negativo.
const _fullQuarters = <String, double>{
  'R': -1.0,
  'R2': -2.0,
  "R'": 1.0,
  'U': -1.0,
  'U2': -2.0,
  "U'": 1.0,
  'F': -1.0,
  'F2': -2.0,
  "F'": 1.0,
  'D': 1.0,
  'D2': 2.0,
  "D'": -1.0,
  'L': 1.0,
  'L2': 2.0,
  "L'": -1.0,
  'B': 1.0,
  'B2': 2.0,
  "B'": -1.0,
};

/// Una mossa, un avanzamento, un punto del cubo e dove il modello lo porta.
const _rotated = <(String, double, Vec3, Vec3)>[
  ('R', 1.0, Vec3(1.0, 0.0, 1.5), Vec3(1.0, 1.5, 0.0)),
  ('R', 0.5, Vec3(1.0, 0.0, 1.5), Vec3(1.0, 1.0606601718, 1.0606601718)),
  ('R', 0.25, Vec3(1.5, 1.0, 1.0), Vec3(1.5, 1.3065629649, 0.5411961001)),
  ('L', 1.0, Vec3(-1.0, 0.0, 1.5), Vec3(-1.0, -1.5, 0.0)),
  ('L', 0.5, Vec3(-1.5, 1.0, 1.0), Vec3(-1.5, 0.0, 1.4142135624)),
  ('U', 1.0, Vec3(1.5, 1.0, 0.0), Vec3(0.0, 1.0, 1.5)),
  ('U', 0.5, Vec3(1.5, 1.5, 1.0), Vec3(0.3535533906, 1.5, 1.767766953)),
  ("U'", 0.25, Vec3(1.0, 1.0, 1.5), Vec3(1.4979046811, 1.0, 1.0031358664)),
  ('D', 1.0, Vec3(0.0, -1.0, 1.5), Vec3(1.5, -1.0, 0.0)),
  ('D2', 0.5, Vec3(1.5, -1.0, 1.0), Vec3(1.0, -1.0, -1.5)),
  ('F', 1.0, Vec3(0.0, 1.5, 1.0), Vec3(1.5, 0.0, 1.0)),
  ('F', 0.5, Vec3(1.0, 1.5, 1.5), Vec3(1.767766953, 0.3535533906, 1.5)),
  ("F'", 0.75, Vec3(1.5, 0.0, 1.0), Vec3(0.5740251485, 1.3858192988, 1.0)),
  ('B', 1.0, Vec3(0.0, 1.5, -1.0), Vec3(-1.5, 0.0, -1.0)),
  ('B2', 0.25, Vec3(1.0, -1.5, -1.5), Vec3(1.767766953, -0.3535533906, -1.5)),
  ('R2', 1.0, Vec3(1.0, 0.0, 1.5), Vec3(1.0, 0.0, -1.5)),
  ("R'", 1.0, Vec3(1.0, 0.0, 1.5), Vec3(1.0, -1.5, 0.0)),
];

/// Le caselle dello strato che gira, per ogni faccia della mossa, sulle facce
/// laterali (sulla faccia della mossa sono tutte e nove, sull'opposta nessuna).
const _layerStrips = <Face, Map<Face, List<int>>>{
  Face.up: {
    Face.right: [0, 1, 2],
    Face.front: [0, 1, 2],
    Face.left: [0, 1, 2],
    Face.back: [0, 1, 2],
  },
  Face.right: {
    Face.up: [2, 5, 8],
    Face.front: [2, 5, 8],
    Face.down: [2, 5, 8],
    Face.back: [0, 3, 6],
  },
  Face.front: {
    Face.up: [6, 7, 8],
    Face.right: [0, 3, 6],
    Face.down: [0, 1, 2],
    Face.left: [2, 5, 8],
  },
  Face.down: {
    Face.right: [6, 7, 8],
    Face.front: [6, 7, 8],
    Face.left: [6, 7, 8],
    Face.back: [6, 7, 8],
  },
  Face.left: {
    Face.up: [0, 3, 6],
    Face.front: [0, 3, 6],
    Face.down: [0, 3, 6],
    Face.back: [2, 5, 8],
  },
  Face.back: {
    Face.up: [0, 1, 2],
    Face.right: [2, 5, 8],
    Face.down: [6, 7, 8],
    Face.left: [0, 3, 6],
  },
};

/// Tutte le diciotto mosse di faccia.
final _allMoves = [
  for (final face in Face.values)
    for (final turn in Turn.values) Move(face, turn),
];

void _expectNear(Vec3 actual, Vec3 expected, {String? reason}) {
  expect(actual.x, closeTo(expected.x, 1e-9), reason: '$reason, x');
  expect(actual.y, closeTo(expected.y, 1e-9), reason: '$reason, y');
  expect(actual.z, closeTo(expected.z, 1e-9), reason: '$reason, z');
}

/// Gli sticker di tutti i pannelli, con il pannello che li porta.
List<TurnSticker> _stickersOf(Iterable<TurnPanel> panels) => [
  for (final panel in panels) ...panel.stickers,
];

/// Un punto arrotondato al milionesimo, scritto in modo da poterlo confrontare.
String _pointKey(Vec3 point) {
  String round(double value) => ((value * 1e6).round() / 1e6).toString();
  return '${round(point.x)},${round(point.y)},${round(point.z)}';
}

/// Il centro di uno sticker, come [_pointKey].
String _centerKey(TurnSticker sticker) =>
    _pointKey(sticker.corners.reduce((a, b) => a + b).scaled(0.25));

void main() {
  group('LayerTurn: geometria del giro', () {
    test('ogni faccia gira attorno al proprio asse, dalla sua parte', () {
      for (final entry in _axisAndSide.entries) {
        final face = entry.key;
        final (axis, side) = entry.value;
        final turn = LayerTurn(Move(face, Turn.clockwise), 0);

        expect(turn.axis, axis, reason: '$face, asse');
        expect(turn.side, side, reason: '$face, lato');
      }
    });

    test('il giro intero è quello che dice il modello', () {
      for (final entry in _fullQuarters.entries) {
        final turn = LayerTurn(readMoves(entry.key).single, 1);

        expect(
          turn.fullAngle,
          closeTo(entry.value * math.pi / 2, 1e-12),
          reason: entry.key,
        );
      }
    });

    test('l\'angolo è proporzionale all\'avanzamento', () {
      const move = Move(Face.right, Turn.clockwise);

      expect(const LayerTurn(move, 0).angle, 0);
      expect(const LayerTurn(move, 0.5).angle, closeTo(-math.pi / 4, 1e-12));
      expect(const LayerTurn(move, 1).angle, closeTo(-math.pi / 2, 1e-12));
      expect(
        const LayerTurn(Move(Face.left, Turn.half), 0.25).angle,
        closeTo(math.pi / 4, 1e-12),
      );
    });

    test('rotate porta i punti dove li porta il cubo fisico', () {
      for (final (notation, progress, point, expected) in _rotated) {
        final turn = LayerTurn(readMoves(notation).single, progress);

        _expectNear(
          turn.rotate(point),
          expected,
          reason: '$notation a $progress, $point',
        );
      }
    });

    test('rotateAbout gira a mano destra di un quarto di giro', () {
      // x porta y su z, y porta z su x, z porta x su y.
      _expectNear(
        LayerTurn.rotateAbout(0, math.pi / 2, const Vec3(0, 1, 0)),
        const Vec3(0, 0, 1),
      );
      _expectNear(
        LayerTurn.rotateAbout(1, math.pi / 2, const Vec3(0, 0, 1)),
        const Vec3(1, 0, 0),
      );
      _expectNear(
        LayerTurn.rotateAbout(2, math.pi / 2, const Vec3(1, 0, 0)),
        const Vec3(0, 1, 0),
      );
    });

    test('la rotazione conserva la coordinata sull\'asse e la distanza', () {
      const points = [
        Vec3(1, 0, 1.5),
        Vec3(1.5, 1.5, 1.5),
        Vec3(-1.5, 0.5, -1),
        Vec3(0.3, -1.2, 0.9),
      ];

      for (final move in _allMoves) {
        for (final progress in const [0.3, 0.7, 1.0]) {
          final turn = LayerTurn(move, progress);
          for (final point in points) {
            final turned = turn.rotate(point);
            final reason = '$move a $progress, $point';

            expect(
              turn.along(turned),
              closeTo(turn.along(point), 1e-12),
              reason: reason,
            );
            expect(
              turned.dot(turned),
              closeTo(point.dot(point), 1e-9),
              reason: reason,
            );
          }
        }
      }
    });

    test('uguaglianza e hashCode seguono mossa e avanzamento', () {
      const move = Move(Face.up, Turn.counterclockwise);

      expect(const LayerTurn(move, 0.5), const LayerTurn(move, 0.5));
      expect(
        const LayerTurn(move, 0.5).hashCode,
        const LayerTurn(move, 0.5).hashCode,
      );
      expect(const LayerTurn(move, 0.5), isNot(const LayerTurn(move, 0.6)));
      expect(
        const LayerTurn(move, 0.5),
        isNot(const LayerTurn(Move(Face.up, Turn.clockwise), 0.5)),
      );
    });
  });

  group('LayerTurn: pannelli', () {
    test('sono dodici, sei per lo strato e sei per il resto', () {
      for (final move in _allMoves) {
        final surfaces = LayerTurn(move, 0.4).surfaces();

        expect(surfaces.layer, hasLength(6), reason: '$move, strato');
        expect(surfaces.rest, hasLength(6), reason: '$move, resto');
        expect(
          _stickersOf(surfaces.layer),
          hasLength(21),
          reason: '$move, sticker dello strato',
        );
        expect(
          _stickersOf(surfaces.rest),
          hasLength(33),
          reason: '$move, sticker del resto',
        );
      }
    });

    test('ognuno dei 54 sticker sta in un solo pannello', () {
      for (final move in _allMoves) {
        final surfaces = LayerTurn(move, 0.4).surfaces();

        final placed = [
          for (final s in _stickersOf([...surfaces.layer, ...surfaces.rest]))
            (s.position, s.index),
        ];

        expect(placed.toSet(), hasLength(54), reason: '$move');
        expect(placed, hasLength(54), reason: '$move');
      }
    });

    test('lo strato che gira ha la faccia della mossa e le sue strisce', () {
      for (final entry in _layerStrips.entries) {
        final face = entry.key;
        final surfaces = LayerTurn(Move(face, Turn.clockwise), 0).surfaces();
        final expected = <(Face, int)>{
          for (var index = 0; index < 9; index++) (face, index),
          for (final strip in entry.value.entries)
            for (final index in strip.value) (strip.key, index),
        };

        final actual = {
          for (final s in _stickersOf(surfaces.layer)) (s.position, s.index),
        };

        expect(actual, expected, reason: '$face');
      }
    });

    test('a avanzamento 0 i pannelli sono il cubo fermo', () {
      for (final move in _allMoves) {
        final surfaces = LayerTurn(move, 0).surfaces();

        for (final s in _stickersOf([...surfaces.layer, ...surfaces.rest])) {
          final still = CubeModel3D.face(s.position).stickerCorners(s.index);
          for (var i = 0; i < 4; i++) {
            _expectNear(
              s.corners[i],
              still[i],
              reason: '$move, ${s.position}, casella ${s.index}',
            );
          }
        }
      }
    });

    test('il resto del cubo non si muove durante il giro', () {
      for (final move in _allMoves) {
        final before = LayerTurn(move, 0).surfaces().rest;
        final during = LayerTurn(move, 0.5).surfaces().rest;

        for (var p = 0; p < before.length; p++) {
          for (var i = 0; i < 4; i++) {
            _expectNear(
              during[p].bodyCorners[i],
              before[p].bodyCorners[i],
              reason: '$move, pannello $p',
            );
          }
          expect(during[p].stickers, hasLength(before[p].stickers.length));
        }
      }
    });

    test('ogni pannello è piano, con una normale unitaria', () {
      for (final move in _allMoves) {
        final surfaces = LayerTurn(move, 0.37).surfaces();

        for (final panel in [...surfaces.layer, ...surfaces.rest]) {
          final reason = '$move, normale ${panel.normal}';
          expect(
            panel.normal.dot(panel.normal),
            closeTo(1, 1e-9),
            reason: reason,
          );
          final corners = [
            ...panel.bodyCorners,
            for (final s in panel.stickers) ...s.corners,
          ];
          for (final corner in corners) {
            expect(
              (corner - panel.center).dot(panel.normal),
              closeTo(0, 1e-9),
              reason: reason,
            );
          }
        }
      }
    });

    test('i due tagli stanno sul piano di separazione e si guardano', () {
      for (final move in _allMoves) {
        final turn = LayerTurn(move, 0);
        final surfaces = turn.surfaces();
        final cutOfLayer = surfaces.layer.singleWhere(
          (p) => p.stickers.isEmpty,
        );
        final cutOfRest = surfaces.rest.singleWhere((p) => p.stickers.isEmpty);

        expect(turn.along(cutOfLayer.center), 0.5 * turn.side, reason: '$move');
        expect(turn.along(cutOfRest.center), 0.5 * turn.side, reason: '$move');
        expect(
          turn.along(cutOfLayer.normal),
          -turn.side,
          reason: '$move, strato',
        );
        expect(turn.along(cutOfRest.normal), turn.side, reason: '$move, resto');
      }
    });

    test('un giro intero porta gli sticker sui posti del cubo', () {
      final cells = {
        for (final face in CubeModel3D.faces)
          for (var index = 0; index < 9; index++)
            _pointKey(face.cellCenter(index)),
      };

      for (final move in _allMoves) {
        final surfaces = LayerTurn(move, 1).surfaces();

        final centers = {
          for (final s in _stickersOf([...surfaces.layer, ...surfaces.rest]))
            _centerKey(s),
        };

        expect(centers, hasLength(54), reason: '$move');
        expect(centers, cells, reason: '$move');
      }
    });
  });
}
