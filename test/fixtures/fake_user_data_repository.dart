import 'dart:async';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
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
