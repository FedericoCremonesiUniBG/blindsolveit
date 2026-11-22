import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/written_move.dart';

// Il tipo di una casella (centro, angolo, spigolo) e il passaggio dal
// riferimento del cubo a quello dell'utente quando la vista è girata (card
// #77). Gli esempi con x, y e z vengono da una simulazione indipendente in
// Python, controllata sulle stesse regole di `Orientation.userStateFor`.

/// Tutte le 54 caselle.
final _allCells = [
  for (final face in Face.values)
    for (var index = 0; index < 9; index++) StickerCell(face, index),
];

/// Il cubo risolto, uno stato mescolato con tutte le facce e un altro con due
/// giri di faccia soli.
final _states = [
  CubeState.solved,
  CubeState.solved.applyAll(const [
    Move(Face.right, Turn.clockwise),
    Move(Face.up, Turn.clockwise),
    Move(Face.front, Turn.counterclockwise),
    Move(Face.down, Turn.half),
    Move(Face.left, Turn.clockwise),
    Move(Face.back, Turn.counterclockwise),
    Move(Face.up, Turn.half),
  ]),
  CubeState.solved.applyAll(const [
    Move(Face.front, Turn.clockwise),
    Move(Face.right, Turn.half),
  ]),
];

/// Le 54 lettere di Kociemba dello [state].
String _facelets(CubeState state) => kociembaFacelets(
  cp: state.cornerPermutation,
  co: state.cornerOrientation,
  ep: state.edgePermutation,
  eo: state.edgeOrientation,
);

/// L'orientazione che si ha girando il cubo di [turn] attorno a [axis].
Orientation _turned(RotationAxis axis, Turn turn) =>
    Orientation.standard.rotated(axis, turn);

void main() {
  group('StickerCell: che casella è', () {
    test('il centro è la casella 4 di ogni faccia', () {
      for (final cell in _allCells) {
        expect(cell.isCenter, cell.index == 4, reason: '$cell');
      }
    });

    test('un centro non è un posto di angolo né di spigolo', () {
      for (final face in Face.values) {
        expect(StickerCell(face, 4).cornerPlace, isNull);
        expect(StickerCell(face, 4).edgePlace, isNull);
      }
    });

    test('gli angoli stanno negli angoli, gli spigoli sui lati', () {
      for (final cell in _allCells) {
        expect(
          cell.cornerPlace != null,
          [0, 2, 6, 8].contains(cell.index),
          reason: '$cell',
        );
        expect(
          cell.edgePlace != null,
          [1, 3, 5, 7].contains(cell.index),
          reason: '$cell',
        );
      }
    });

    test('ogni posto di angolo torna alla sua casella e viceversa', () {
      for (var corner = 0; corner < 8; corner++) {
        for (var slot = 0; slot < 3; slot++) {
          final place = CornerSticker.at(corner, slot);

          expect(StickerCell.ofCorner(place).cornerPlace, place);
        }
      }
    });

    test('ogni posto di spigolo torna alla sua casella e viceversa', () {
      for (var edge = 0; edge < 12; edge++) {
        for (var slot = 0; slot < 2; slot++) {
          final place = EdgeSticker.at(edge, slot);

          expect(StickerCell.ofEdge(place).edgePlace, place);
        }
      }
    });

    test('alcune caselle e il loro posto', () {
      expect(
        const StickerCell(Face.up, 8).cornerPlace,
        CornerSticker(Face.up, Face.right, Face.front),
      );
      expect(
        const StickerCell(Face.left, 0).cornerPlace,
        CornerSticker(Face.left, Face.back, Face.up),
      );
      expect(
        const StickerCell(Face.up, 5).edgePlace,
        EdgeSticker(Face.up, Face.right),
      );
      expect(
        const StickerCell(Face.front, 3).edgePlace,
        EdgeSticker(Face.front, Face.left),
      );
    });
  });

  group('StickerCell.inView', () {
    test("con l'orientazione standard la casella resta la stessa", () {
      for (final cell in _allCells) {
        expect(cell.inView(Orientation.standard), cell, reason: '$cell');
      }
    });

    test('con ogni orientazione le 54 caselle vanno in 54 diverse', () {
      for (final view in Orientation.all) {
        final seen = {for (final cell in _allCells) cell.inView(view)};

        expect(seen, hasLength(54), reason: '${view.startRotations}');
      }
    });

    test('un centro va dove la vista mostra la sua faccia', () {
      for (final view in Orientation.all) {
        for (final face in Face.values) {
          expect(
            StickerCell(face, 4).inView(view),
            StickerCell(view.positionOf(face), 4),
            reason: '$face ${view.startRotations}',
          );
        }
      }
    });

    test('gli sticker di un pezzo restano insieme sullo stesso pezzo', () {
      for (final view in Orientation.all) {
        for (var corner = 0; corner < 8; corner++) {
          final moved = <int?>{};
          for (var slot = 0; slot < 3; slot++) {
            final cell = StickerCell.ofCorner(CornerSticker.at(corner, slot));
            moved.add(cell.inView(view).cornerPlace?.cornerIndex);
          }

          expect(moved, hasLength(1), reason: 'angolo $corner');
          expect(moved.single, isNotNull);
        }
        for (var edge = 0; edge < 12; edge++) {
          final moved = <int?>{};
          for (var slot = 0; slot < 2; slot++) {
            final cell = StickerCell.ofEdge(EdgeSticker.at(edge, slot));
            moved.add(cell.inView(view).edgePlace?.edgeIndex);
          }

          expect(moved, hasLength(1), reason: 'spigolo $edge');
          expect(moved.single, isNotNull);
        }
      }
    });

    test('con x gli sticker di U vanno su B, quelli di F salgono su U', () {
      final view = _turned(RotationAxis.x, Turn.clockwise);

      expect(
        const StickerCell(Face.up, 8).inView(view),
        const StickerCell(Face.back, 0),
      );
      expect(
        const StickerCell(Face.up, 5).inView(view),
        const StickerCell(Face.back, 3),
      );
      expect(
        const StickerCell(Face.front, 2).inView(view),
        const StickerCell(Face.up, 2),
      );
      expect(
        const StickerCell(Face.front, 7).inView(view),
        const StickerCell(Face.up, 7),
      );
    });

    test('con y gli sticker di F vanno su L e quelli di U girano su U', () {
      final view = _turned(RotationAxis.y, Turn.clockwise);

      expect(
        const StickerCell(Face.up, 8).inView(view),
        const StickerCell(Face.up, 6),
      );
      expect(
        const StickerCell(Face.up, 5).inView(view),
        const StickerCell(Face.up, 7),
      );
      expect(
        const StickerCell(Face.front, 2).inView(view),
        const StickerCell(Face.left, 2),
      );
    });

    test('con z gli sticker di U vanno su R e quelli di F girano su F', () {
      final view = _turned(RotationAxis.z, Turn.clockwise);

      expect(
        const StickerCell(Face.up, 8).inView(view),
        const StickerCell(Face.right, 6),
      );
      expect(
        const StickerCell(Face.up, 5).inView(view),
        const StickerCell(Face.right, 7),
      );
      expect(
        const StickerCell(Face.front, 2).inView(view),
        const StickerCell(Face.front, 8),
      );
    });

    test('con x2 gli sticker di U vanno su D e quelli di F su B', () {
      final view = _turned(RotationAxis.x, Turn.half);

      expect(
        const StickerCell(Face.up, 8).inView(view),
        const StickerCell(Face.down, 8),
      );
      expect(
        const StickerCell(Face.front, 2).inView(view),
        const StickerCell(Face.back, 6),
      );
    });

    test('girare la vista e rigirarla al contrario riporta la casella', () {
      final forward = _turned(RotationAxis.x, Turn.clockwise);
      final back = forward.rotated(RotationAxis.x, Turn.counterclockwise);

      for (final cell in _allCells) {
        expect(cell.inView(back), cell, reason: '$cell');
      }
    });

    test('è la stessa casella che la vista 3D disegna con quel colore', () {
      // Lo stato nel riferimento dell'utente, `userStateFor`, ha in ogni
      // casella il nome della posizione dove sta il centro di quel colore: la
      // casella portata dalla vista deve avere il colore dello stesso sticker.
      for (final view in Orientation.all) {
        for (final state in _states) {
          final cube = _facelets(state);
          final user = _facelets(view.userStateFor(state));
          for (final cell in _allCells) {
            final seen = cell.inView(view);
            final letter = cube[cell.face.index * 9 + cell.index];
            final face = Face.values.firstWhere((f) => f.letter == letter);

            expect(
              user[seen.face.index * 9 + seen.index],
              view.positionOf(face).letter,
              reason: '$cell ${view.startRotations}',
            );
          }
        }
      }
    });
  });
}
