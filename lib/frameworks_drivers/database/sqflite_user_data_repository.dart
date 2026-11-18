import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/database/attempt_codec.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

/// Il deposito dei dati dell'utente con un database SQLite, aperto con
/// `UserDatabase.open`. È l'unico punto dell'app che parla al database.
///
/// Dei tentativi scrive una riga in `attempts` (scramble, preferenze, istanti
/// ed esito, nei formati di [AttemptCodec]) e una riga in `attempt_moves` per
/// ogni mossa dell'esecuzione, con la sua posizione e il suo istante. Gli
/// istanti delle mosse restano quelli del cubo: servono alla conferma dei 40
/// ms di F9. La nota dell'utente sta in due colonne della stessa riga (testo
/// libero e causa scelta). Le altre operazioni si aggiungono con le card che
/// le usano (vedi `IUserDataRepository`). Sul telefono si prova solo la
/// connessione vera; la logica si prova sul computer, con
/// `sqflite_common_ffi`.
class SqfliteUserDataRepository implements IUserDataRepository {
  /// Crea il deposito sul database [_database], già aperto. Lo chiude
  /// [close].
  ///
  /// [now] dà l'istante che si scrive come momento del salvataggio; senza, è
  /// l'ora del telefono. Si passa nei test, per avere un istante fisso.
  SqfliteUserDataRepository(this._database, {DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Database _database;
  final DateTime Function() _now;

  /// Vero finché il database non è stato chiuso.
  bool get isOpen => _database.isOpen;

  @override
  Future<int> saveAttempt(Attempt attempt, Outcome outcome) async {
    // Le righe si preparano prima di aprire la transazione: un tentativo che
    // il formato non sa scrivere (metodo sconosciuto) non tocca il database.
    final preferences = attempt.preferences;
    final attemptRow = <String, Object?>{
      'saved_at': _now().toUtc().millisecondsSinceEpoch,
      'scramble': AttemptCodec.encodeMoves(attempt.scramble),
      'method': AttemptCodec.encodeMethod(preferences.method),
      'letter_scheme': AttemptCodec.encodeScheme(preferences.scheme),
      'orientation': AttemptCodec.encodeOrientation(preferences.orientation),
      'memo_started_at': attempt.memoStartedAt,
      'execution_started_at': attempt.executionStartedAt,
      'ended_at': attempt.endedAt,
      'outcome': outcome.name,
    };
    return _database.transaction((transaction) async {
      final id = await transaction.insert('attempts', attemptRow);
      final batch = transaction.batch();
      for (var position = 0; position < attempt.moves.length; position++) {
        final timed = attempt.moves[position];
        batch.insert('attempt_moves', {
          'attempt_id': id,
          'position': position,
          'move': AttemptCodec.encodeMove(timed.move),
          'timestamp': timed.timestamp,
        });
      }
      await batch.commit(noResult: true);
      return id;
    });
  }

  @override
  Future<SavedAttempt?> loadAttempt(int id) async {
    final rows = await _database.query(
      'attempts',
      where: 'id = ?',
      whereArgs: [id],
    );
    if (rows.isEmpty) {
      return null;
    }
    final row = rows.single;
    final moveRows = await _database.query(
      'attempt_moves',
      where: 'attempt_id = ?',
      whereArgs: [id],
      orderBy: 'position',
    );
    return SavedAttempt(
      id: row['id'] as int,
      savedAt: DateTime.fromMillisecondsSinceEpoch(
        row['saved_at'] as int,
        isUtc: true,
      ),
      attempt: Attempt(
        scramble: AttemptCodec.decodeMoves(row['scramble'] as String),
        preferences: AttemptPreferences(
          method: AttemptCodec.decodeMethod(row['method'] as String),
          scheme: AttemptCodec.decodeScheme(row['letter_scheme'] as String),
          orientation: AttemptCodec.decodeOrientation(
            row['orientation'] as String,
          ),
        ),
        moves: [
          for (final moveRow in moveRows)
            TimedMove(
              AttemptCodec.decodeMove(moveRow['move'] as String),
              moveRow['timestamp'] as int,
            ),
        ],
        memoStartedAt: row['memo_started_at'] as int,
        executionStartedAt: row['execution_started_at'] as int?,
        endedAt: row['ended_at'] as int,
      ),
      outcome: Outcome.values.byName(row['outcome'] as String),
      note: row['note'] as String,
      userCause: _decodeCause(row['user_cause'] as String?),
    );
  }

  @override
  Future<List<AttemptSummary>> loadSummaries() async {
    // Nessuna riga di `attempt_moves`: l'elenco non ha bisogno delle mosse,
    // e i tempi si ricavano dai tre istanti della riga del tentativo.
    final rows = await _database.query(
      'attempts',
      columns: [
        'id',
        'saved_at',
        'memo_started_at',
        'execution_started_at',
        'ended_at',
        'outcome',
        'note',
        'user_cause',
      ],
      orderBy: 'saved_at DESC, id DESC',
    );
    return [
      for (final row in rows)
        AttemptSummary(
          id: row['id'] as int,
          savedAt: DateTime.fromMillisecondsSinceEpoch(
            row['saved_at'] as int,
            isUtc: true,
          ),
          result: _resultOf(row),
          note: row['note'] as String,
          userCause: _decodeCause(row['user_cause'] as String?),
        ),
    ];
  }

  @override
  Future<bool> saveNote(
    int id, {
    required String note,
    ErrorCause? cause,
  }) async {
    final updated = await _database.update(
      'attempts',
      {
        'note': note,
        'user_cause': cause == null ? null : AttemptCodec.encodeCause(cause),
      },
      where: 'id = ?',
      whereArgs: [id],
    );
    return updated > 0;
  }

  @override
  Future<bool> deleteAttempt(int id) async {
    // Le righe di `attempt_moves` vanno via da sole: la chiave esterna ha
    // `ON DELETE CASCADE` e le chiavi esterne sono attive (`onConfigure`).
    final deleted = await _database.delete(
      'attempts',
      where: 'id = ?',
      whereArgs: [id],
    );
    return deleted > 0;
  }

  /// L'esito e i tempi di una riga di `attempts`, calcolati come fa [Attempt]:
  /// la memo arriva alla prima mossa (o alla fine, senza mosse) e
  /// l'esecuzione va dalla prima mossa alla fine.
  static AttemptResult _resultOf(Map<String, Object?> row) {
    final memoStart = row['memo_started_at'] as int;
    final executionStart = row['execution_started_at'] as int?;
    final end = row['ended_at'] as int;
    return AttemptResult(
      outcome: Outcome.values.byName(row['outcome'] as String),
      memoTime: Duration(milliseconds: (executionStart ?? end) - memoStart),
      executionTime: executionStart == null
          ? Duration.zero
          : Duration(milliseconds: end - executionStart),
      totalTime: Duration(milliseconds: end - memoStart),
    );
  }

  /// La causa scritta in `user_cause`, o `null` se la colonna è vuota.
  static ErrorCause? _decodeCause(String? text) =>
      text == null ? null : AttemptCodec.decodeCause(text);

  @override
  Future<void> close() async {
    if (_database.isOpen) {
      await _database.close();
    }
  }
}
