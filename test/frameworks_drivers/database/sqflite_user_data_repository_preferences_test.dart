import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/frameworks_drivers/database/sqflite_user_data_repository.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

import '../../fixtures/move_text.dart';
import '../../fixtures/test_database.dart';

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// Le preferenze salvate con Old Pochmann, Speffz e l'[orientation].
UserPreferences _preferences([Orientation? orientation]) => UserPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: orientation ?? Orientation.standard,
);

/// I dati di default con un altro setup per la lettera K degli spigoli.
SetupMovesData _custom() => defaultSetupMovesData.replaced(
  const SetupMovesEntry.edgeSetup('K'),
  SetupAlgorithm.parse('L2 D'),
);

/// Un tentativo con una sola mossa, con le setup moves [setupMoves].
Attempt _attempt({SetupMovesData? setupMoves}) => Attempt(
  scramble: readMoves("R U' F2"),
  preferences: AttemptPreferences(
    method: Method.oldPochmann,
    scheme: LetterScheme.speffz,
    orientation: Orientation.standard,
    setupMoves: setupMoves,
  ),
  moves: [TimedMove(readMoves('U').single, 2000)],
  memoStartedAt: 1300,
  executionStartedAt: 2000,
  endedAt: 3000,
);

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
  group('preferenze salvate', () {
    test('senza preferenze salvate si legge null', () async {
      final (:repository, database: _) = await _open();

      expect(await repository.loadPreferences(), isNull);
    });

    test('le preferenze salvate si rileggono', () async {
      final (:repository, database: _) = await _open();

      await repository.savePreferences(_preferences(_yellowTop()));

      expect(await repository.loadPreferences(), _preferences(_yellowTop()));
    });

    test('una riga per chiave, con i testi di AttemptCodec', () async {
      final (:repository, :database) = await _open();

      await repository.savePreferences(_preferences(_yellowTop()));

      expect(await _stored(database), {
        'method': 'old_pochmann',
        'letter_scheme': 'speffz',
        'orientation': 'D-F',
      });
    });

    test('salvare di nuovo sostituisce le preferenze', () async {
      final (:repository, :database) = await _open();
      await repository.savePreferences(_preferences(_yellowTop()));

      await repository.savePreferences(_preferences());

      expect(await repository.loadPreferences(), _preferences());
      expect((await _stored(database))['orientation'], 'U-F');
      expect(await _stored(database), hasLength(3));
    });

    test('restano dopo la chiusura e la riapertura', () async {
      final path = newTestDatabasePath();
      final first = SqfliteUserDataRepository(
        await openTestDatabase(path: path),
      );
      await first.savePreferences(_preferences(_yellowTop()));
      await first.close();

      final second = SqfliteUserDataRepository(
        await openTestDatabase(path: path),
      );

      expect(await second.loadPreferences(), _preferences(_yellowTop()));
    });

    test('un dato che manca vale il suo valore di default', () async {
      final (:repository, :database) = await _open();
      await database.insert('user_preferences', {
        'key': 'orientation',
        'value': 'D-F',
      });

      expect(await repository.loadPreferences(), _preferences(_yellowTop()));
    });

    test('un dato salvato che non si legge lancia FormatException', () async {
      final (:repository, :database) = await _open();
      await database.insert('user_preferences', {
        'key': 'method',
        'value': 'sconosciuto',
      });

      await expectLater(repository.loadPreferences(), throwsFormatException);
    });

    test('un metodo che il formato non conosce non si salva', () async {
      final (:repository, :database) = await _open();
      final other = Method(
        name: 'Altro',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );

      await expectLater(
        repository.savePreferences(
          UserPreferences(
            method: other,
            scheme: LetterScheme.speffz,
            orientation: Orientation.standard,
          ),
        ),
        throwsArgumentError,
      );

      expect(await _stored(database), isEmpty);
    });

    test('le preferenze non toccano le setup moves salvate', () async {
      final (:repository, database: _) = await _open();
      await repository.saveSetupMoves(_custom());

      await repository.savePreferences(_preferences(_yellowTop()));

      expect(await repository.loadSetupMoves(), _custom());
    });
  });

  group('setup moves salvate', () {
    test('senza dati salvati si legge null', () async {
      final (:repository, database: _) = await _open();

      expect(await repository.loadSetupMoves(), isNull);
    });

    test('i dati salvati si rileggono uguali', () async {
      final (:repository, database: _) = await _open();

      await repository.saveSetupMoves(_custom());

      expect(await repository.loadSetupMoves(), _custom());
    });

    test('si scrive una sola riga, con il testo di SetupMovesCodec', () async {
      final (:repository, :database) = await _open();

      await repository.saveSetupMoves(_custom());

      final stored = await _stored(database);
      expect(stored.keys, ['setup_moves']);
      expect(stored['setup_moves'], contains('edge_setup K: L2 D'));
    });

    test('salvare di nuovo sostituisce i dati', () async {
      final (:repository, :database) = await _open();
      await repository.saveSetupMoves(_custom());

      await repository.saveSetupMoves(defaultSetupMovesData);

      expect(await repository.loadSetupMoves(), defaultSetupMovesData);
      expect(await _stored(database), hasLength(1));
    });

    test('restano dopo la chiusura e la riapertura', () async {
      final path = newTestDatabasePath();
      final first = SqfliteUserDataRepository(
        await openTestDatabase(path: path),
      );
      await first.saveSetupMoves(_custom());
      await first.close();

      final second = SqfliteUserDataRepository(
        await openTestDatabase(path: path),
      );

      expect(await second.loadSetupMoves(), _custom());
    });

    test('un testo che non si legge lancia FormatException', () async {
      final (:repository, :database) = await _open();
      await database.insert('user_preferences', {
        'key': 'setup_moves',
        'value': 'non sono setup moves',
      });

      await expectLater(repository.loadSetupMoves(), throwsFormatException);
    });

    test('le setup moves non toccano le preferenze salvate', () async {
      final (:repository, database: _) = await _open();
      await repository.savePreferences(_preferences(_yellowTop()));

      await repository.saveSetupMoves(_custom());

      expect(await repository.loadPreferences(), _preferences(_yellowTop()));
    });
  });

  group('setup moves nella copia del tentativo', () {
    test('un tentativo con le setup moves le ritrova uguali', () async {
      final (:repository, database: _) = await _open();

      final id = await repository.saveAttempt(
        _attempt(setupMoves: _custom()),
        Outcome.success,
      );

      final saved = (await repository.loadAttempt(id))!;
      expect(saved.attempt.preferences.setupMoves, _custom());
      expect(
        saved.attempt.preferences,
        _attempt(setupMoves: _custom()).preferences,
      );
    });

    test('un tentativo senza setup moves ha la colonna vuota', () async {
      final (:repository, :database) = await _open();

      final id = await repository.saveAttempt(_attempt(), Outcome.success);

      expect(await database.query('attempts', columns: ['setup_moves']), [
        {'setup_moves': null},
      ]);
      final saved = (await repository.loadAttempt(id))!;
      expect(saved.attempt.preferences.setupMoves, isNull);
    });

    test('la colonna ha il testo di SetupMovesCodec', () async {
      final (:repository, :database) = await _open();

      await repository.saveAttempt(
        _attempt(setupMoves: _custom()),
        Outcome.success,
      );

      final rows = await database.query('attempts', columns: ['setup_moves']);
      expect(rows.single['setup_moves'], contains('edge_setup K: L2 D'));
    });

    test('salvare poi le setup moves non cambia il tentativo', () async {
      final (:repository, database: _) = await _open();
      final id = await repository.saveAttempt(
        _attempt(setupMoves: defaultSetupMovesData),
        Outcome.success,
      );

      await repository.saveSetupMoves(_custom());

      final saved = (await repository.loadAttempt(id))!;
      expect(saved.attempt.preferences.setupMoves, defaultSetupMovesData);
    });

    test('una colonna che non si legge lancia FormatException', () async {
      final (:repository, :database) = await _open();
      final id = await repository.saveAttempt(
        _attempt(setupMoves: _custom()),
        Outcome.success,
      );
      await database.update('attempts', {'setup_moves': 'rovinato'});

      await expectLater(repository.loadAttempt(id), throwsFormatException);
    });

    test('lo storico non legge le setup moves', () async {
      final (:repository, :database) = await _open();
      await repository.saveAttempt(
        _attempt(setupMoves: _custom()),
        Outcome.success,
      );
      await database.update('attempts', {'setup_moves': 'rovinato'});

      expect(await repository.loadSummaries(), hasLength(1));
    });
  });
}
