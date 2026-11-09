import 'package:blindsolveit/entities/outcome.dart';

/// Il risultato di un tentativo: l'esito e i tempi.
///
/// I tempi sono quelli misurati, senza penalità; il tempo da mostrare e da
/// salvare come ufficiale è [officialTime], che tiene conto dell'esito.
final class AttemptResult {
  const AttemptResult({
    required this.outcome,
    required this.memoTime,
    required this.executionTime,
    required this.totalTime,
  });

  /// I secondi in più sul tempo di un tentativo +2.
  static const Duration plusTwoPenalty = Duration(seconds: 2);

  /// Successo, +2 o DNF.
  final Outcome outcome;

  /// Il tempo di memo, misurato.
  final Duration memoTime;

  /// Il tempo di esecuzione, misurato.
  final Duration executionTime;

  /// Il tempo totale, misurato: memo più esecuzione.
  final Duration totalTime;

  /// Il tempo ufficiale: il totale per un successo, il totale più 2 secondi
  /// per un +2, nessuno per un DNF.
  Duration? get officialTime => switch (outcome) {
    Outcome.success => totalTime,
    Outcome.plusTwo => totalTime + plusTwoPenalty,
    Outcome.dnf => null,
  };

  @override
  bool operator ==(Object other) =>
      other is AttemptResult &&
      other.outcome == outcome &&
      other.memoTime == memoTime &&
      other.executionTime == executionTime &&
      other.totalTime == totalTime;

  @override
  int get hashCode => Object.hash(outcome, memoTime, executionTime, totalTime);

  @override
  String toString() =>
      'AttemptResult(${outcome.name}, memo: $memoTime, '
      'esecuzione: $executionTime, totale: $totalTime)';
}
