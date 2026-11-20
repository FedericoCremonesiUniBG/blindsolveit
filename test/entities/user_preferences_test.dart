import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/user_preferences.dart';

/// Preferenze con i valori di default, create a tempo di esecuzione.
UserPreferences _defaults() => UserPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: Orientation.standard,
);

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  group('UserPreferences', () {
    test('conserva metodo, schema e orientazione', () {
      final yellowTop = _yellowTop();
      final preferences = UserPreferences(
        method: Method.oldPochmann,
        scheme: LetterScheme.speffz,
        orientation: yellowTop,
      );

      expect(preferences.method, same(Method.oldPochmann));
      expect(preferences.scheme, same(LetterScheme.speffz));
      expect(preferences.orientation, yellowTop);
    });

    test('due preferenze con gli stessi valori sono uguali', () {
      expect(_defaults(), _defaults());
      expect(_defaults().hashCode, _defaults().hashCode);
    });

    test("cambiando l'orientazione le preferenze sono diverse", () {
      final other = UserPreferences(
        method: Method.oldPochmann,
        scheme: LetterScheme.speffz,
        orientation: _yellowTop(),
      );

      expect(_defaults(), isNot(other));
    });

    test('toString nomina metodo, schema e orientazione', () {
      final text = _defaults().toString();

      expect(text, contains('Old Pochmann'));
      expect(text, contains('Speffz'));
      expect(text, contains(Orientation.standard.toString()));
    });
  });
}
