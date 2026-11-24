import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';

void main() {
  group('orientationLabel', () {
    test('lo standard è bianco in alto e verde davanti', () {
      expect(
        orientationLabel(Orientation.standard),
        'Bianco in alto, verde davanti',
      );
    });

    test('con z2 il giallo è in alto e il verde resta davanti', () {
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );

      expect(orientationLabel(yellowTop), 'Giallo in alto, verde davanti');
    });

    test('il nome dà i colori dei centri in alto e davanti', () {
      final redTop = Orientation.fromTopAndFront(
        top: Face.right,
        front: Face.up,
      );
      final blueTop = Orientation.fromTopAndFront(
        top: Face.back,
        front: Face.left,
      );

      expect(orientationLabel(redTop), 'Rosso in alto, bianco davanti');
      expect(orientationLabel(blueTop), 'Blu in alto, arancione davanti');
    });
  });

  group('faceColorName e faceColorTitle', () {
    test('ogni faccia ha il colore del suo centro', () {
      expect(
        {for (final face in Face.values) face: faceColorName(face)},
        {
          Face.up: 'bianco',
          Face.down: 'giallo',
          Face.front: 'verde',
          Face.back: 'blu',
          Face.right: 'rosso',
          Face.left: 'arancione',
        },
      );
    });

    test("il titolo è il colore con l'iniziale maiuscola", () {
      expect(
        [for (final face in Face.values) faceColorTitle(face)],
        ['Bianco', 'Rosso', 'Verde', 'Giallo', 'Arancione', 'Blu'],
      );
    });

    test('i sei colori sono diversi', () {
      final names = {for (final face in Face.values) faceColorName(face)};

      expect(names, hasLength(6));
    });
  });
}
