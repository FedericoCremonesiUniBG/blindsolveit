import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

/// I dati di default con la setup move degli spigoli della lettera L uguale a
/// quella della lettera R.
SetupMovesData _changed() {
  return defaultSetupMovesData.replaced(
    const SetupMovesEntry.edgeSetup('L'),
    defaultSetupMovesData.algorithmOf(const SetupMovesEntry.edgeSetup('R'))!,
  );
}

void main() {
  group('SetupMovesPreference', () {
    test('parte dai dati di default', () {
      expect(SetupMovesPreference().current, defaultSetupMovesData);
    });

    test('con dei dati iniziali parte da quelli', () {
      final changed = _changed();

      expect(SetupMovesPreference(changed).current, same(changed));
    });

    test('replace mette in uso i dati nuovi', () {
      final preference = SetupMovesPreference();
      final changed = _changed();

      preference.replace(changed);

      expect(preference.current, same(changed));
      expect(preference.current, isNot(defaultSetupMovesData));
    });

    test("replace si può ripetere: vale l'ultimo", () {
      final preference = SetupMovesPreference();
      preference.replace(_changed());

      preference.replace(defaultSetupMovesData);

      expect(preference.current, defaultSetupMovesData);
    });

    test('due preferenze sono indipendenti', () {
      final first = SetupMovesPreference();
      final second = SetupMovesPreference();

      first.replace(_changed());

      expect(second.current, defaultSetupMovesData);
    });
  });
}
