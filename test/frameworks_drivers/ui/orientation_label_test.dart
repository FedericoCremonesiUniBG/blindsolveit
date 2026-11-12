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

  group('orientationChoices', () {
    test('sono le 24 orientazioni, ognuna una volta', () {
      expect(orientationChoices, hasLength(24));
      expect(orientationChoices.toSet(), hasLength(24));
      expect(orientationChoices.toSet(), Orientation.all.toSet());
    });

    test('ogni orientazione ha un nome diverso', () {
      final labels = orientationChoices.map(orientationLabel).toSet();

      expect(labels, hasLength(24));
    });

    test('lo standard è il primo', () {
      expect(orientationChoices.first, Orientation.standard);
    });

    test('le altre sono in ordine alfabetico del nome', () {
      final labels = orientationChoices.skip(1).map(orientationLabel).toList();

      expect(labels, [...labels]..sort());
    });

    test("l'elenco non si può modificare", () {
      expect(
        () => orientationChoices.add(Orientation.standard),
        throwsUnsupportedError,
      );
    });
  });
}
