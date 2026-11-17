import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

/// Un tentativo ritrovato nel deposito dei dati: il tentativo con l'esito, il
/// suo id, l'istante in cui è stato salvato e la nota dell'utente.
///
/// [Attempt] non conosce l'id né l'esito, che dipendono dal salvataggio e dalla
/// valutazione; questo oggetto li tiene insieme per chi rivede la solve o ne
/// mostra l'elenco.
final class SavedAttempt {
  const SavedAttempt({
    required this.id,
    required this.savedAt,
    required this.attempt,
    required this.outcome,
    this.note = '',
    this.userCause,
  });

  /// L'id con cui il deposito ritrova il tentativo: un numero intero che il
  /// deposito assegna al salvataggio e non riusa.
  final int id;

  /// L'istante del salvataggio, in UTC.
  final DateTime savedAt;

  /// Il tentativo, con le preferenze con cui è stato fatto e le mosse con il
  /// loro istante.
  final Attempt attempt;

  /// L'esito dato al momento del salvataggio.
  final Outcome outcome;

  /// La nota che l'utente ha scritto sulla solve; vuota se non ne ha scritte.
  final String note;

  /// La causa che l'utente ritiene più adatta, scelta tra tutte; `null` se non
  /// ne ha scelta una.
  final ErrorCause? userCause;

  /// L'esito con i tempi del tentativo: l'esito salvato e i tempi calcolati
  /// dagli istanti, come li mostra la schermata del risultato.
  AttemptResult get result => AttemptResult(
    outcome: outcome,
    memoTime: attempt.memoTime,
    executionTime: attempt.executionTime,
    totalTime: attempt.totalTime,
  );

  /// Il riepilogo per l'elenco dello storico.
  AttemptSummary get summary => AttemptSummary(
    id: id,
    savedAt: savedAt,
    result: result,
    note: note,
    userCause: userCause,
  );

  @override
  String toString() => 'SavedAttempt(#$id, ${outcome.name}, $attempt)';
}
