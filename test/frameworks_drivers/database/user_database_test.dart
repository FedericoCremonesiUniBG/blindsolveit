import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/frameworks_drivers/database/user_database.dart';

import '../../fixtures/test_database.dart';

/// Una riga della tabella dei tentativi con tutti i campi valorizzati. I testi
/// sono di prova: il formato vero di metodo, schema e orientamento lo fissa la
/// card #64. Con [changes] si cambiano o si annullano alcuni campi.
Map<String, Object?> _attemptRow([Map<String, Object?> changes = const {}]) => {
  'saved_at': 1000,
  'scramble': "R U R' U'",
  'method': 'prova',
  'letter_scheme': 'prova',
  'orientation': 'prova',
  'memo_started_at': 10,
  'execution_started_at': 20,
  'ended_at': 30,
  'outcome': 'success',
  ...changes,
};

/// Una riga della tabella delle mosse di un tentativo.
Map<String, Object?> _moveRow(
  int attemptId,
  int position,
  String move,
  int timestamp,
) => {
  'attempt_id': attemptId,
  'position': position,
  'move': move,
  'timestamp': timestamp,
};

void main() {
  group('schema', () {
    test('un database nuovo è alla versione 2', () async {
      final database = await openTestDatabase();

      expect(await database.getVersion(), 2);
      expect(UserDatabase.version, 2);
    });

    test('le tabelle sono i tentativi e le loro mosse', () async {
      final database = await openTestDatabase();

      final tables = await database.rawQuery(
        "SELECT name FROM sqlite_master WHERE type = 'table' "
        "AND name NOT LIKE 'sqlite_%' ORDER BY name",
      );

      expect(tables.map((row) => row['name']), ['attempt_moves', 'attempts']);
    });

    test('le chiavi esterne sono attive', () async {
      final database = await openTestDatabase();

      expect(await database.rawQuery('PRAGMA foreign_keys'), [
        {'foreign_keys': 1},
      ]);
    });

    test('i tentativi hanno id crescenti da 1', () async {
      final database = await openTestDatabase();

      final first = await database.insert('attempts', _attemptRow());
      final second = await database.insert('attempts', _attemptRow());

      expect([first, second], [1, 2]);
    });

    test('l\'id di un tentativo cancellato non si riusa', () async {
      final database = await openTestDatabase();
      final first = await database.insert('attempts', _attemptRow());

      await database.delete('attempts', where: 'id = ?', whereArgs: [first]);
      final second = await database.insert('attempts', _attemptRow());

      expect(second, 2);
    });

    test(
      'un tentativo senza mosse non ha l\'inizio dell\'esecuzione',
      () async {
        final database = await openTestDatabase();

        await database.insert(
          'attempts',
          _attemptRow({'execution_started_at': null}),
        );

        expect(
          await database.query('attempts', columns: ['execution_started_at']),
          [
            {'execution_started_at': null},
          ],
        );
      },
    );

    test('gli altri campi del tentativo sono obbligatori', () async {
      final database = await openTestDatabase();
      const mandatory = [
        'saved_at',
        'scramble',
        'method',
        'letter_scheme',
        'orientation',
        'memo_started_at',
        'ended_at',
        'outcome',
      ];

      for (final column in mandatory) {
        await expectLater(
          database.insert('attempts', _attemptRow({column: null})),
          throwsA(isA<DatabaseException>()),
          reason: column,
        );
      }

      expect(await database.query('attempts'), isEmpty);
    });

    test('un tentativo nuovo ha la nota vuota e nessuna causa', () async {
      final database = await openTestDatabase();

      await database.insert('attempts', _attemptRow());

      final rows = await database.query(
        'attempts',
        columns: ['note', 'user_cause'],
      );
      expect(rows, [
        {'note': '', 'user_cause': null},
      ]);
    });

    test('la nota è obbligatoria, la causa dell\'utente no', () async {
      final database = await openTestDatabase();

      await expectLater(
        database.insert('attempts', _attemptRow({'note': null})),
        throwsA(isA<DatabaseException>()),
      );
      await database.insert(
        'attempts',
        _attemptRow({'note': 'Setup sbagliato', 'user_cause': 'wrongSetup'}),
      );
      await database.insert('attempts', _attemptRow({'user_cause': null}));

      expect(await database.query('attempts', columns: ['user_cause']), [
        {'user_cause': 'wrongSetup'},
        {'user_cause': null},
      ]);
    });

    test('i tre esiti si salvano con il nome di Outcome', () async {
      final database = await openTestDatabase();

      for (final outcome in Outcome.values) {
        await database.insert(
          'attempts',
          _attemptRow({'outcome': outcome.name}),
        );
      }

      final rows = await database.query(
        'attempts',
        columns: ['outcome'],
        orderBy: 'id',
      );
      expect(rows.map((row) => row['outcome']), ['success', 'plusTwo', 'dnf']);
    });

    test('un esito sconosciuto non si salva', () async {
      final database = await openTestDatabase();

      await expectLater(
        database.insert('attempts', _attemptRow({'outcome': 'pareggio'})),
        throwsA(isA<DatabaseException>()),
      );

      expect(await database.query('attempts'), isEmpty);
    });

    test('una mossa di un tentativo che non esiste non si salva', () async {
      final database = await openTestDatabase();

      await expectLater(
        database.insert('attempt_moves', _moveRow(99, 0, 'R', 5)),
        throwsA(isA<DatabaseException>()),
      );

      expect(await database.query('attempt_moves'), isEmpty);
    });

    test('le mosse si leggono in ordine di posizione', () async {
      final database = await openTestDatabase();
      final id = await database.insert('attempts', _attemptRow());

      await database.insert('attempt_moves', _moveRow(id, 2, "F'", 300));
      await database.insert('attempt_moves', _moveRow(id, 0, 'R', 100));
      await database.insert('attempt_moves', _moveRow(id, 1, 'U', 200));

      final rows = await database.query(
        'attempt_moves',
        columns: ['position', 'move', 'timestamp'],
        where: 'attempt_id = ?',
        whereArgs: [id],
        orderBy: 'position',
      );
      expect(rows, [
        {'position': 0, 'move': 'R', 'timestamp': 100},
        {'position': 1, 'move': 'U', 'timestamp': 200},
        {'position': 2, 'move': "F'", 'timestamp': 300},
      ]);
    });

    test(
      'la stessa posizione non si salva due volte nello stesso tentativo',
      () async {
        final database = await openTestDatabase();
        final id = await database.insert('attempts', _attemptRow());
        await database.insert('attempt_moves', _moveRow(id, 0, 'R', 100));

        await expectLater(
          database.insert('attempt_moves', _moveRow(id, 0, 'U', 200)),
          throwsA(isA<DatabaseException>()),
        );

        expect(await database.query('attempt_moves'), hasLength(1));
      },
    );

    test('la stessa posizione si salva in tentativi diversi', () async {
      final database = await openTestDatabase();
      final first = await database.insert('attempts', _attemptRow());
      final second = await database.insert('attempts', _attemptRow());

      await database.insert('attempt_moves', _moveRow(first, 0, 'R', 100));
      await database.insert('attempt_moves', _moveRow(second, 0, 'R', 100));

      expect(await database.query('attempt_moves'), hasLength(2));
    });

    test('cancellare un tentativo cancella le sue mosse', () async {
      final database = await openTestDatabase();
      final first = await database.insert('attempts', _attemptRow());
      final second = await database.insert('attempts', _attemptRow());
      await database.insert('attempt_moves', _moveRow(first, 0, 'R', 100));
      await database.insert('attempt_moves', _moveRow(first, 1, 'U', 200));
      await database.insert('attempt_moves', _moveRow(second, 0, 'F', 100));

      await database.delete('attempts', where: 'id = ?', whereArgs: [first]);

      expect(
        await database.query(
          'attempt_moves',
          columns: ['attempt_id', 'position'],
        ),
        [
          {'attempt_id': second, 'position': 0},
        ],
      );
    });
  });

  group('database su file', () {
    test('i dati restano dopo la chiusura e la riapertura', () async {
      final path = newTestDatabasePath();
      final first = await openTestDatabase(path: path);
      await first.insert('attempts', _attemptRow());
      await first.close();

      final second = await openTestDatabase(path: path);

      expect(await second.getVersion(), UserDatabase.version);
      expect(await second.query('attempts', columns: ['id', 'scramble']), [
        {'id': 1, 'scramble': "R U R' U'"},
      ]);
    });
  });

  group('migrazioni', () {
    test('un database nuovo esegue tutti i passi in ordine', () async {
      final ran = <int>[];

      final database = await openTestDatabase(
        migrations: [
          (db) async {
            ran.add(1);
          },
          (db) async {
            ran.add(2);
          },
          (db) async {
            ran.add(3);
          },
        ],
      );

      expect(ran, [1, 2, 3]);
      expect(await database.getVersion(), 3);
    });

    test(
      'con un passo in più si esegue solo il nuovo e i dati restano',
      () async {
        final path = newTestDatabasePath();
        final first = await openTestDatabase(
          path: path,
          migrations: [
            (db) => db.execute(
              'CREATE TABLE notes (id INTEGER PRIMARY KEY, text TEXT)',
            ),
          ],
        );
        await first.insert('notes', {'text': 'ciao'});
        await first.close();
        final ran = <String>[];

        final second = await openTestDatabase(
          path: path,
          migrations: [
            (db) async {
              ran.add('uno');
            },
            (db) async {
              ran.add('due');
              await db.execute('ALTER TABLE notes ADD COLUMN extra TEXT');
            },
          ],
        );

        expect(ran, ['due']);
        expect(await second.getVersion(), 2);
        expect(await second.query('notes'), [
          {'id': 1, 'text': 'ciao', 'extra': null},
        ]);
      },
    );

    test('un database della versione 1 passa alla 2 con i suoi dati', () async {
      final path = newTestDatabasePath();
      // Il database com'era sul telefono prima delle note: solo il primo passo.
      final old = await openTestDatabase(
        path: path,
        migrations: [UserDatabase.defaultMigrations.first],
      );
      final row = _attemptRow({'outcome': 'dnf'});
      final id = await old.insert('attempts', row);
      await old.insert('attempt_moves', _moveRow(id, 0, 'R', 1500));
      await old.close();

      final upgraded = await openTestDatabase(path: path);

      expect(await upgraded.getVersion(), 2);
      expect(await upgraded.query('attempts'), [
        {...row, 'id': id, 'note': '', 'user_cause': null},
      ]);
      expect(await upgraded.query('attempt_moves'), [
        _moveRow(id, 0, 'R', 1500),
      ]);
    });

    test('con gli stessi passi non se ne esegue nessuno', () async {
      final path = newTestDatabasePath();
      final first = await openTestDatabase(
        path: path,
        migrations: [(db) async {}],
      );
      await first.close();
      final ran = <int>[];

      await openTestDatabase(
        path: path,
        migrations: [
          (db) async {
            ran.add(1);
          },
        ],
      );

      expect(ran, isEmpty);
    });

    test('i passi trovano le chiavi esterne già attive', () async {
      Object? seen;

      await openTestDatabase(
        migrations: [
          (db) async {
            seen = await db.rawQuery('PRAGMA foreign_keys');
          },
        ],
      );

      expect(seen, [
        {'foreign_keys': 1},
      ]);
    });

    test('senza passi il database non si apre', () async {
      await expectLater(
        UserDatabase.open(
          testDatabaseFactory(),
          inMemoryDatabasePath,
          migrations: [],
        ),
        throwsArgumentError,
      );
    });
  });
}
