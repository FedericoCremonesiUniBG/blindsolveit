import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Tutte le mosse della forma scritta: 3 giri per 6 di faccia, 6 wide,
/// 3 dello strato centrale e 3 rotazioni, 54 in tutto.
final _allMoves = <WrittenMove>[
  for (final turn in Turn.values) ...[
    for (final face in Face.values) FaceMove(face, turn),
    for (final face in Face.values) WideMove(face, turn),
    for (final slice in Slice.values) SliceMove(slice, turn),
    for (final axis in RotationAxis.values) RotationMove(axis, turn),
  ],
];

/// Il giro che ogni segno rappresenta: R3 vale tre quarti di giro orari,
/// cioè R', e R3' vale tre quarti antiorari, cioè R.
const _turnBySuffix = {
  '': Turn.clockwise,
  "'": Turn.counterclockwise,
  '2': Turn.half,
  "2'": Turn.half,
  '3': Turn.counterclockwise,
  "3'": Turn.clockwise,
};

void main() {
  group('Slice e RotationAxis', () {
    test('gli strati intermedi sono M, E, S', () {
      expect(Slice.values.map((slice) => slice.letter).join(), 'MES');
    });

    test('gli assi di rotazione sono x, y, z', () {
      expect(RotationAxis.values.map((axis) => axis.letter).join(), 'xyz');
    });
  });

  group('WrittenMove.tryParse', () {
    test('mosse di faccia', () {
      const expected = {
        'U': FaceMove(Face.up, Turn.clockwise),
        "R'": FaceMove(Face.right, Turn.counterclockwise),
        'F2': FaceMove(Face.front, Turn.half),
        'D': FaceMove(Face.down, Turn.clockwise),
        "L'": FaceMove(Face.left, Turn.counterclockwise),
        'B2': FaceMove(Face.back, Turn.half),
      };
      expected.forEach((token, move) {
        expect(WrittenMove.tryParse(token), move, reason: token);
      });
    });

    test('mosse wide, con la w e con la lettera minuscola', () {
      const expected = {
        'Uw': WideMove(Face.up, Turn.clockwise),
        'u': WideMove(Face.up, Turn.clockwise),
        'Dw': WideMove(Face.down, Turn.clockwise),
        'd': WideMove(Face.down, Turn.clockwise),
        'Rw': WideMove(Face.right, Turn.clockwise),
        'r': WideMove(Face.right, Turn.clockwise),
        "Lw'": WideMove(Face.left, Turn.counterclockwise),
        "l'": WideMove(Face.left, Turn.counterclockwise),
        'Fw2': WideMove(Face.front, Turn.half),
        'f2': WideMove(Face.front, Turn.half),
        'Bw': WideMove(Face.back, Turn.clockwise),
        'b': WideMove(Face.back, Turn.clockwise),
      };
      expected.forEach((token, move) {
        expect(WrittenMove.tryParse(token), move, reason: token);
      });
    });

    test('mosse dello strato centrale', () {
      const expected = {
        'M': SliceMove(Slice.middle, Turn.clockwise),
        "E'": SliceMove(Slice.equator, Turn.counterclockwise),
        'S2': SliceMove(Slice.standing, Turn.half),
      };
      expected.forEach((token, move) {
        expect(WrittenMove.tryParse(token), move, reason: token);
      });
    });

    test('rotazioni del cubo', () {
      const expected = {
        'x': RotationMove(RotationAxis.x, Turn.clockwise),
        "y'": RotationMove(RotationAxis.y, Turn.counterclockwise),
        'z2': RotationMove(RotationAxis.z, Turn.half),
      };
      expected.forEach((token, move) {
        expect(WrittenMove.tryParse(token), move, reason: token);
      });
    });

    test('i sei segni di giro su ogni faccia, normale e wide', () {
      for (final face in Face.values) {
        final letter = face.letter;
        _turnBySuffix.forEach((suffix, turn) {
          expect(
            WrittenMove.tryParse('$letter$suffix'),
            FaceMove(face, turn),
            reason: '$letter$suffix',
          );
          expect(
            WrittenMove.tryParse('${letter}w$suffix'),
            WideMove(face, turn),
            reason: '${letter}w$suffix',
          );
          expect(
            WrittenMove.tryParse('${letter.toLowerCase()}$suffix'),
            WideMove(face, turn),
            reason: '${letter.toLowerCase()}$suffix',
          );
        });
      }
    });

    test(
      'i sei segni di giro valgono anche per strato centrale e rotazioni',
      () {
        _turnBySuffix.forEach((suffix, turn) {
          for (final slice in Slice.values) {
            expect(
              WrittenMove.tryParse('${slice.letter}$suffix'),
              SliceMove(slice, turn),
              reason: '${slice.letter}$suffix',
            );
          }
          for (final axis in RotationAxis.values) {
            expect(
              WrittenMove.tryParse('${axis.letter}$suffix'),
              RotationMove(axis, turn),
              reason: '${axis.letter}$suffix',
            );
          }
        });
      },
    );

    test("l'apostrofo tipografico vale come l'apostrofo", () {
      const expected = {
        'R\u2019': FaceMove(Face.right, Turn.counterclockwise),
        'R3\u2019': FaceMove(Face.right, Turn.clockwise),
        'Uw\u2019': WideMove(Face.up, Turn.counterclockwise),
        'M\u2019': SliceMove(Slice.middle, Turn.counterclockwise),
        'x2\u2019': RotationMove(RotationAxis.x, Turn.half),
      };
      expected.forEach((token, move) {
        expect(WrittenMove.tryParse(token), move, reason: token);
      });
    });

    test('ciò che non è una mossa dà null', () {
      for (final token in [
        '',
        ' ',
        'Q',
        'RR',
        'R0',
        'R1',
        'R4',
        'R33',
        "R3''",
        "R'3",
        "R''",
        "R'2",
        'R22',
        'm',
        'e',
        's',
        'X',
        'Y',
        'Z',
        'uw',
        'UW',
        'Rww',
        'w',
        '2R',
        '3Rw',
        'R2w',
        '(R',
        "R'U",
        'R U',
        ' R',
        'R ',
      ]) {
        expect(WrittenMove.tryParse(token), isNull, reason: "'$token'");
      }
    });

    test('ogni mossa riscritta con toString si rilegge uguale', () {
      for (final move in _allMoves) {
        expect(WrittenMove.tryParse('$move'), move, reason: '$move');
      }
    });

    test('toString: wide con la w, mezzo giro senza apostrofo', () {
      const expected = {
        'u': 'Uw',
        "r'": "Rw'",
        "R2'": 'R2',
        'R3': "R'",
        "R3'": 'R',
        'Rw3': "Rw'",
        'Uw2': 'Uw2',
        "M'": "M'",
        'E': 'E',
        'z2': 'z2',
      };
      expected.forEach((token, written) {
        expect('${WrittenMove.tryParse(token)}', written, reason: token);
      });
    });

    test('due mosse sono uguali se hanno lo stesso tipo, simbolo e giro', () {
      const face = FaceMove(Face.right, Turn.clockwise);
      expect(const FaceMove(Face.right, Turn.clockwise), face);
      expect(
        const FaceMove(Face.right, Turn.clockwise).hashCode,
        face.hashCode,
      );
      expect(const FaceMove(Face.left, Turn.clockwise), isNot(face));
      expect(const FaceMove(Face.right, Turn.half), isNot(face));

      const wide = WideMove(Face.right, Turn.clockwise);
      expect(const WideMove(Face.right, Turn.clockwise), wide);
      expect(const WideMove(Face.left, Turn.clockwise), isNot(wide));
      expect(const WideMove(Face.right, Turn.half), isNot(wide));

      const slice = SliceMove(Slice.middle, Turn.clockwise);
      expect(const SliceMove(Slice.middle, Turn.clockwise), slice);
      expect(const SliceMove(Slice.equator, Turn.clockwise), isNot(slice));
      expect(const SliceMove(Slice.middle, Turn.half), isNot(slice));

      const rotation = RotationMove(RotationAxis.x, Turn.clockwise);
      expect(const RotationMove(RotationAxis.x, Turn.clockwise), rotation);
      expect(
        const RotationMove(RotationAxis.y, Turn.clockwise),
        isNot(rotation),
      );
      expect(const RotationMove(RotationAxis.x, Turn.half), isNot(rotation));

      // R, Rw e x girano nello stesso verso, ma sono mosse diverse.
      expect(wide, isNot(face));
      expect(rotation, isNot(face));

      // Uw e u sono la stessa mossa.
      expect(WrittenMove.tryParse('Uw'), WrittenMove.tryParse('u'));
    });
  });

  group('WrittenMove.parseAll', () {
    test("una sequenza con una mossa wide: Uw R U R' U' Uw'", () {
      expect(WrittenMove.parseAll("Uw R U R' U' Uw'"), [
        const WideMove(Face.up, Turn.clockwise),
        const FaceMove(Face.right, Turn.clockwise),
        const FaceMove(Face.up, Turn.clockwise),
        const FaceMove(Face.right, Turn.counterclockwise),
        const FaceMove(Face.up, Turn.counterclockwise),
        const WideMove(Face.up, Turn.counterclockwise),
      ]);
    });

    test('gli spazi possono essere più di uno, anche a capo', () {
      expect(WrittenMove.parseAll("  R   U\nR'\tU' ").join(' '), "R U R' U'");
    });

    test('una sequenza vuota o di soli spazi dà nessuna mossa', () {
      for (final notation in ['', '   ', '\n']) {
        expect(WrittenMove.parseAll(notation), isEmpty, reason: "'$notation'");
      }
    });

    test('una sequenza con tutti i tipi di mossa', () {
      final moves = WrittenMove.parseAll("R u M' x2 E S'");

      expect(moves.map((move) => move.runtimeType).toList(), [
        FaceMove,
        WideMove,
        SliceMove,
        RotationMove,
        SliceMove,
        SliceMove,
      ]);
      expect(moves.join(' '), "R Uw M' x2 E S'");
    });

    test('una mossa non valida dà un errore con la posizione', () {
      const expectedOffsets = {
        "R U Q R'": 4,
        'Q': 0,
        'R Q': 2,
        'R  U Rx': 5,
        "R U\nR'  Z": 8,
      };
      expectedOffsets.forEach((notation, offset) {
        expect(
          () => WrittenMove.parseAll(notation),
          throwsA(
            isA<FormatException>()
                .having((error) => error.source, 'source', notation)
                .having((error) => error.offset, 'offset', offset),
          ),
          reason: notation,
        );
      });
    });

    test("il messaggio dell'errore dice quale mossa non è valida", () {
      expect(
        () => WrittenMove.parseAll("R U Q R'"),
        throwsA(
          isA<FormatException>().having(
            (error) => error.message,
            'message',
            'Mossa non valida: Q',
          ),
        ),
      );
    });

    test('le mosse senza spazi non si leggono', () {
      expect(() => WrittenMove.parseAll("RUR'U'"), throwsFormatException);
    });
  });
}
