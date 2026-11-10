import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/outcome.dart';

/// Un tentativo ritrovato nel deposito dei dati: il tentativo con l'esito, il
/// suo id e l'istante in cui è stato salvato.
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

  @override
  String toString() => 'SavedAttempt(#$id, ${outcome.name}, $attempt)';
}
