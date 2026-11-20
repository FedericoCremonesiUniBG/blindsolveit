import 'dart:async';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

/// Deposito finto dei dati dell'utente, per i test dei casi d'uso: tiene in
/// memoria i tentativi salvati, senza database.
///
/// Il test decide se il salvataggio fallisce con [saveFailure] e se resta in
/// attesa con [saveGate], e controlla cosa è stato salvato con [saved] e
/// [saveCalls]. Anche la lettura può fallire, con [loadFailure] (vale per
/// `loadAttempt` e per `loadSummaries`, e conta in [loadCalls]) e la scrittura
/// della nota, con [noteFailure]; quest'ultima può restare in attesa con
/// [noteGate]. Lo stesso per l'eliminazione di un tentativo, con
/// [deleteFailure] e [deleteGate]. Gli id non si riusano, come nel database.
/// Le preferenze salvate e le setup moves salvate stanno in [preferences] e
/// [setupMoves] (null finché non se ne salvano); ognuna delle due categorie
/// ha il suo errore ([preferencesFailure], [setupMovesFailure], che vale per
/// la lettura e per la scrittura) e i suoi contatori ([preferencesLoadCalls],
/// [preferencesSaveCalls], [setupMovesLoadCalls], [setupMovesSaveCalls]).
class FakeUserDataRepository implements IUserDataRepository {
  /// L'istante di salvataggio che il deposito finto dà a ogni tentativo.
  static final DateTime savedAt = DateTime.utc(2026, 11, 12, 10);

  /// Se non è null, `saveAttempt` lancia questo errore (dopo l'attesa di
  /// [saveGate], se c'è).
  Object? saveFailure;

  /// Se non è null, `saveAttempt` aspetta che il test lo completi.
  Completer<void>? saveGate;

  /// I tentativi salvati con successo, nell'ordine. L'id del primo è 1.
  final List<SavedAttempt> saved = [];

  /// Se non è null, `loadAttempt` e `loadSummaries` lanciano questo errore.
  Object? loadFailure;

  /// Se non è null, `saveNote` lancia questo errore (dopo l'attesa di
  /// [noteGate], se c'è).
  Object? noteFailure;

  /// Se non è null, `saveNote` aspetta che il test lo completi.
  Completer<void>? noteGate;

  /// Se non è null, `deleteAttempt` lancia questo errore (dopo l'attesa di
  /// [deleteGate], se c'è).
  Object? deleteFailure;

  /// Se non è null, `deleteAttempt` aspetta che il test lo completi.
  Completer<void>? deleteGate;

  /// Le preferenze salvate; null se nessuno le ha mai salvate. Un test può
  /// impostarle per far trovare all'app preferenze già salvate.
  UserPreferences? preferences;

  /// Le setup moves salvate; null se nessuno le ha mai salvate. Un test può
  /// impostarle per far trovare all'app dati già salvati.
  SetupMovesData? setupMoves;

  /// Se non è null, `loadPreferences` e `savePreferences` lanciano questo
  /// errore.
  Object? preferencesFailure;

  /// Se non è null, `loadSetupMoves` e `saveSetupMoves` lanciano questo
  /// errore.
  Object? setupMovesFailure;

  /// Quante volte è stato chiamato `loadPreferences`, anche con errore.
  int preferencesLoadCalls = 0;

  /// Quante volte è stato chiamato `savePreferences`, anche con errore.
  int preferencesSaveCalls = 0;

  /// Quante volte è stato chiamato `loadSetupMoves`, anche con errore.
  int setupMovesLoadCalls = 0;

  /// Quante volte è stato chiamato `saveSetupMoves`, anche con errore.
  int setupMovesSaveCalls = 0;

  /// Quante volte è stato chiamato `saveAttempt`, anche con errore.
  int saveCalls = 0;

  /// Quante volte è stato chiamato `loadAttempt` o `loadSummaries`, anche con
  /// errore.
  int loadCalls = 0;

  /// Quante volte è stato chiamato `saveNote`, anche con errore.
  int noteCalls = 0;

  /// Quante volte è stato chiamato `deleteAttempt`, anche con errore.
  int deleteCalls = 0;

  /// Vero dopo `close`.
  bool isClosed = false;

  int _lastId = 0;

  @override
  Future<int> saveAttempt(Attempt attempt, Outcome outcome) async {
    saveCalls++;
    final gate = saveGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = saveFailure;
    if (failure != null) {
      throw failure;
    }
    final id = ++_lastId;
    saved.add(
      SavedAttempt(
        id: id,
        savedAt: savedAt,
        attempt: attempt,
        outcome: outcome,
      ),
    );
    return id;
  }

  @override
  Future<SavedAttempt?> loadAttempt(int id) async {
    loadCalls++;
    _throwIfLoadFails();
    for (final item in saved) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<List<AttemptSummary>> loadSummaries() async {
    loadCalls++;
    _throwIfLoadFails();
    return [for (final item in saved.reversed) item.summary];
  }

  @override
  Future<bool> saveNote(
    int id, {
    required String note,
    ErrorCause? cause,
  }) async {
    noteCalls++;
    final gate = noteGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = noteFailure;
    if (failure != null) {
      throw failure;
    }
    for (var index = 0; index < saved.length; index++) {
      final item = saved[index];
      if (item.id == id) {
        saved[index] = SavedAttempt(
          id: item.id,
          savedAt: item.savedAt,
          attempt: item.attempt,
          outcome: item.outcome,
          note: note,
          userCause: cause,
        );
        return true;
      }
    }
    return false;
  }

  @override
  Future<bool> deleteAttempt(int id) async {
    deleteCalls++;
    final gate = deleteGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = deleteFailure;
    if (failure != null) {
      throw failure;
    }
    final before = saved.length;
    saved.removeWhere((item) => item.id == id);
    return saved.length < before;
  }

  @override
  Future<UserPreferences?> loadPreferences() async {
    preferencesLoadCalls++;
    _throwIfSet(preferencesFailure);
    return preferences;
  }

  @override
  Future<void> savePreferences(UserPreferences value) async {
    preferencesSaveCalls++;
    _throwIfSet(preferencesFailure);
    preferences = value;
  }

  @override
  Future<SetupMovesData?> loadSetupMoves() async {
    setupMovesLoadCalls++;
    _throwIfSet(setupMovesFailure);
    return setupMoves;
  }

  @override
  Future<void> saveSetupMoves(SetupMovesData data) async {
    setupMovesSaveCalls++;
    _throwIfSet(setupMovesFailure);
    setupMoves = data;
  }

  void _throwIfSet(Object? failure) {
    if (failure != null) {
      throw failure;
    }
  }

  void _throwIfLoadFails() {
    final failure = loadFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<void> close() async {
    isClosed = true;
  }
}
