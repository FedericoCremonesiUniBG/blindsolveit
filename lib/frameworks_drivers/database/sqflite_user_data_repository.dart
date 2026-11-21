import 'package:sqflite/sqflite.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/database/attempt_codec.dart';
import 'package:blindsolveit/frameworks_drivers/database/setup_moves_codec.dart';
import 'package:blindsolveit/frameworks_drivers/database/word_associations_codec.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

/// Il deposito dei dati dell'utente con un database SQLite, aperto con
/// `UserDatabase.open`. È l'unico punto dell'app che parla al database.
///
/// Dei tentativi scrive una riga in `attempts` (scramble, preferenze, istanti
/// ed esito, nei formati di [AttemptCodec], e la copia delle setup moves nel
/// formato di [SetupMovesCodec]) e una riga in `attempt_moves` per ogni mossa
/// dell'esecuzione, con la sua posizione e il suo istante. Gli istanti delle
/// mosse restano quelli del cubo: servono alla conferma dei 40 ms di F9. La
/// nota dell'utente sta in due colonne della stessa riga (testo libero e
/// causa scelta). Le preferenze salvate stanno in `user_preferences`, una
/// riga per chiave: metodo, schema e orientazione da una parte, le setup
/// moves e gli algoritmi da un'altra e le associazioni tra lettere e parole
/// da un'altra ancora, tre categorie che l'esportazione tratta a parte. Per
/// l'esportazione legge tutti i tentativi in una volta ([loadAllAttempts]) e
/// per l'importazione li aggiunge senza duplicati ([addAttempts]), con
/// un'identità ricavata dalle colonne della riga. Le altre operazioni si
/// aggiungono con le card che le usano (vedi `IUserDataRepository`). Sul
/// telefono si prova solo la connessione vera; la logica si prova sul
/// computer, con `sqflite_common_ffi`.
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

  static const String _methodKey = 'method';
  static const String _schemeKey = 'letter_scheme';
  static const String _orientationKey = 'orientation';
  static const String _setupMovesKey = 'setup_moves';
  static const String _wordAssociationsKey = 'word_associations';

  /// Vero finché il database non è stato chiuso.
  bool get isOpen => _database.isOpen;

  @override
  Future<int> saveAttempt(Attempt attempt, Outcome outcome) async {
    // Le righe si preparano prima di aprire la transazione: un tentativo che
    // il formato non sa scrivere (metodo sconosciuto) non tocca il database.
    final attemptRow = _attemptRow(
      attempt,
      outcome,
      _now().toUtc().millisecondsSinceEpoch,
    );
    return _database.transaction(
      (transaction) => _insertAttempt(transaction, attemptRow, attempt),
    );
  }

  /// La riga di `attempts` per [attempt] con il suo [outcome], salvato
  /// all'istante [savedAt] (millisecondi dal 1970, UTC). La nota e la causa
  /// non ci sono: partono vuote.
  static Map<String, Object?> _attemptRow(
    Attempt attempt,
    Outcome outcome,
    int savedAt,
  ) {
    final preferences = attempt.preferences;
    return <String, Object?>{
      'saved_at': savedAt,
      'scramble': AttemptCodec.encodeMoves(attempt.scramble),
      'method': AttemptCodec.encodeMethod(preferences.method),
      'letter_scheme': AttemptCodec.encodeScheme(preferences.scheme),
      'orientation': AttemptCodec.encodeOrientation(preferences.orientation),
      'setup_moves': _encodeSetupMoves(preferences.setupMoves),
      'memo_started_at': attempt.memoStartedAt,
      'execution_started_at': attempt.executionStartedAt,
      'ended_at': attempt.endedAt,
      'outcome': outcome.name,
    };
  }

  /// Scrive la riga [attemptRow] e le mosse di [attempt] nella [transaction],
  /// e dà l'id della riga nuova.
  static Future<int> _insertAttempt(
    Transaction transaction,
    Map<String, Object?> attemptRow,
    Attempt attempt,
  ) async {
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
    final moveRows = await _database.query(
      'attempt_moves',
      where: 'attempt_id = ?',
      whereArgs: [id],
      orderBy: 'position',
    );
    return _savedAttemptOf(rows.single, moveRows);
  }

  @override
  Future<List<SavedAttempt>> loadAllAttempts() async {
    // Due sole letture, una per i tentativi e una per tutte le mosse, che si
    // dividono per tentativo: una lettura per ogni tentativo sarebbe lenta
    // con uno storico lungo.
    final rows = await _database.query('attempts', orderBy: 'saved_at, id');
    final moveRows = await _database.query(
      'attempt_moves',
      orderBy: 'attempt_id, position',
    );
    final movesOfAttempt = <int, List<Map<String, Object?>>>{};
    for (final moveRow in moveRows) {
      (movesOfAttempt[moveRow['attempt_id'] as int] ??= []).add(moveRow);
    }
    return [
      for (final row in rows)
        _savedAttemptOf(row, movesOfAttempt[row['id'] as int] ?? const []),
    ];
  }

  @override
  Future<int> addAttempts(List<SavedAttempt> attempts) async {
    // Le righe si preparano prima di aprire la transazione: una solve che il
    // formato non sa scrivere non tocca il database.
    final rows = [for (final saved in attempts) _importedRow(saved)];
    return _database.transaction((transaction) async {
      final known = await _knownIdentities(transaction);
      var added = 0;
      for (var index = 0; index < rows.length; index++) {
        // `add` dà falso se l'identità c'era già: nel database o in una solve
        // aggiunta poco prima.
        if (known.add(_identityOf(rows[index]))) {
          await _insertAttempt(
            transaction,
            rows[index],
            attempts[index].attempt,
          );
          added++;
        }
      }
      return added;
    });
  }

  /// La riga di `attempts` per una solve importata: come [_attemptRow], con
  /// l'istante di salvataggio, la nota e la causa della solve.
  static Map<String, Object?> _importedRow(SavedAttempt saved) {
    final cause = saved.userCause;
    return {
      ..._attemptRow(
        saved.attempt,
        saved.outcome,
        saved.savedAt.toUtc().millisecondsSinceEpoch,
      ),
      'note': saved.note,
      'user_cause': cause == null ? null : AttemptCodec.encodeCause(cause),
    };
  }

  /// Le identità di tutti i tentativi già salvati.
  static Future<Set<String>> _knownIdentities(Transaction transaction) async {
    final rows = await transaction.query(
      'attempts',
      columns: [
        'saved_at',
        'scramble',
        'memo_started_at',
        'execution_started_at',
        'ended_at',
        'outcome',
      ],
    );
    return {for (final row in rows) _identityOf(row)};
  }

  /// Il testo che riconosce una solve: l'istante di salvataggio, lo scramble,
  /// i tre istanti e l'esito. Due solve con la stessa identità sono la stessa
  /// solve. Vale per una riga letta dal database e per una riga preparata, che
  /// hanno le stesse colonne.
  static String _identityOf(Map<String, Object?> row) => [
    row['saved_at'],
    row['scramble'],
    row['memo_started_at'],
    row['execution_started_at'] ?? '-',
    row['ended_at'],
    row['outcome'],
  ].join(';');

  /// Il tentativo della riga [row] di `attempts`, con le righe [moveRows] di
  /// `attempt_moves`, già in ordine di posizione.
  static SavedAttempt _savedAttemptOf(
    Map<String, Object?> row,
    List<Map<String, Object?>> moveRows,
  ) {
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
          setupMoves: _decodeSetupMoves(row['setup_moves'] as String?),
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

  /// Il testo di [data] per `setup_moves`, o `null` se non ci sono dati.
  static String? _encodeSetupMoves(SetupMovesData? data) =>
      data == null ? null : SetupMovesCodec.encode(data);

  /// I dati scritti in `setup_moves`, o `null` se la colonna è vuota.
  static SetupMovesData? _decodeSetupMoves(String? text) =>
      text == null ? null : SetupMovesCodec.decode(text);

  @override
  Future<UserPreferences?> loadPreferences() async {
    final rows = await _database.query(
      'user_preferences',
      where: 'key IN (?, ?, ?)',
      whereArgs: [_methodKey, _schemeKey, _orientationKey],
    );
    if (rows.isEmpty) {
      return null;
    }
    final values = {
      for (final row in rows) row['key'] as String: row['value'] as String,
    };
    final method = values[_methodKey];
    final scheme = values[_schemeKey];
    final orientation = values[_orientationKey];
    return UserPreferences(
      method: method == null
          ? Method.oldPochmann
          : AttemptCodec.decodeMethod(method),
      scheme: scheme == null
          ? LetterScheme.speffz
          : AttemptCodec.decodeScheme(scheme),
      orientation: orientation == null
          ? Orientation.standard
          : AttemptCodec.decodeOrientation(orientation),
    );
  }

  @override
  Future<void> savePreferences(UserPreferences preferences) async {
    // I testi si preparano prima di aprire la transazione: una preferenza che
    // il formato non sa scrivere non tocca il database.
    final values = {
      _methodKey: AttemptCodec.encodeMethod(preferences.method),
      _schemeKey: AttemptCodec.encodeScheme(preferences.scheme),
      _orientationKey: AttemptCodec.encodeOrientation(preferences.orientation),
    };
    await _database.transaction((transaction) async {
      final batch = transaction.batch();
      for (final MapEntry(:key, :value) in values.entries) {
        batch.insert('user_preferences', {
          'key': key,
          'value': value,
        }, conflictAlgorithm: ConflictAlgorithm.replace);
      }
      await batch.commit(noResult: true);
    });
  }

  @override
  Future<SetupMovesData?> loadSetupMoves() async {
    final rows = await _database.query(
      'user_preferences',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_setupMovesKey],
    );
    if (rows.isEmpty) {
      return null;
    }
    return SetupMovesCodec.decode(rows.single['value'] as String);
  }

  @override
  Future<void> saveSetupMoves(SetupMovesData data) async {
    await _database.insert('user_preferences', {
      'key': _setupMovesKey,
      'value': SetupMovesCodec.encode(data),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<WordAssociations> loadWordAssociations() async {
    final rows = await _database.query(
      'user_preferences',
      columns: ['value'],
      where: 'key = ?',
      whereArgs: [_wordAssociationsKey],
    );
    if (rows.isEmpty) {
      return WordAssociations.empty;
    }
    return WordAssociationsCodec.decode(rows.single['value'] as String);
  }

  @override
  Future<void> saveWordAssociations(WordAssociations associations) async {
    await _database.insert('user_preferences', {
      'key': _wordAssociationsKey,
      'value': WordAssociationsCodec.encode(associations),
    }, conflictAlgorithm: ConflictAlgorithm.replace);
  }

  @override
  Future<void> close() async {
    if (_database.isOpen) {
      await _database.close();
    }
  }
}
