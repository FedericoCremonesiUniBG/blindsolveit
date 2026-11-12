import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// Rosso in alto e bianco davanti.
Orientation _redTop() =>
    Orientation.fromTopAndFront(top: Face.right, front: Face.up);

void main() {
  group('OrientationPreference', () {
    test("senza una scelta vale l'orientazione standard", () {
      expect(OrientationPreference().current, Orientation.standard);
    });

    test("parte dall'orientazione data", () {
      expect(OrientationPreference(_yellowTop()).current, _yellowTop());
    });

    test('choose cambia la scelta', () {
      final preference = OrientationPreference();

      preference.choose(_yellowTop());

      expect(preference.current, _yellowTop());
    });

    test("l'ultima scelta vince, anche se è lo standard", () {
      final preference = OrientationPreference();

      preference.choose(_yellowTop());
      preference.choose(_redTop());
      expect(preference.current, _redTop());

      preference.choose(Orientation.standard);
      expect(preference.current, Orientation.standard);
    });
  });
}
