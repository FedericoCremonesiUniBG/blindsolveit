import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';

import '../fixtures/review_attempts.dart';
import '../fixtures/setup_moves_data_of.dart';

void main() {
  group('SolvesPackage', () {
    test('la sua categoria sono le solve', () {
      expect(SolvesPackage(const []).category, DataCategory.solves);
    });

    test("tiene le solve nell'ordine dato", () {
      final first = reviewSaved(id: 1, note: 'prima');
      final second = reviewSaved(id: 2, note: 'seconda');

      final package = SolvesPackage([first, second]);

      expect(package.solves, [first, second]);
    });

    test('copia la lista: cambiarla dopo non cambia il pacchetto', () {
      final solves = [reviewSaved()];

      final package = SolvesPackage(solves);
      solves.add(reviewSaved(id: 2));

      expect(package.solves, hasLength(1));
    });

    test('la lista delle solve non si può modificare', () {
      final package = SolvesPackage([reviewSaved()]);

      expect(
        () => package.solves.add(reviewSaved(id: 2)),
        throwsUnsupportedError,
      );
    });

    test('può non avere solve', () {
      expect(SolvesPackage(const []).solves, isEmpty);
    });

    test('accetta anche un Iterable', () {
      final package = SolvesPackage(
        Iterable<SavedAttempt>.generate(3, (index) => reviewSaved(id: index)),
      );

      expect(package.solves, hasLength(3));
    });
  });

  group('gli altri pacchetti', () {
    final preferences = UserPreferences(
      method: Method.oldPochmann,
      scheme: LetterScheme.speffz,
      orientation: Orientation.standard,
    );

    test('PreferencesPackage tiene le preferenze', () {
      final package = PreferencesPackage(preferences);

      expect(package.preferences, same(preferences));
      expect(package.category, DataCategory.preferences);
    });

    test('SetupMovesPackage tiene i dati', () {
      final data = setupMovesDataOf();

      final package = SetupMovesPackage(data);

      expect(package.data, same(data));
      expect(package.category, DataCategory.setupMoves);
    });

    test('AssociationsPackage tiene le associazioni', () {
      final associations = WordAssociations({LetterPair('W', 'F'): 'Wi-Fi'});

      final package = AssociationsPackage(associations);

      expect(package.associations, same(associations));
      expect(package.category, DataCategory.associations);
    });

    test('ogni pacchetto è un DataPackage', () {
      final packages = <DataPackage>[
        SolvesPackage(const []),
        PreferencesPackage(preferences),
        SetupMovesPackage(setupMovesDataOf()),
        AssociationsPackage(WordAssociations.empty),
      ];

      expect([
        for (final package in packages) package.category,
      ], DataCategory.values);
    });
  });
}
