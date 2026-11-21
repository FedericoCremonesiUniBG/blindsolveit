import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/database/sqflite_user_data_repository.dart';

import '../../fixtures/test_database.dart';

final _wf = LetterPair('W', 'F');
final _ef = LetterPair('E', 'F');

/// Due associazioni, WF e EF.
WordAssociations _two() => WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'});

/// Apre un database di prova e il deposito che lo usa.
Future<({Database database, SqfliteUserDataRepository repository})>
_open() async {
  final database = await openTestDatabase();
  return (database: database, repository: SqfliteUserDataRepository(database));
}

/// Le righe di `user_preferences` come mappa chiave-valore.
Future<Map<String, String>> _stored(Database database) async {
  final rows = await database.query('user_preferences');
  return {for (final row in rows) row['key'] as String: row['value'] as String};
}

void main() {
  group('associazioni salvate', () {
    test('senza associazioni salvate si leggono vuote', () async {
      final (:repository, database: _) = await _open();

      expect(await repository.loadWordAssociations(), WordAssociations.empty);
    });

    test('le associazioni salvate si rileggono', () async {
      final (:repository, database: _) = await _open();

      await repository.saveWordAssociations(_two());

      expect(await repository.loadWordAssociations(), _two());
    });

    test('stanno in una riga di user_preferences, come testo', () async {
      final (:repository, :database) = await _open();

      await repository.saveWordAssociations(_two());

      expect(await _stored(database), {
        'word_associations': 'EF: Elefante\nWF: Wi-Fi',
      });
    });

    test('salvare di nuovo sostituisce le associazioni', () async {
      final (:repository, :database) = await _open();
      await repository.saveWordAssociations(_two());

      await repository.saveWordAssociations(WordAssociations({_wf: 'Wifi'}));

      expect(
        await repository.loadWordAssociations(),
        WordAssociations({_wf: 'Wifi'}),
      );
      expect(await _stored(database), hasLength(1));
    });

    test('salvarne zero le toglie tutte', () async {
      final (:repository, database: _) = await _open();
      await repository.saveWordAssociations(_two());

      await repository.saveWordAssociations(WordAssociations.empty);

      expect(await repository.loadWordAssociations(), WordAssociations.empty);
    });

    test('restano dopo la chiusura e la riapertura', () async {
      final path = newTestDatabasePath();
      final first = SqfliteUserDataRepository(
        await openTestDatabase(path: path),
      );
      await first.saveWordAssociations(_two());
      await first.close();

      final second = SqfliteUserDataRepository(
        await openTestDatabase(path: path),
      );

      expect(await second.loadWordAssociations(), _two());
    });

    test('un dato salvato che non si legge lancia FormatException', () async {
      final (:repository, :database) = await _open();
      await database.insert('user_preferences', {
        'key': 'word_associations',
        'value': 'senza i due punti',
      });

      await expectLater(
        repository.loadWordAssociations(),
        throwsFormatException,
      );
    });

    test('tutte le 576 coppie si salvano e si rileggono', () async {
      final (:repository, database: _) = await _open();
      final all = WordAssociations({
        for (final pair in LetterPair.all) pair: 'parola $pair',
      });

      await repository.saveWordAssociations(all);

      expect(await repository.loadWordAssociations(), all);
    });
  });

  group('associazioni e preferenze sono categorie separate', () {
    test('salvare le associazioni non crea le preferenze', () async {
      final (:repository, database: _) = await _open();

      await repository.saveWordAssociations(_two());

      expect(await repository.loadPreferences(), isNull);
      expect(await repository.loadSetupMoves(), isNull);
    });

    test('salvare le preferenze lascia le associazioni', () async {
      final (:repository, :database) = await _open();
      await repository.saveWordAssociations(_two());

      await repository.savePreferences(
        UserPreferences(
          method: Method.oldPochmann,
          scheme: LetterScheme.speffz,
          orientation: Orientation.standard,
        ),
      );

      expect(await repository.loadWordAssociations(), _two());
      expect(await _stored(database), hasLength(4));
    });
  });
}
