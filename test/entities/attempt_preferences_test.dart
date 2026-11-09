import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';

/// Preferenze con i valori di default. Create a tempo di esecuzione, così il
/// confronto tra due preferenze non dipende da costanti condivise.
AttemptPreferences _defaults() => AttemptPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: Orientation.standard,
);

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  group('AttemptPreferences', () {
    test('conserva metodo, schema e orientazione', () {
      final yellowTop = _yellowTop();
      final preferences = AttemptPreferences(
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
      final other = AttemptPreferences(
        method: Method.oldPochmann,
        scheme: LetterScheme.speffz,
        orientation: _yellowTop(),
      );

      expect(_defaults(), isNot(other));
    });

    test('cambiando il metodo le preferenze sono diverse', () {
      final otherMethod = Method(
        name: 'Altro',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      final other = AttemptPreferences(
        method: otherMethod,
        scheme: LetterScheme.speffz,
        orientation: Orientation.standard,
      );

      expect(_defaults(), isNot(other));
    });

    test('toString nomina il metodo e lo schema', () {
      final text = _defaults().toString();

      expect(text, contains('Old Pochmann'));
      expect(text, contains('Speffz'));
    });
  });
}
