import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

/// Il riepilogo di un tentativo salvato, quanto basta per metterlo in un
/// elenco: l'id, quando è stato salvato, l'esito con i tempi e la nota.
///
/// Non porta le mosse né le preferenze: per rivedere la solve si ritrova il
/// tentativo intero con `IUserDataRepository.loadAttempt`, a partire da [id].
/// Così l'elenco dello storico si legge senza caricare le mosse di ogni solve.
final class AttemptSummary {
  const AttemptSummary({
    required this.id,
    required this.savedAt,
    required this.result,
    this.note = '',
    this.userCauses = const {},
  });

  /// L'id con cui il deposito ritrova il tentativo.
  final int id;

  /// L'istante del salvataggio, in UTC.
  final DateTime savedAt;

  /// L'esito e i tempi di memo, esecuzione e totale.
  final AttemptResult result;

  /// La nota che l'utente ha scritto sulla solve; vuota se non ne ha scritte.
  final String note;

  /// Le cause che l'utente ritiene più adatte, scelte tra tutte e non solo tra
  /// quelle suggerite dall'app: nessuna, una o più. L'ordine non conta.
  final Set<ErrorCause> userCauses;

  /// Vero se la solve ha una nota o almeno una causa scelta dall'utente.
  bool get hasNote => note.isNotEmpty || userCauses.isNotEmpty;

  @override
  bool operator ==(Object other) =>
      other is AttemptSummary &&
      other.id == id &&
      other.savedAt == savedAt &&
      other.result == result &&
      other.note == note &&
      _sameCauses(other.userCauses, userCauses);

  @override
  int get hashCode => Object.hash(
    id,
    savedAt,
    result,
    note,
    Object.hashAllUnordered(userCauses),
  );

  @override
  String toString() =>
      'AttemptSummary(#$id, ${result.outcome.name}, ${result.totalTime}'
      '${hasNote ? ', con nota' : ''})';
}

bool _sameCauses(Set<ErrorCause> a, Set<ErrorCause> b) =>
    a.length == b.length && a.containsAll(b);
