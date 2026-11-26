import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/database/sqflite_user_data_repository.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

import '../../fixtures/move_text.dart';
import '../../fixtures/test_database.dart';

/// L'istante di salvataggio dei test, quando l'orologio è fisso: 12/11/2026
/// alle 10:00 UTC.
final _fixedNow = DateTime.utc(2026, 11, 12, 10);

/// Le preferenze di un tentativo: Old Pochmann, Speffz e l'[orientation].
AttemptPreferences _preferences([
  Orientation orientation = Orientation.standard,
]) => AttemptPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: orientation,
);

/// Le mosse di [notation], la prima all'istante [from] e le altre a 100 ms
/// l'una dall'altra.
List<TimedMove> _timed(String notation, int from) {
  var timestamp = from;
  final moves = <TimedMove>[];
  for (final move in readMoves(notation)) {
    moves.add(TimedMove(move, timestamp));
    timestamp += 100;
  }
  return moves;
}

/// Un tentativo con lo scramble `R U' F2`, memo da 1300, mosse `U R` da 2000 e
/// fine a 5000, salvo i valori dati.
Attempt _attempt({
  List<TimedMove>? moves,
  int memoStartedAt = 1300,
  int? executionStartedAt = 2000,
  int endedAt = 5000,
  AttemptPreferences? preferences,
}) => Attempt(
  scramble: readMoves("R U' F2"),
  preferences: preferences ?? _preferences(),
  moves: moves ?? _timed('U R', 2000),
  memoStartedAt: memoStartedAt,
  executionStartedAt: executionStartedAt,
  endedAt: endedAt,
);

/// Un tentativo senza nessuna mossa dopo lo scramble.
Attempt _attemptWithoutMoves() =>
    _attempt(moves: const [], executionStartedAt: null);

/// Apre un database di prova e il deposito che lo usa, con l'orologio che dà
/// [now] (senza, l'istante fisso [_fixedNow]).
Future<({Database database, SqfliteUserDataRepository repository})> _open({
  DateTime Function()? now,
}) async {
  final database = await openTestDatabase();
  final repository = SqfliteUserDataRepository(
    database,
    now: now ?? () => _fixedNow,
  );
  return (database: database, repository: repository);
}

/// Apre un database di prova e dà solo il deposito che lo usa, per i test che
/// non guardano le tabelle.
Future<SqfliteUserDataRepository> _openRepository() async =>
    (await _open()).repository;

/// Quante righe ha la [table].
Future<int?> _count(Database database, String table) async {
  final rows = await database.rawQuery('SELECT COUNT(*) FROM $table');
  return Sqflite.firstIntValue(rows);
}

void main() {
  group('SqfliteUserDataRepository', () {
    test('è aperto finché non si chiude', () async {
      final repository = SqfliteUserDataRepository(await openTestDatabase());

      expect(repository.isOpen, isTrue);
    });

    test('close chiude il database', () async {
      final database = await openTestDatabase();
      final repository = SqfliteUserDataRepository(database);

      await repository.close();

      expect(repository.isOpen, isFalse);
      expect(database.isOpen, isFalse);
    });

    test('si può chiudere più volte', () async {
      final repository = SqfliteUserDataRepository(await openTestDatabase());

      await repository.close();
      await repository.close();

      expect(repository.isOpen, isFalse);
    });

    test('realizza l\'interfaccia dei casi d\'uso', () async {
      final repository = SqfliteUserDataRepository(await openTestDatabase());

      expect(repository, isA<IUserDataRepository>());
    });
  });

  group('salvataggio dei tentativi', () {
    test('i primi due tentativi hanno gli id 1 e 2', () async {
      final (:database, :repository) = await _open();

      final first = await repository.saveAttempt(_attempt(), Outcome.success);
      final second = await repository.saveAttempt(_attempt(), Outcome.success);

      expect([first, second], [1, 2]);
      expect(await _count(database, 'attempts'), 2);
    });

    test('scrive in una riga scramble, preferenze e istanti', () async {
      final (:database, :repository) = await _open();

      final id = await repository.saveAttempt(_attempt(), Outcome.success);

      expect(await database.query('attempts'), [
        {
          'id': id,
          'saved_at': _fixedNow.millisecondsSinceEpoch,
          'scramble': "R U' F2",
          'method': 'old_pochmann',
          'letter_scheme': 'speffz',
          'orientation': 'U-F',
          'memo_started_at': 1300,
          'execution_started_at': 2000,
          'ended_at': 5000,
          'outcome': 'success',
          'note': '',
          'user_cause': null,
          'setup_moves': null,
        },
      ]);
    });

    test("scrive l'orientazione scelta dall'utente", () async {
      final (:database, :repository) = await _open();
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );

      await repository.saveAttempt(
        _attempt(preferences: _preferences(yellowTop)),
        Outcome.success,
      );

      final rows = await database.query('attempts');
      expect(rows.single['orientation'], 'D-F');
    });

    test('scrive ogni mossa con il suo istante, in ordine', () async {
      final (:database, :repository) = await _open();

      final id = await repository.saveAttempt(
        _attempt(moves: _timed("U R' F2", 2000)),
        Outcome.dnf,
      );

      expect(await database.query('attempt_moves', orderBy: 'position'), [
        {'attempt_id': id, 'position': 0, 'move': 'U', 'timestamp': 2000},
        {'attempt_id': id, 'position': 1, 'move': "R'", 'timestamp': 2100},
        {'attempt_id': id, 'position': 2, 'move': 'F2', 'timestamp': 2200},
      ]);
    });

    test('un tentativo senza mosse non ha righe di mosse né inizio', () async {
      final (:database, :repository) = await _open();

      await repository.saveAttempt(_attemptWithoutMoves(), Outcome.dnf);

      final rows = await database.query('attempts');
      expect(rows.single['execution_started_at'], isNull);
      expect(await _count(database, 'attempt_moves'), 0);
    });

    test("scrive l'esito dato, senza ricalcolarlo", () async {
      final (:database, :repository) = await _open();
      // Dopo lo scramble e le mosse `U R` il cubo non è risolto: l'esito vero
      // sarebbe DNF, ma il deposito scrive quello che riceve.
      final attempt = _attempt();

      for (final outcome in Outcome.values) {
        await repository.saveAttempt(attempt, outcome);
      }

      final rows = await database.query('attempts', orderBy: 'id');
      expect(rows.map((row) => row['outcome']), ['success', 'plusTwo', 'dnf']);
    });

    test("l'istante è quello dell'orologio a ogni salvataggio", () async {
      var current = _fixedNow;
      final (:database, :repository) = await _open(now: () => current);

      await repository.saveAttempt(_attempt(), Outcome.success);
      current = current.add(const Duration(minutes: 5));
      await repository.saveAttempt(_attempt(), Outcome.success);

      final rows = await database.query('attempts', orderBy: 'id');
      expect(rows.map((row) => row['saved_at']), [
        _fixedNow.millisecondsSinceEpoch,
        _fixedNow.add(const Duration(minutes: 5)).millisecondsSinceEpoch,
      ]);
    });

    test("senza un orologio dato l'istante è quello del telefono", () async {
      final database = await openTestDatabase();
      final repository = SqfliteUserDataRepository(database);

      final before = DateTime.now().millisecondsSinceEpoch;
      await repository.saveAttempt(_attempt(), Outcome.success);
      final after = DateTime.now().millisecondsSinceEpoch;

      final rows = await database.query('attempts');
      expect(rows.single['saved_at'], inInclusiveRange(before, after));
    });

    test('ogni tentativo tiene le proprie mosse, da 0', () async {
      final (:database, :repository) = await _open();

      final first = await repository.saveAttempt(
        _attempt(moves: _timed('U R', 2000)),
        Outcome.success,
      );
      final second = await repository.saveAttempt(
        _attempt(moves: _timed('F', 2500), executionStartedAt: 2500),
        Outcome.success,
      );

      final rows = await database.query(
        'attempt_moves',
        orderBy: 'attempt_id, position',
      );
      expect(rows, [
        {'attempt_id': first, 'position': 0, 'move': 'U', 'timestamp': 2000},
        {'attempt_id': first, 'position': 1, 'move': 'R', 'timestamp': 2100},
        {'attempt_id': second, 'position': 0, 'move': 'F', 'timestamp': 2500},
      ]);
    });

    test('un metodo che il formato non conosce non salva niente', () async {
      final (:database, :repository) = await _open();
      final other = Method(
        name: 'Altro',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      final attempt = _attempt(
        preferences: AttemptPreferences(
          method: other,
          scheme: LetterScheme.speffz,
          orientation: Orientation.standard,
        ),
      );

      await expectLater(
        repository.saveAttempt(attempt, Outcome.success),
        throwsArgumentError,
      );

      expect(await _count(database, 'attempts'), 0);
      expect(await _count(database, 'attempt_moves'), 0);
    });

    test('dopo la chiusura non si può salvare', () async {
      final repository = await _openRepository();
      await repository.close();

      await expectLater(
        repository.saveAttempt(_attempt(), Outcome.success),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('lettura dei tentativi', () {
    test('un id che non esiste dà null', () async {
      final repository = await _openRepository();
      await repository.saveAttempt(_attempt(), Outcome.success);

      expect(await repository.loadAttempt(99), isNull);
    });

    test("ritrova l'id, l'istante di salvataggio e l'esito", () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.plusTwo);

      final saved = await repository.loadAttempt(id);

      expect(saved!.id, id);
      expect(saved.savedAt, _fixedNow);
      expect(saved.savedAt.isUtc, isTrue);
      expect(saved.outcome, Outcome.plusTwo);
    });

    test('ritrova lo scramble, le preferenze e gli istanti', () async {
      final repository = await _openRepository();
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      final id = await repository.saveAttempt(
        _attempt(preferences: _preferences(yellowTop)),
        Outcome.success,
      );

      final attempt = (await repository.loadAttempt(id))!.attempt;

      expect(attempt.scramble, readMoves("R U' F2"));
      expect(attempt.preferences.method, same(Method.oldPochmann));
      expect(attempt.preferences.scheme, same(LetterScheme.speffz));
      expect(attempt.preferences.orientation, yellowTop);
      expect(attempt.memoStartedAt, 1300);
      expect(attempt.executionStartedAt, 2000);
      expect(attempt.endedAt, 5000);
    });

    test('ritrova le mosse con il loro istante, nell\'ordine', () async {
      final repository = await _openRepository();
      final original = _attempt(moves: _timed("U R' F2 D", 2000));
      final id = await repository.saveAttempt(original, Outcome.dnf);

      final attempt = (await repository.loadAttempt(id))!.attempt;

      expect(attempt.moves, original.moves);
      expect(attempt.finalState, original.finalState);
      expect(attempt.memoTime, original.memoTime);
      expect(attempt.executionTime, original.executionTime);
      expect(attempt.totalTime, original.totalTime);
    });

    test('ritrova un tentativo senza mosse', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(
        _attemptWithoutMoves(),
        Outcome.dnf,
      );

      final attempt = (await repository.loadAttempt(id))!.attempt;

      expect(attempt.moves, isEmpty);
      expect(attempt.executionStartedAt, isNull);
      expect(attempt.executionTime, Duration.zero);
      expect(attempt.memoTime, const Duration(milliseconds: 3700));
    });

    test('ritrova ognuna delle 24 orientazioni', () async {
      final repository = await _openRepository();

      for (final orientation in Orientation.all) {
        final id = await repository.saveAttempt(
          _attempt(preferences: _preferences(orientation)),
          Outcome.success,
        );

        final attempt = (await repository.loadAttempt(id))!.attempt;

        expect(attempt.preferences.orientation, orientation);
      }
    });

    test('ritrova una solve lunga, con istanti oltre i 32 bit', () async {
      final repository = await _openRepository();
      const start = 5000000000;
      final all = [
        for (final face in Face.values)
          for (final turn in Turn.values) Move(face, turn),
      ];
      final moves = [
        for (var i = 0; i < 300; i++) TimedMove(all[i % 18], start + i * 37),
      ];
      final original = _attempt(
        moves: moves,
        memoStartedAt: start - 1000,
        executionStartedAt: start,
        endedAt: start + 300 * 37,
      );
      final id = await repository.saveAttempt(original, Outcome.dnf);

      final attempt = (await repository.loadAttempt(id))!.attempt;

      expect(attempt.moves, moves);
      expect(attempt.memoStartedAt, start - 1000);
      expect(attempt.endedAt, start + 300 * 37);
    });

    test('più tentativi si ritrovano ognuno con i propri dati', () async {
      final repository = await _openRepository();
      final first = await repository.saveAttempt(
        _attempt(moves: _timed('U R', 2000)),
        Outcome.success,
      );
      final second = await repository.saveAttempt(
        _attempt(moves: _timed('F', 2500), executionStartedAt: 2500),
        Outcome.dnf,
      );

      final loadedFirst = (await repository.loadAttempt(first))!;
      final loadedSecond = (await repository.loadAttempt(second))!;

      expect(loadedFirst.attempt.moves, _timed('U R', 2000));
      expect(loadedFirst.outcome, Outcome.success);
      expect(loadedSecond.attempt.moves, _timed('F', 2500));
      expect(loadedSecond.outcome, Outcome.dnf);
    });

    test('un metodo sconosciuto nel database non si legge', () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.success);
      await database.update('attempts', {'method': 'altro'});

      await expectLater(repository.loadAttempt(id), throwsFormatException);
    });

    test("un'orientazione non valida nel database non si legge", () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.success);
      await database.update('attempts', {'orientation': 'U-D'});

      await expectLater(repository.loadAttempt(id), throwsFormatException);
    });

    test('dopo la chiusura non si può leggere', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.success);
      await repository.close();

      await expectLater(
        repository.loadAttempt(id),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('riepiloghi dei tentativi', () {
    test('senza tentativi l\'elenco è vuoto', () async {
      final repository = await _openRepository();

      expect(await repository.loadSummaries(), isEmpty);
    });

    test('dà id, istante, esito, tempi e nota di un tentativo', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.plusTwo);

      final summaries = await repository.loadSummaries();

      expect(summaries, [
        AttemptSummary(
          id: id,
          savedAt: _fixedNow,
          result: const AttemptResult(
            outcome: Outcome.plusTwo,
            memoTime: Duration(milliseconds: 700),
            executionTime: Duration(milliseconds: 3000),
            totalTime: Duration(milliseconds: 3700),
          ),
        ),
      ]);
      expect(summaries.single.savedAt.isUtc, isTrue);
    });

    test('senza mosse la memo dura fino alla fine', () async {
      final repository = await _openRepository();
      await repository.saveAttempt(_attemptWithoutMoves(), Outcome.dnf);

      final result = (await repository.loadSummaries()).single.result;

      expect(result.memoTime, const Duration(milliseconds: 3700));
      expect(result.executionTime, Duration.zero);
      expect(result.totalTime, const Duration(milliseconds: 3700));
    });

    test('vanno dal più recente al più vecchio', () async {
      final times = [
        DateTime.utc(2026, 11, 12, 10),
        DateTime.utc(2026, 11, 14, 9),
        DateTime.utc(2026, 11, 13, 18),
      ];
      var calls = 0;
      final repository = (await _open(now: () => times[calls++])).repository;
      final first = await repository.saveAttempt(_attempt(), Outcome.success);
      final second = await repository.saveAttempt(_attempt(), Outcome.dnf);
      final third = await repository.saveAttempt(_attempt(), Outcome.plusTwo);

      final summaries = await repository.loadSummaries();

      expect(
        [for (final summary in summaries) summary.id],
        [second, third, first],
      );
    });

    test('con lo stesso istante vince l\'id più alto', () async {
      final repository = await _openRepository();
      final first = await repository.saveAttempt(_attempt(), Outcome.success);
      final second = await repository.saveAttempt(_attempt(), Outcome.success);
      final third = await repository.saveAttempt(_attempt(), Outcome.success);

      final summaries = await repository.loadSummaries();

      expect(
        [for (final summary in summaries) summary.id],
        [third, second, first],
      );
    });

    test('è uguale al riepilogo del tentativo ritrovato per id', () async {
      final repository = await _openRepository();
      final ids = [
        await repository.saveAttempt(_attempt(), Outcome.success),
        await repository.saveAttempt(_attemptWithoutMoves(), Outcome.dnf),
        await repository.saveAttempt(
          _attempt(moves: _timed('U R F', 2000), endedAt: 9000),
          Outcome.plusTwo,
        ),
      ];
      await repository.saveNote(
        ids[1],
        note: 'Nota',
        causes: {ErrorCause.memo, ErrorCause.recall},
      );

      final summaries = {
        for (final summary in await repository.loadSummaries())
          summary.id: summary,
      };

      for (final id in ids) {
        final saved = await repository.loadAttempt(id);
        expect(summaries[id], saved!.summary, reason: '#$id');
      }
    });

    test('i tempi si ricavano dai tre istanti, senza le mosse', () async {
      final (:database, :repository) = await _open();
      await repository.saveAttempt(
        _attempt(moves: _timed('U R F D L B U R', 2000)),
        Outcome.success,
      );
      await database.delete('attempt_moves');

      final summaries = await repository.loadSummaries();

      expect(summaries, hasLength(1));
      expect(summaries.single.result.executionTime, const Duration(seconds: 3));
    });

    test('una causa sconosciuta nel database non si legge', () async {
      final (:database, :repository) = await _open();
      await repository.saveAttempt(_attempt(), Outcome.success);
      await database.update('attempts', {'user_cause': 'altra'});

      await expectLater(repository.loadSummaries(), throwsFormatException);
    });

    test('una causa sconosciuta tra altre non si legge', () async {
      final (:database, :repository) = await _open();
      await repository.saveAttempt(_attempt(), Outcome.success);
      await database.update('attempts', {'user_cause': 'memo,altra'});

      await expectLater(repository.loadSummaries(), throwsFormatException);
    });

    test('dopo la chiusura non si può leggere', () async {
      final repository = await _openRepository();
      await repository.close();

      await expectLater(
        repository.loadSummaries(),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('note dei tentativi', () {
    test('un tentativo appena salvato non ha nota né cause', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.success);

      final saved = (await repository.loadAttempt(id))!;

      expect(saved.note, isEmpty);
      expect(saved.userCauses, isEmpty);
    });

    test('scrive testo e cause, e si ritrovano nel tentativo', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      final written = await repository.saveNote(
        id,
        note: 'Ho scambiato i setup di L e R',
        causes: {ErrorCause.wrongSetup, ErrorCause.memo},
      );

      final saved = (await repository.loadAttempt(id))!;
      expect(written, isTrue);
      expect(saved.note, 'Ho scambiato i setup di L e R');
      expect(saved.userCauses, {ErrorCause.wrongSetup, ErrorCause.memo});
    });

    test('testo e cause si ritrovano anche nel riepilogo', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      await repository.saveNote(
        id,
        note: 'Distratto',
        causes: {ErrorCause.memo, ErrorCause.recall},
      );

      final summary = (await repository.loadSummaries()).single;
      expect(summary.note, 'Distratto');
      expect(summary.userCauses, {ErrorCause.memo, ErrorCause.recall});
      expect(summary.hasNote, isTrue);
    });

    test('le cause stanno in una colonna, nell\'ordine di sempre', () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      await repository.saveNote(
        id,
        note: '',
        causes: {ErrorCause.wrongSetup, ErrorCause.memo, ErrorCause.recall},
      );

      expect(await database.query('attempts', columns: ['user_cause']), [
        {'user_cause': 'memo,recall,wrongSetup'},
      ]);
    });

    test('sostituisce la nota che c\'era', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await repository.saveNote(
        id,
        note: 'Prima',
        causes: {ErrorCause.recall, ErrorCause.wrongSetup},
      );

      await repository.saveNote(id, note: 'Dopo', causes: {ErrorCause.memo});

      final saved = (await repository.loadAttempt(id))!;
      expect(saved.note, 'Dopo');
      expect(saved.userCauses, {ErrorCause.memo});
    });

    test('con testo vuoto e senza cause toglie la nota', () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await repository.saveNote(
        id,
        note: 'Prima',
        causes: {ErrorCause.recall, ErrorCause.memo},
      );

      final written = await repository.saveNote(id, note: '');

      final saved = (await repository.loadAttempt(id))!;
      expect(written, isTrue);
      expect(saved.note, isEmpty);
      expect(saved.userCauses, isEmpty);
      expect((await repository.loadSummaries()).single.hasNote, isFalse);
      expect(await database.query('attempts', columns: ['user_cause']), [
        {'user_cause': null},
      ]);
    });

    test('le cause si possono scegliere senza scrivere un testo', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      await repository.saveNote(
        id,
        note: '',
        causes: {ErrorCause.parityError, ErrorCause.forgottenPieces},
      );

      final saved = (await repository.loadAttempt(id))!;
      expect(saved.note, isEmpty);
      expect(saved.userCauses, {
        ErrorCause.parityError,
        ErrorCause.forgottenPieces,
      });
    });

    test('ogni causa, da sola, si ritrova uguale', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      for (final cause in ErrorCause.values) {
        await repository.saveNote(id, note: '', causes: {cause});

        final saved = (await repository.loadAttempt(id))!;
        expect(saved.userCauses, {cause}, reason: cause.name);
      }
    });

    test('tutte e sette le cause insieme si ritrovano uguali', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      await repository.saveNote(
        id,
        note: '',
        causes: ErrorCause.values.toSet(),
      );

      final saved = (await repository.loadAttempt(id))!;
      expect(saved.userCauses, ErrorCause.values.toSet());
    });

    test('una causa sola scritta come prima si legge come una causa', () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await database.update('attempts', {'user_cause': 'wrongSetup'});

      final saved = (await repository.loadAttempt(id))!;

      expect(saved.userCauses, {ErrorCause.wrongSetup});
      expect((await repository.loadSummaries()).single.userCauses, {
        ErrorCause.wrongSetup,
      });
    });

    test('il testo si scrive com\'è, con spazi, accenti e righe', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      const text = "  Setup di L o di R'?\nPiù attenzione  ";

      await repository.saveNote(id, note: text);

      expect((await repository.loadAttempt(id))!.note, text);
    });

    test('cambia solo il tentativo dato', () async {
      final repository = await _openRepository();
      final first = await repository.saveAttempt(_attempt(), Outcome.dnf);
      final second = await repository.saveAttempt(_attempt(), Outcome.dnf);

      await repository.saveNote(first, note: 'Solo la prima');

      expect((await repository.loadAttempt(first))!.note, 'Solo la prima');
      expect((await repository.loadAttempt(second))!.note, isEmpty);
    });

    test('non tocca il tentativo, l\'esito e le mosse', () async {
      final repository = await _openRepository();
      final moves = _timed("U R' F2 D", 2000);
      final id = await repository.saveAttempt(
        _attempt(moves: moves),
        Outcome.plusTwo,
      );

      await repository.saveNote(id, note: 'Nota', causes: {ErrorCause.recall});

      final saved = (await repository.loadAttempt(id))!;
      expect(saved.outcome, Outcome.plusTwo);
      expect(saved.savedAt, _fixedNow);
      expect(saved.attempt.moves, moves);
      expect(saved.attempt.scramble, readMoves("R U' F2"));
    });

    test('un id che non esiste dà false e non scrive niente', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      final written = await repository.saveNote(99, note: 'Nessuno');

      expect(written, isFalse);
      expect((await repository.loadAttempt(id))!.note, isEmpty);
    });

    test('una causa sconosciuta nel database non si legge', () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await database.update('attempts', {'user_cause': 'altra'});

      await expectLater(repository.loadAttempt(id), throwsFormatException);
    });

    test('una causa sconosciuta tra altre non si legge', () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await database.update('attempts', {'user_cause': 'memo,altra'});

      await expectLater(repository.loadAttempt(id), throwsFormatException);
    });

    test('dopo la chiusura non si può scrivere', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await repository.close();

      await expectLater(
        repository.saveNote(id, note: 'Tardi'),
        throwsA(isA<DatabaseException>()),
      );
    });
  });

  group('eliminazione dei tentativi', () {
    test('toglie il tentativo, che poi non si ritrova', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      final deleted = await repository.deleteAttempt(id);

      expect(deleted, isTrue);
      expect(await repository.loadAttempt(id), isNull);
    });

    test('non compare più tra i riepiloghi', () async {
      final repository = await _openRepository();
      final first = await repository.saveAttempt(_attempt(), Outcome.dnf);
      final second = await repository.saveAttempt(_attempt(), Outcome.success);

      await repository.deleteAttempt(first);

      final summaries = await repository.loadSummaries();
      expect([for (final summary in summaries) summary.id], [second]);
    });

    test('toglie la riga e anche le mosse, con la nota e la causa', () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await repository.saveNote(
        id,
        note: 'Nota',
        causes: {ErrorCause.recall, ErrorCause.memo},
      );

      await repository.deleteAttempt(id);

      expect(await _count(database, 'attempts'), 0);
      expect(await _count(database, 'attempt_moves'), 0);
    });

    test('lascia intatti gli altri tentativi e le loro mosse', () async {
      final (:database, :repository) = await _open();
      final first = await repository.saveAttempt(_attempt(), Outcome.dnf);
      final moves = _timed("U R' F2", 2000);
      final second = await repository.saveAttempt(
        _attempt(moves: moves),
        Outcome.plusTwo,
      );
      await repository.saveNote(
        second,
        note: 'Resta',
        causes: {ErrorCause.memo, ErrorCause.recall},
      );

      await repository.deleteAttempt(first);

      final saved = (await repository.loadAttempt(second))!;
      expect(saved.outcome, Outcome.plusTwo);
      expect(saved.attempt.moves, moves);
      expect(saved.note, 'Resta');
      expect(saved.userCauses, {ErrorCause.memo, ErrorCause.recall});
      expect(await _count(database, 'attempts'), 1);
      expect(await _count(database, 'attempt_moves'), 3);
    });

    test('un tentativo senza mosse si toglie lo stesso', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(
        _attemptWithoutMoves(),
        Outcome.dnf,
      );

      expect(await repository.deleteAttempt(id), isTrue);
      expect(await repository.loadAttempt(id), isNull);
    });

    test('un id che non esiste dà false e non toglie niente', () async {
      final (:database, :repository) = await _open();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      final deleted = await repository.deleteAttempt(99);

      expect(deleted, isFalse);
      expect(await repository.loadAttempt(id), isNotNull);
      expect(await _count(database, 'attempts'), 1);
    });

    test('si toglie una volta sola: la seconda dà false', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);

      expect(await repository.deleteAttempt(id), isTrue);
      expect(await repository.deleteAttempt(id), isFalse);
    });

    test('un id già usato non torna a essere dato', () async {
      final repository = await _openRepository();
      await repository.saveAttempt(_attempt(), Outcome.dnf);
      final last = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await repository.deleteAttempt(last);

      final next = await repository.saveAttempt(_attempt(), Outcome.dnf);

      expect(next, isNot(last));
      expect(next, greaterThan(last));
    });

    test('dopo la chiusura non si può togliere', () async {
      final repository = await _openRepository();
      final id = await repository.saveAttempt(_attempt(), Outcome.dnf);
      await repository.close();

      await expectLater(
        repository.deleteAttempt(id),
        throwsA(isA<DatabaseException>()),
      );
    });
  });
}
