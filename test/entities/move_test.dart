import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';

void main() {
  group('Face', () {
    test("le facce sono nell'ordine U, R, F, D, L, B", () {
      expect(Face.values.map((face) => face.letter).join(), 'URFDLB');
    });

    test('le facce opposte sono U e D, R e L, F e B', () {
      expect(Face.up.opposite, Face.down);
      expect(Face.down.opposite, Face.up);
      expect(Face.right.opposite, Face.left);
      expect(Face.left.opposite, Face.right);
      expect(Face.front.opposite, Face.back);
      expect(Face.back.opposite, Face.front);
    });

    test("l'opposta dell'opposta è la faccia di partenza", () {
      for (final face in Face.values) {
        expect(face.opposite.opposite, face);
        expect(face.opposite, isNot(face));
      }
    });
  });

  group('Turn', () {
    test('i giri valgono 1, 2 e 3 quarti di giro orari', () {
      expect(Turn.clockwise.quarters, 1);
      expect(Turn.half.quarters, 2);
      expect(Turn.counterclockwise.quarters, 3);
    });

    test("l'inverso scambia orario e antiorario e lascia il mezzo giro", () {
      expect(Turn.clockwise.inverse, Turn.counterclockwise);
      expect(Turn.counterclockwise.inverse, Turn.clockwise);
      expect(Turn.half.inverse, Turn.half);
    });
  });

  group('Move', () {
    test('si scrive con la notazione', () {
      expect(const Move(Face.right, Turn.clockwise).toString(), 'R');
      expect(const Move(Face.up, Turn.counterclockwise).toString(), "U'");
      expect(const Move(Face.back, Turn.half).toString(), 'B2');
    });

    test("l'inversa ha la stessa faccia e il giro opposto", () {
      const move = Move(Face.front, Turn.clockwise);

      expect(move.inverse, const Move(Face.front, Turn.counterclockwise));
      expect(move.inverse.inverse, move);
      expect(
        const Move(Face.down, Turn.half).inverse,
        const Move(Face.down, Turn.half),
      );
    });

    test(
      'due mosse sono uguali se hanno la stessa faccia e lo stesso giro',
      () {
        const move = Move(Face.left, Turn.clockwise);

        expect(const Move(Face.left, Turn.clockwise), move);
        expect(const Move(Face.left, Turn.clockwise).hashCode, move.hashCode);
        expect(const Move(Face.right, Turn.clockwise), isNot(move));
        expect(const Move(Face.left, Turn.half), isNot(move));
      },
    );
  });
}
