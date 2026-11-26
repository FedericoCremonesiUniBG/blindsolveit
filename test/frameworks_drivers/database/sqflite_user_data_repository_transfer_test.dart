import 'package:flutter_test/flutter_test.dart';
import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/database/sqflite_user_data_repository.dart';

import '../../fixtures/review_attempts.dart';
import '../../fixtures/setup_moves_data_of.dart';
import '../../fixtures/test_database.dart';

/// L'istante di salvataggio dei test: 12/11/2026 alle 10:00 UTC.
final _fixedNow = DateTime.utc(2026, 11, 12, 10);

/// Apre un database di prova e il deposito che lo usa, con l'orologio fisso.
///
/// Due database in memoria aperti insieme sono lo stesso database: per averne
/// due distinti il secondo si apre sul file [path].
Future<({Database database, SqfliteUserDataRepository repository})> _open({
  String? path,
}) async {
  final database = await openTestDatabase(path: path);
  return (
    database: database,
    repository: SqfliteUserDataRepository(database, now: () => _fixedNow),
  );
}

/// Quante righe ha la [table].
Future<int?> _count(Database database, String table) async {
  final rows = await database.rawQuery('SELECT COUNT(*) FROM $table');
  return Sqflite.firstIntValue(rows);
}

/// Una solve da importare, con le [moves] date e l'istante di salvataggio
/// [savedAt].
SavedAttempt _solve({
  DateTime? savedAt,
  String moves = reviewMoves,
  Outcome outcome = Outcome.success,
  String note = '',
  Set<ErrorCause> causes = const {},
  Attempt? attempt,
}) => reviewSaved(
  savedAt: savedAt,
  outcome: outcome,
  note: note,
  userCauses: causes,
  attempt: attempt ?? reviewAttempt(moves: moves),
);

void main() {
  group('loadAllAttempts', () {
    test('senza tentativi dà un elenco vuoto', () async {
      final (:repository, database: _) = await _open();

      expect(await repository.loadAllAttempts(), isEmpty);
    });

    test('dà tutti i tentativi salvati', () async {
      final (:repository, database: _) = await _open();
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      await repository.saveAttempt(reviewAttempt(moves: 'R'), Outcome.dnf);
      await repository.saveAttempt(reviewAttempt(moves: ''), Outcome.plusTwo);

      final all = await repository.loadAllAttempts();

      expect(all, hasLength(3));
      expect(
        [for (final solve in all) solve.outcome],
        [Outcome.success, Outcome.dnf, Outcome.plusTwo],
      );
    });

    test('ogni tentativo ha le sue mosse con gli istanti', () async {
      final (:repository, database: _) = await _open();
      final first = reviewAttempt();
      final second = reviewAttempt(moves: "F2 B'");
      await repository.saveAttempt(first, Outcome.success);
      await repository.saveAttempt(second, Outcome.success);

      final all = await repository.loadAllAttempts();

      expect(all[0].attempt.moves, first.moves);
      expect(all[1].attempt.moves, second.moves);
    });

    test('un tentativo senza mosse si legge senza mosse', () async {
      final (:repository, database: _) = await _open();
      await repository.saveAttempt(reviewAttempt(moves: ''), Outcome.dnf);

      final solve = (await repository.loadAllAttempts()).single;

      expect(solve.attempt.moves, isEmpty);
      expect(solve.attempt.executionStartedAt, isNull);
    });

    test('i tentativi sono dal più vecchio al più recente', () async {
      var now = DateTime.utc(2026, 11, 12, 10);
      final database = await openTestDatabase();
      final repository = SqfliteUserDataRepository(database, now: () => now);
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      now = DateTime.utc(2026, 11, 10);
      await repository.saveAttempt(reviewAttempt(), Outcome.dnf);

      final all = await repository.loadAllAttempts();

      expect(
        [for (final solve in all) solve.savedAt],
        [DateTime.utc(2026, 11, 10), DateTime.utc(2026, 11, 12, 10)],
      );
    });

    test("a pari istante restano nell'ordine di salvataggio", () async {
      final (:repository, database: _) = await _open();
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      await repository.saveAttempt(reviewAttempt(), Outcome.dnf);
      await repository.saveAttempt(reviewAttempt(), Outcome.plusTwo);

      final all = await repository.loadAllAttempts();

      expect([for (final solve in all) solve.id], [1, 2, 3]);
    });

    test('dà nota e cause scritte dopo il salvataggio', () async {
      final (:repository, database: _) = await _open();
      final id = await repository.saveAttempt(reviewAttempt(), Outcome.dnf);
      await repository.saveNote(
        id,
        note: 'Parità',
        causes: {ErrorCause.recall, ErrorCause.parityError},
      );

      final solve = (await repository.loadAllAttempts()).single;

      expect(solve.note, 'Parità');
      expect(solve.userCauses, {ErrorCause.recall, ErrorCause.parityError});
    });

    test('dà le preferenze con cui la solve è stata fatta', () async {
      final (:repository, database: _) = await _open();
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      final base = reviewAttempt();
      final attempt = Attempt(
        scramble: base.scramble,
        preferences: AttemptPreferences(
          method: Method.oldPochmann,
          scheme: LetterScheme.speffz,
          orientation: yellowTop,
          setupMoves: setupMovesDataOf(edgeAlgorithm: "R U R' U'"),
        ),
        moves: base.moves,
        memoStartedAt: base.memoStartedAt,
        executionStartedAt: base.executionStartedAt,
        endedAt: base.endedAt,
      );
      await repository.saveAttempt(attempt, Outcome.success);

      final solve = (await repository.loadAllAttempts()).single;

      expect(solve.attempt.preferences, attempt.preferences);
    });

    test('dà gli stessi dati di loadAttempt', () async {
      final (:repository, database: _) = await _open();
      final id = await repository.saveAttempt(reviewAttempt(), Outcome.dnf);

      final all = await repository.loadAllAttempts();
      final one = await repository.loadAttempt(id);

      expect(all.single.attempt.scramble, one!.attempt.scramble);
      expect(all.single.attempt.moves, one.attempt.moves);
      expect(all.single.savedAt, one.savedAt);
      expect(all.single.outcome, one.outcome);
    });

    test('non cambia il database', () async {
      final (:repository, :database) = await _open();
      await repository.saveAttempt(reviewAttempt(), Outcome.success);

      await repository.loadAllAttempts();

      expect(await _count(database, 'attempts'), 1);
      expect(await _count(database, 'attempt_moves'), 4);
    });
  });

  group('addAttempts', () {
    test('senza solve non aggiunge niente', () async {
      final (:repository, :database) = await _open();

      final added = await repository.addAttempts(const []);

      expect(added, 0);
      expect(await _count(database, 'attempts'), 0);
    });

    test('aggiunge le solve e dice quante', () async {
      final (:repository, :database) = await _open();
      final solves = [
        _solve(savedAt: DateTime.utc(2026, 11, 1)),
        _solve(savedAt: DateTime.utc(2026, 11, 2)),
      ];

      final added = await repository.addAttempts(solves);

      expect(added, 2);
      expect(await _count(database, 'attempts'), 2);
    });

    test('scrive anche le mosse di ogni solve', () async {
      final (:repository, :database) = await _open();

      await repository.addAttempts([
        _solve(savedAt: DateTime.utc(2026, 11, 1)),
        _solve(savedAt: DateTime.utc(2026, 11, 2), moves: 'R U'),
      ]);

      expect(await _count(database, 'attempt_moves'), 6);
    });

    test('le solve aggiunte si rileggono uguali', () async {
      final (:repository, database: _) = await _open();
      final solve = _solve(
        savedAt: DateTime.utc(2026, 11, 1, 8, 15, 30, 120),
        outcome: Outcome.plusTwo,
        note: 'Troppo lenta',
        causes: {ErrorCause.wrongSetup, ErrorCause.memo},
      );

      await repository.addAttempts([solve]);

      final read = (await repository.loadAllAttempts()).single;
      expect(read.savedAt, solve.savedAt);
      expect(read.attempt.scramble, solve.attempt.scramble);
      expect(read.attempt.moves, solve.attempt.moves);
      expect(read.attempt.preferences, solve.attempt.preferences);
      expect(read.attempt.memoStartedAt, solve.attempt.memoStartedAt);
      expect(read.attempt.endedAt, solve.attempt.endedAt);
      expect(read.outcome, Outcome.plusTwo);
      expect(read.note, 'Troppo lenta');
      expect(read.userCauses, {ErrorCause.wrongSetup, ErrorCause.memo});
    });

    test("mantiene l'istante di salvataggio, non usa l'orologio", () async {
      final (:repository, database: _) = await _open();

      await repository.addAttempts([_solve(savedAt: DateTime.utc(2020))]);

      final read = (await repository.loadAllAttempts()).single;
      expect(read.savedAt, DateTime.utc(2020));
    });

    test('dà id nuovi, di seguito a quelli già presenti', () async {
      final (:repository, database: _) = await _open();
      await repository.saveAttempt(reviewAttempt(), Outcome.success);

      await repository.addAttempts([
        _solve(savedAt: DateTime.utc(2026, 11, 1)),
        _solve(savedAt: DateTime.utc(2026, 11, 2)),
      ]);

      final ids = [
        for (final solve in await repository.loadAllAttempts()) solve.id,
      ];
      expect(ids, unorderedEquals([1, 2, 3]));
    });

    test("l'id della solve da aggiungere non conta", () async {
      final (:repository, database: _) = await _open();
      final solve = reviewSaved(id: 99, savedAt: DateTime.utc(2026, 11, 1));

      await repository.addAttempts([solve]);

      expect((await repository.loadAllAttempts()).single.id, 1);
    });

    test('una solve già presente non si aggiunge', () async {
      final (:repository, :database) = await _open();
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      final same = _solve(savedAt: _fixedNow, outcome: Outcome.success);

      final added = await repository.addAttempts([same]);

      expect(added, 0);
      expect(await _count(database, 'attempts'), 1);
    });

    test("con un istante di salvataggio diverso è un'altra solve", () async {
      final (:repository, :database) = await _open();
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      final other = _solve(
        savedAt: _fixedNow.add(const Duration(milliseconds: 1)),
        outcome: Outcome.success,
      );

      final added = await repository.addAttempts([other]);

      expect(added, 1);
      expect(await _count(database, 'attempts'), 2);
    });

    test("con un altro esito è un'altra solve", () async {
      final (:repository, :database) = await _open();
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      final other = _solve(savedAt: _fixedNow, outcome: Outcome.dnf);

      final added = await repository.addAttempts([other]);

      expect(added, 1);
      expect(await _count(database, 'attempts'), 2);
    });

    test("con un altro scramble è un'altra solve", () async {
      final (:repository, :database) = await _open();
      await repository.saveAttempt(reviewAttempt(), Outcome.success);
      final base = reviewAttempt(scramble: "R U'");
      final other = _solve(
        savedAt: _fixedNow,
        outcome: Outcome.success,
        attempt: Attempt(
          scramble: base.scramble,
          preferences: base.preferences,
          moves: base.moves,
          memoStartedAt: base.memoStartedAt,
          executionStartedAt: base.executionStartedAt,
          endedAt: base.endedAt,
        ),
      );

      final added = await repository.addAttempts([other]);

      expect(added, 1);
      expect(await _count(database, 'attempts'), 2);
    });

    test('senza mosse si riconosce lo stesso come già presente', () async {
      final (:repository, :database) = await _open();
      final attempt = reviewAttempt(moves: '');
      await repository.saveAttempt(attempt, Outcome.dnf);
      final same = _solve(
        savedAt: _fixedNow,
        outcome: Outcome.dnf,
        attempt: attempt,
      );

      final added = await repository.addAttempts([same]);

      expect(added, 0);
      expect(await _count(database, 'attempts'), 1);
    });

    test('la nota non conta per riconoscere una solve già presente', () async {
      final (:repository, database: _) = await _open();
      final id = await repository.saveAttempt(reviewAttempt(), Outcome.dnf);
      await repository.saveNote(id, note: 'Mia nota');
      final same = _solve(
        savedAt: _fixedNow,
        outcome: Outcome.dnf,
        note: 'Nota del file',
      );

      await repository.addAttempts([same]);

      final all = await repository.loadAllAttempts();
      expect(all, hasLength(1));
      expect(all.single.note, 'Mia nota');
    });

    test('due solve uguali nel file si aggiungono una volta', () async {
      final (:repository, :database) = await _open();
      final solve = _solve(savedAt: DateTime.utc(2026, 11, 1));

      final added = await repository.addAttempts([solve, solve]);

      expect(added, 1);
      expect(await _count(database, 'attempts'), 1);
      expect(await _count(database, 'attempt_moves'), 4);
    });

    test('importare due volte lo stesso file non cambia nulla', () async {
      final (:repository, :database) = await _open();
      final solves = [
        _solve(savedAt: DateTime.utc(2026, 11, 1)),
        _solve(savedAt: DateTime.utc(2026, 11, 2)),
      ];
      await repository.addAttempts(solves);

      final added = await repository.addAttempts(solves);

      expect(added, 0);
      expect(await _count(database, 'attempts'), 2);
    });

    test('aggiunge solo quelle che mancano', () async {
      final (:repository, :database) = await _open();
      final first = _solve(savedAt: DateTime.utc(2026, 11, 1));
      await repository.addAttempts([first]);

      final added = await repository.addAttempts([
        first,
        _solve(savedAt: DateTime.utc(2026, 11, 2)),
        _solve(savedAt: DateTime.utc(2026, 11, 3)),
      ]);

      expect(added, 2);
      expect(await _count(database, 'attempts'), 3);
    });

    test('esportare e importare in un database vuoto', () async {
      final (repository: source, database: _) = await _open();
      await source.saveAttempt(reviewAttempt(), Outcome.success);
      await source.saveAttempt(reviewAttempt(moves: ''), Outcome.dnf);
      final exported = await source.loadAllAttempts();
      final (repository: target, database: _) = await _open(
        path: newTestDatabasePath(),
      );

      final added = await target.addAttempts(exported);

      expect(added, 2);
      final imported = await target.loadAllAttempts();
      expect(
        [for (final solve in imported) solve.outcome],
        [Outcome.success, Outcome.dnf],
      );
      expect(imported[0].attempt.moves, exported[0].attempt.moves);
    });

    test('con una solve non scrivibile non aggiunge nessuna', () async {
      final (:repository, :database) = await _open();
      final base = reviewAttempt();
      final unknownMethod = Attempt(
        scramble: base.scramble,
        preferences: AttemptPreferences(
          method: Method(
            name: 'Altro',
            edgeBuffer: Method.oldPochmann.edgeBuffer,
            edgeTarget: Method.oldPochmann.edgeTarget,
            cornerBuffer: Method.oldPochmann.cornerBuffer,
            cornerTarget: Method.oldPochmann.cornerTarget,
          ),
          scheme: LetterScheme.speffz,
          orientation: Orientation.standard,
        ),
        moves: base.moves,
        memoStartedAt: base.memoStartedAt,
        executionStartedAt: base.executionStartedAt,
        endedAt: base.endedAt,
      );

      await expectLater(
        repository.addAttempts([
          _solve(savedAt: DateTime.utc(2026, 11, 1)),
          _solve(savedAt: DateTime.utc(2026, 11, 2), attempt: unknownMethod),
        ]),
        throwsArgumentError,
      );

      expect(await _count(database, 'attempts'), 0);
      expect(await _count(database, 'attempt_moves'), 0);
    });
  });
}
