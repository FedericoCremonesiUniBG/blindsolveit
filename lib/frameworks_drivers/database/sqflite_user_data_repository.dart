import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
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
/// ms di F9. Le altre operazioni si aggiungono con le card che le usano (vedi
/// `IUserDataRepository`). Sul telefono si prova solo la connessione vera; la
/// logica si prova sul computer, con `sqflite_common_ffi`.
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
    );
  }

  @override
  Future<void> close() async {
    if (_database.isOpen) {
      await _database.close();
    }
  }
}
