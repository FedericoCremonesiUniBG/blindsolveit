import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/sticker_tracker.dart';

// Gli sticker che si spostano con le mosse (card #77). Gli esempi vengono da
// una simulazione indipendente in Python; le proprietà (stesso colore, andata
// e ritorno) valgono per qualunque sequenza.

/// Tutte le 54 caselle.
final _allCells = [
  for (final face in Face.values)
    for (var index = 0; index < 9; index++) StickerCell(face, index),
];

const _up = Move(Face.up, Turn.clockwise);
const _upPrime = Move(Face.up, Turn.counterclockwise);
const _right = Move(Face.right, Turn.clockwise);
const _rightPrime = Move(Face.right, Turn.counterclockwise);
const _front = Move(Face.front, Turn.clockwise);

/// Alcune sequenze di mosse di ogni faccia e di ogni giro.
const _sequences = <List<Move>>[
  [_right, _up, _rightPrime, _upPrime],
  [
    Move(Face.right, Turn.clockwise),
    Move(Face.up, Turn.clockwise),
    Move(Face.front, Turn.counterclockwise),
    Move(Face.down, Turn.half),
    Move(Face.left, Turn.clockwise),
    Move(Face.back, Turn.counterclockwise),
    Move(Face.up, Turn.half),
  ],
  [
    Move(Face.back, Turn.clockwise),
    Move(Face.left, Turn.half),
    Move(Face.down, Turn.counterclockwise),
    Move(Face.front, Turn.clockwise),
    Move(Face.right, Turn.half),
  ],
];

/// Le 54 lettere di Kociemba dello [state].
String _facelets(CubeState state) => kociembaFacelets(
  cp: state.cornerPermutation,
  co: state.cornerOrientation,
  ep: state.edgePermutation,
  eo: state.edgeOrientation,
);

/// La lettera di Kociemba della [cell] nelle [facelets].
String _colorAt(String facelets, StickerCell cell) =>
    facelets[cell.face.index * 9 + cell.index];

void main() {
  group('StickerTracker: dove sta lo sticker', () {
    test("senza mosse ogni sticker resta dov'era", () {
      final tracker = StickerTracker(CubeState.solved);

      for (final cell in _allCells) {
        expect(tracker.whereIs(cell, CubeState.solved), cell, reason: '$cell');
      }
    });

    test('tiene lo stato di partenza', () {
      final start = CubeState.solved.apply(_up);

      expect(StickerTracker(start).start, start);
    });

    test('con U lo sticker U8 va in U6 e lo sticker F2 va in L2', () {
      final tracker = StickerTracker(CubeState.solved);
      final after = CubeState.solved.apply(_up);

      expect(
        tracker.whereIs(const StickerCell(Face.up, 8), after),
        const StickerCell(Face.up, 6),
      );
      expect(
        tracker.whereIs(const StickerCell(Face.front, 2), after),
        const StickerCell(Face.left, 2),
      );
      expect(
        tracker.whereIs(const StickerCell(Face.front, 7), after),
        const StickerCell(Face.front, 7),
      );
    });

    test("con U' lo sticker U8 va in U2 e lo sticker B1 va in L1", () {
      final tracker = StickerTracker(CubeState.solved);
      final after = CubeState.solved.apply(_upPrime);

      expect(
        tracker.whereIs(const StickerCell(Face.up, 8), after),
        const StickerCell(Face.up, 2),
      );
      expect(
        tracker.whereIs(const StickerCell(Face.back, 1), after),
        const StickerCell(Face.left, 1),
      );
    });

    test('con F lo sticker U8 va in R6, e uno di R3 scende in D1', () {
      final tracker = StickerTracker(CubeState.solved);
      final after = CubeState.solved.apply(_front);

      expect(
        tracker.whereIs(const StickerCell(Face.up, 8), after),
        const StickerCell(Face.right, 6),
      );
      expect(
        tracker.whereIs(const StickerCell(Face.right, 3), after),
        const StickerCell(Face.down, 1),
      );
      expect(
        tracker.whereIs(const StickerCell(Face.down, 1), after),
        const StickerCell(Face.left, 5),
      );
    });

    test('con R lo sticker U8 va in B0 e con R2 in D8', () {
      final tracker = StickerTracker(CubeState.solved);

      expect(
        tracker.whereIs(
          const StickerCell(Face.up, 8),
          CubeState.solved.apply(_right),
        ),
        const StickerCell(Face.back, 0),
      );
      expect(
        tracker.whereIs(
          const StickerCell(Face.up, 8),
          CubeState.solved.apply(const Move(Face.right, Turn.half)),
        ),
        const StickerCell(Face.down, 8),
      );
    });

    test("dopo R U R' U' lo sticker U8 sta in R6 e lo sticker R0 in D2", () {
      final tracker = StickerTracker(CubeState.solved);
      final after = CubeState.solved.applyAll(_sequences.first);

      expect(
        tracker.whereIs(const StickerCell(Face.up, 8), after),
        const StickerCell(Face.right, 6),
      );
      expect(
        tracker.whereIs(const StickerCell(Face.right, 0), after),
        const StickerCell(Face.down, 2),
      );
    });

    test('i centri non si spostano mai', () {
      final tracker = StickerTracker(CubeState.solved);

      for (final moves in _sequences) {
        final after = CubeState.solved.applyAll(moves);
        for (final face in Face.values) {
          final center = StickerCell(face, 4);

          expect(tracker.whereIs(center, after), center);
        }
      }
    });

    test('lo sticker mantiene il suo colore dovunque vada', () {
      for (final moves in _sequences) {
        for (final startMoves in _sequences) {
          final start = CubeState.solved.applyAll(startMoves);
          final after = start.applyAll(moves);
          final tracker = StickerTracker(start);
          for (final cell in _allCells) {
            final moved = tracker.whereIs(cell, after);

            expect(
              _colorAt(_facelets(after), moved),
              _colorAt(_facelets(start), cell),
              reason: '$cell',
            );
          }
        }
      }
    });

    test('parte da uno stato qualunque, non solo dal cubo risolto', () {
      final start = CubeState.solved.applyAll(_sequences[1]);
      final tracker = StickerTracker(start);
      final after = start.apply(_up);
      const cell = StickerCell(Face.up, 8);
      final moved = tracker.whereIs(cell, after);

      expect(moved, isNot(cell));
    });

    test('con una mossa e la sua inversa ogni sticker torna al suo posto', () {
      final start = CubeState.solved.applyAll(_sequences[2]);
      final tracker = StickerTracker(start);
      final after = start.applyAll(const [_right, _rightPrime]);

      for (final cell in _allCells) {
        expect(tracker.whereIs(cell, after), cell, reason: '$cell');
      }
    });

    test('gli sticker di un pezzo restano sullo stesso pezzo', () {
      for (final moves in _sequences) {
        final after = CubeState.solved.applyAll(moves);
        final tracker = StickerTracker(CubeState.solved);
        for (var corner = 0; corner < 8; corner++) {
          final corners = <int?>{};
          for (var slot = 0; slot < 3; slot++) {
            final cell = StickerCell.ofCorner(CornerSticker.at(corner, slot));
            corners.add(tracker.whereIs(cell, after).cornerPlace?.cornerIndex);
          }

          expect(corners, hasLength(1), reason: 'angolo $corner');
          expect(corners.single, isNotNull);
        }
        for (var edge = 0; edge < 12; edge++) {
          final edges = <int?>{};
          for (var slot = 0; slot < 2; slot++) {
            final cell = StickerCell.ofEdge(EdgeSticker.at(edge, slot));
            edges.add(tracker.whereIs(cell, after).edgePlace?.edgeIndex);
          }

          expect(edges, hasLength(1), reason: 'spigolo $edge');
          expect(edges.single, isNotNull);
        }
      }
    });
  });

  group('StickerTracker.follow', () {
    test('porta ogni casella dove sta il suo sticker', () {
      final tracker = StickerTracker(CubeState.solved);
      final after = CubeState.solved.apply(_up);

      const cells = [StickerCell(Face.up, 8), StickerCell(Face.front, 2)];
      final followed = tracker.follow(cells, after);

      expect(followed, {
        const StickerCell(Face.up, 6),
        const StickerCell(Face.left, 2),
      });
    });

    test('senza caselle dà un insieme vuoto', () {
      expect(
        StickerTracker(CubeState.solved).follow(const [], CubeState.solved),
        isEmpty,
      );
    });
  });
}
