import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';

void main() {
  group('DataCategory', () {
    test("le categorie sono quattro, nell'ordine della schermata", () {
      expect(DataCategory.values, [
        DataCategory.solves,
        DataCategory.preferences,
        DataCategory.setupMoves,
        DataCategory.associations,
      ]);
    });

    test('le chiavi sono quelle che stanno nel file', () {
      expect(
        [for (final category in DataCategory.values) category.key],
        ['solves', 'preferences', 'setup_moves', 'associations'],
      );
    });

    test('le chiavi sono tutte diverse', () {
      final keys = {for (final category in DataCategory.values) category.key};

      expect(keys, hasLength(DataCategory.values.length));
    });

    final replaces = {
      DataCategory.solves: false,
      DataCategory.preferences: true,
      DataCategory.setupMoves: true,
      DataCategory.associations: true,
    };
    for (final MapEntry(key: category, value: expected) in replaces.entries) {
      test('replacesData di ${category.key} è $expected', () {
        expect(category.replacesData, expected);
      });
    }

    for (final category in DataCategory.values) {
      test('withKey ritrova ${category.key}', () {
        expect(DataCategory.withKey(category.key), category);
      });
    }

    for (final key in ['sconosciuta', '', 'Solves']) {
      test('withKey dà null per "$key"', () {
        expect(DataCategory.withKey(key), isNull);
      });
    }
  });
}
