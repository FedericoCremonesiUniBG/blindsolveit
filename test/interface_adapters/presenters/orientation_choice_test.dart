import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/interface_adapters/presenters/orientation_choice.dart';

/// Tutte le scelte possibili: ogni faccia in alto con ogni faccia ammessa
/// davanti.
List<OrientationChoice> _allChoices() => [
  for (final top in OrientationChoice.topFaces)
    for (final front in OrientationChoice.frontFacesFor(top))
      OrientationChoice.of(Orientation.fromTopAndFront(top: top, front: front)),
];

void main() {
  group('OrientationChoice.topFaces', () {
    test('sono le sei facce, una volta ciascuna', () {
      expect(OrientationChoice.topFaces, hasLength(6));
      expect(OrientationChoice.topFaces.toSet(), Face.values.toSet());
    });

    test('vanno in coppie di opposte, con il bianco per primo', () {
      expect(OrientationChoice.topFaces, [
        Face.up,
        Face.down,
        Face.front,
        Face.back,
        Face.right,
        Face.left,
      ]);
    });
  });

  group('OrientationChoice.frontFacesFor', () {
    test('con il bianco in alto davanti: verde, blu, rosso, arancione', () {
      expect(OrientationChoice.frontFacesFor(Face.up), [
        Face.front,
        Face.back,
        Face.right,
        Face.left,
      ]);
    });

    test('con il rosso in alto davanti: bianco, giallo, verde, blu', () {
      expect(OrientationChoice.frontFacesFor(Face.right), [
        Face.up,
        Face.down,
        Face.front,
        Face.back,
      ]);
    });

    test('mai la stessa faccia né la sua opposta, e sempre quattro facce', () {
      for (final top in Face.values) {
        final fronts = OrientationChoice.frontFacesFor(top);

        expect(fronts, hasLength(4), reason: '$top');
        expect(fronts, isNot(contains(top)), reason: '$top');
        expect(fronts, isNot(contains(top.opposite)), reason: '$top');
      }
    });

    test('con facce opposte in alto gli elenchi sono uguali', () {
      for (final top in Face.values) {
        expect(
          OrientationChoice.frontFacesFor(top),
          OrientationChoice.frontFacesFor(top.opposite),
          reason: '$top',
        );
      }
    });
  });

  group('OrientationChoice.of e orientation', () {
    test('lo standard è bianco in alto e verde davanti', () {
      final choice = OrientationChoice.of(Orientation.standard);

      expect(choice.top, Face.up);
      expect(choice.front, Face.front);
      expect(choice.orientation, Orientation.standard);
    });

    test('lo standard è la prima voce di tutte e due le rotelle', () {
      final choice = OrientationChoice.of(Orientation.standard);

      expect(OrientationChoice.topFaces.indexOf(choice.top), 0);
      expect(choice.frontFaces.indexOf(choice.front), 0);
    });

    test('ogni orientazione torna uguale a se stessa', () {
      for (final orientation in Orientation.all) {
        expect(
          OrientationChoice.of(orientation).orientation,
          orientation,
          reason: '$orientation',
        );
      }
    });

    test('le scelte possibili sono le 24 orientazioni, una volta ciascuna', () {
      final orientations = [
        for (final choice in _allChoices()) choice.orientation,
      ];

      expect(orientations, hasLength(24));
      expect(orientations.toSet(), Orientation.all.toSet());
    });

    test('la faccia davanti è sempre tra quelle ammesse', () {
      for (final choice in _allChoices()) {
        expect(choice.frontFaces, contains(choice.front), reason: '$choice');
      }
    });
  });

  group('OrientationChoice.withTop', () {
    test('cambia solo la faccia in alto se le facce ammesse restano', () {
      final choice = OrientationChoice.of(Orientation.standard);

      final yellow = choice.withTop(Face.down);

      expect(yellow.top, Face.down);
      expect(yellow.front, Face.front);
      expect(
        yellow.orientation,
        Orientation.fromTopAndFront(top: Face.down, front: Face.front),
      );
    });

    test('con un altro asse in alto la rotella davanti resta al suo posto', () {
      // Bianco in alto e rosso davanti: il rosso è la terza voce.
      final choice = OrientationChoice.of(
        Orientation.fromTopAndFront(top: Face.up, front: Face.right),
      );
      expect(choice.frontFaces.indexOf(choice.front), 2);

      final green = choice.withTop(Face.front);

      expect(green.top, Face.front);
      expect(green.frontFaces, [Face.up, Face.down, Face.right, Face.left]);
      expect(green.frontFaces.indexOf(green.front), 2);
      expect(green.front, Face.right);
    });

    test('se il colore davanti non è più ammesso prende quello del posto', () {
      // Bianco in alto e verde davanti (prima voce): con il verde in alto il
      // verde non può stare davanti, e la prima voce diventa il bianco.
      final choice = OrientationChoice.of(Orientation.standard);

      final green = choice.withTop(Face.front);

      expect(green.front, Face.up);
    });

    test('la faccia davanti è sempre ammessa, per ogni scelta e faccia', () {
      for (final choice in _allChoices()) {
        for (final top in Face.values) {
          final next = choice.withTop(top);
          final reason = '$choice -> $top';

          expect(next.top, top, reason: reason);
          expect(next.frontFaces, contains(next.front), reason: reason);
          expect(() => next.orientation, returnsNormally, reason: reason);
        }
      }
    });

    test('il posto della rotella davanti non cambia mai', () {
      for (final choice in _allChoices()) {
        final place = choice.frontFaces.indexOf(choice.front);
        for (final top in Face.values) {
          final next = choice.withTop(top);

          expect(next.frontFaces.indexOf(next.front), place);
        }
      }
    });

    test('il risultato non dipende dai colori attraversati girando', () {
      for (final choice in _allChoices()) {
        for (final via in Face.values) {
          for (final top in Face.values) {
            final direct = choice.withTop(top);
            final stepwise = choice.withTop(via).withTop(top);

            expect(stepwise.top, direct.top, reason: '$choice via $via');
            expect(stepwise.front, direct.front, reason: '$choice via $via');
          }
        }
      }
    });
  });

  group('OrientationChoice.withFront', () {
    test('cambia solo la faccia davanti', () {
      final choice = OrientationChoice.of(Orientation.standard);

      final blue = choice.withFront(Face.back);

      expect(blue.top, Face.up);
      expect(blue.front, Face.back);
    });

    test('accetta ognuna delle quattro facce ammesse', () {
      final choice = OrientationChoice.of(Orientation.standard);

      for (final front in choice.frontFaces) {
        expect(choice.withFront(front).front, front);
      }
    });

    test('rifiuta la faccia in alto e la sua opposta', () {
      final choice = OrientationChoice.of(Orientation.standard);

      expect(() => choice.withFront(Face.up), throwsArgumentError);
      expect(() => choice.withFront(Face.down), throwsArgumentError);
    });
  });

  test('toString dice le due facce', () {
    expect(
      OrientationChoice.of(Orientation.standard).toString(),
      'OrientationChoice(top: U, front: F)',
    );
  });
}
