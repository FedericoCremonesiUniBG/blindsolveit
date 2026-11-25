import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// L'orientazione che si ottiene da [from] facendo le [rotations].
Orientation _apply(Orientation from, List<RotationMove> rotations) {
  var result = from;
  for (final rotation in rotations) {
    result = result.rotated(rotation.axis, rotation.turn);
  }
  return result;
}

/// Tutte le rotazioni a quarto di giro e a mezzo giro, in tutti i versi.
final _allRotations = <RotationMove>[
  for (final axis in RotationAxis.values)
    for (final turn in Turn.values) RotationMove(axis, turn),
];

void main() {
  group('Orientation.rotationsTo', () {
    test("da un'orientazione a se stessa non serve nessuna rotazione", () {
      for (final orientation in Orientation.all) {
        expect(orientation.rotationsTo(orientation), isEmpty);
      }
    });

    test("le rotazioni date portano da un'orientazione all'altra", () {
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final rotations = from.rotationsTo(to);

          expect(_apply(from, rotations), to);
        }
      }
    });

    test('servono al più due rotazioni, e le coppie si dividono così', () {
      final lengths = <int, int>{};
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final length = from.rotationsTo(to).length;
          lengths[length] = (lengths[length] ?? 0) + 1;
        }
      }

      // 24 coppie uguali, 24 * 9 a una rotazione, 24 * 14 a due.
      expect(lengths, {0: 24, 1: 216, 2: 336});
    });

    test('non esiste una strada più corta', () {
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final length = from.rotationsTo(to).length;

          if (length == 2) {
            for (final single in _allRotations) {
              expect(_apply(from, [single]), isNot(to));
            }
          }
          if (length == 1) {
            expect(from, isNot(to));
          }
        }
      }
    });

    test('dallo standard dà le rotazioni di partenza', () {
      for (final orientation in Orientation.all) {
        expect(
          Orientation.standard.rotationsTo(orientation),
          orientation.startRotations,
        );
      }
    });

    test('una rotazione sola è la strada per arrivare al risultato', () {
      for (final from in Orientation.all) {
        for (final rotation in _allRotations) {
          final to = from.rotated(rotation.axis, rotation.turn);

          expect(from.rotationsTo(to), [rotation]);
        }
      }
    });

    test('la strada inversa riporta indietro', () {
      for (final from in Orientation.all) {
        for (final to in Orientation.all) {
          final there = from.rotationsTo(to);
          final back = to.rotationsTo(from);

          expect(_apply(_apply(from, there), back), from);
          expect(back.length, there.length);
        }
      }
    });

    test('la lista non si può modificare', () {
      final rotations = Orientation.standard.rotationsTo(
        Orientation.standard.rotated(RotationAxis.x, Turn.clockwise),
      );

      expect(
        () => rotations.add(const RotationMove(RotationAxis.y, Turn.half)),
        throwsUnsupportedError,
      );
    });
  });
}
