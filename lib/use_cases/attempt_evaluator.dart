import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/outcome.dart';

/// Valuta un tentativo finito: dà l'esito (Successo, +2, DNF) e i tempi.
///
/// L'esito dipende solo dallo stato in cui il cubo è rimasto alla fine del
/// tentativo ([Attempt.finalState]), cioè da quello dopo lo scramble con le
/// sole mosse contate: le mosse fatte dopo il tocco non ne fanno parte. Le
/// regole sono quelle di [Outcome.fromState]; i tempi sono quelli
/// dell'[Attempt], e il +2 si somma solo al tempo ufficiale
/// ([AttemptResult.officialTime]).
class AttemptEvaluator {
  const AttemptEvaluator();

  /// Il risultato di [attempt].
  AttemptResult evaluate(Attempt attempt) {
    return AttemptResult(
      outcome: Outcome.fromState(attempt.finalState),
      memoTime: attempt.memoTime,
      executionTime: attempt.executionTime,
      totalTime: attempt.totalTime,
    );
  }
}
