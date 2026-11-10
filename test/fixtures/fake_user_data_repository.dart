import 'dart:async';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';

/// Deposito finto dei dati dell'utente, per i test dei casi d'uso: tiene in
/// memoria i tentativi salvati, senza database.
///
/// Il test decide se il salvataggio fallisce con [saveFailure] e se resta in
/// attesa con [saveGate], e controlla cosa è stato salvato con [saved] e
/// [saveCalls].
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

  /// Quante volte è stato chiamato `saveAttempt`, anche con errore.
  int saveCalls = 0;

  /// Vero dopo `close`.
  bool isClosed = false;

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
    final id = saved.length + 1;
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
    for (final item in saved) {
      if (item.id == id) {
        return item;
      }
    }
    return null;
  }

  @override
  Future<void> close() async {
    isClosed = true;
  }
}
