import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';

import '../fixtures/sticker_text.dart';

// La casella di un posto di spigolo o di angolo nella vista del cubo (card
// #77). La numerazione è quella della stringa di Kociemba, controllata sul
// cubo risolto: la lettera della casella è quella della faccia del posto.

const _solved = 'UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB';

/// I 24 posti di angolo: gli otto angoli per i loro tre posti.
final _cornerPlaces = [
  for (var corner = 0; corner < 8; corner++)
    for (var slot = 0; slot < 3; slot++) CornerSticker.at(corner, slot),
];

/// I 24 posti di spigolo: i dodici spigoli per i loro due posti.
final _edgePlaces = [
  for (var edge = 0; edge < 12; edge++)
    for (var slot = 0; slot < 2; slot++) EdgeSticker.at(edge, slot),
];

/// Il numero dato, che non è una costante: serve a provare un costruttore con
/// un numero non valido senza che sia un errore di compilazione.
int _plain(int value) => value;

void main() {
  group('StickerCell', () {
    test('tiene la faccia e il posto', () {
      const cell = StickerCell(Face.right, 7);

      expect(cell.face, Face.right);
      expect(cell.index, 7);
    });

    test('il posto va da 0 a 8', () {
      expect(
        () => StickerCell(Face.up, _plain(9)),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => StickerCell(Face.up, _plain(-1)),
        throwsA(isA<AssertionError>()),
      );
    });

    test('due caselle con la stessa faccia e lo stesso posto sono uguali', () {
      expect(const StickerCell(Face.up, 5), const StickerCell(Face.up, 5));
      expect(
        const StickerCell(Face.up, 5).hashCode,
        const StickerCell(Face.up, 5).hashCode,
      );
      expect(
        const StickerCell(Face.up, 5),
        isNot(const StickerCell(Face.up, 3)),
      );
      expect(
        const StickerCell(Face.up, 5),
        isNot(const StickerCell(Face.front, 5)),
      );
    });

    test('si scrive con la lettera della faccia e il posto', () {
      expect(const StickerCell(Face.up, 5).toString(), 'U5');
      expect(const StickerCell(Face.back, 0).toString(), 'B0');
    });
  });

  group('StickerCell.ofFacelet', () {
    test("numera le facce nell'ordine U, R, F, D, L, B", () {
      expect(StickerCell.ofFacelet(0), const StickerCell(Face.up, 0));
      expect(StickerCell.ofFacelet(8), const StickerCell(Face.up, 8));
      expect(StickerCell.ofFacelet(9), const StickerCell(Face.right, 0));
      expect(StickerCell.ofFacelet(22), const StickerCell(Face.front, 4));
      expect(StickerCell.ofFacelet(27), const StickerCell(Face.down, 0));
      expect(StickerCell.ofFacelet(36), const StickerCell(Face.left, 0));
      expect(StickerCell.ofFacelet(53), const StickerCell(Face.back, 8));
    });

    test('fuori dai 54 sticker lancia RangeError', () {
      expect(() => StickerCell.ofFacelet(-1), throwsRangeError);
      expect(() => StickerCell.ofFacelet(54), throwsRangeError);
    });
  });

  group('StickerCell dei posti', () {
    test('i posti degli spigoli hanno la lettera della loro faccia', () {
      for (final place in _edgePlaces) {
        final cell = StickerCell.ofEdge(place);

        expect(cell.face, place.face, reason: '$place');
        expect(_solved[cell.face.index * 9 + cell.index], place.face.letter);
      }
    });

    test('i posti degli angoli hanno la lettera della loro faccia', () {
      for (final place in _cornerPlaces) {
        final cell = StickerCell.ofCorner(place);

        expect(cell.face, place.face, reason: '$place');
        expect(_solved[cell.face.index * 9 + cell.index], place.face.letter);
      }
    });

    test('le 48 caselle sono tutte diverse e nessuna è un centro', () {
      final cells = {
        for (final place in _edgePlaces) StickerCell.ofEdge(place),
        for (final place in _cornerPlaces) StickerCell.ofCorner(place),
      };

      expect(cells, hasLength(48));
      expect(cells.where((cell) => cell.index == 4), isEmpty);
    });

    test('gli spigoli stanno al centro dei lati, gli angoli negli angoli', () {
      for (final place in _edgePlaces) {
        expect([1, 3, 5, 7], contains(StickerCell.ofEdge(place).index));
      }
      for (final place in _cornerPlaces) {
        expect([0, 2, 6, 8], contains(StickerCell.ofCorner(place).index));
      }
    });

    test('alcuni posti dei buffer e dei bersagli', () {
      // Lo sticker U dello spigolo UR (buffer B), lo sticker U di UL
      // (bersaglio D), lo sticker F di FL (lettera L).
      expect(
        StickerCell.ofEdge(edgeSticker('UR')),
        const StickerCell(Face.up, 5),
      );
      expect(
        StickerCell.ofEdge(edgeSticker('UL')),
        const StickerCell(Face.up, 3),
      );
      expect(
        StickerCell.ofEdge(edgeSticker('FL')),
        const StickerCell(Face.front, 3),
      );
      // Lo sticker L dell'angolo LBU (buffer E), lo sticker D di DFR
      // (bersaglio V), lo sticker U di URF.
      expect(
        StickerCell.ofCorner(cornerSticker('LBU')),
        const StickerCell(Face.left, 0),
      );
      expect(
        StickerCell.ofCorner(cornerSticker('DFR')),
        const StickerCell(Face.down, 2),
      );
      expect(
        StickerCell.ofCorner(cornerSticker('URF')),
        const StickerCell(Face.up, 8),
      );
    });
  });

  group('posti nella stringa di Kociemba', () {
    test('un posto di spigolo e uno di angolo hanno la loro posizione', () {
      expect(edgePlaceFacelet(edgeSticker('UR')), 5);
      expect(edgePlaceFacelet(edgeSticker('RU')), 10);
      expect(cornerPlaceFacelet(cornerSticker('URF')), 8);
      expect(cornerPlaceFacelet(cornerSticker('RFU')), 9);
      expect(cornerPlaceFacelet(cornerSticker('FUR')), 20);
    });
  });
}
