import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/use_cases/interruption_reason.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

/// Una mossa dello scramble come la mostra la schermata: la sua notazione e a
/// che punto è l'utente.
final class ScrambleStep {
  const ScrambleStep(this.notation, this.status);

  /// La mossa in notazione, per esempio `R`, `U'` o `F2`.
  final String notation;

  /// Se la mossa è da fare, a metà (una doppia mossa con un solo quarto di
  /// giro) o fatta.
  final ScrambleMoveStatus status;
}

/// Tutto ciò che la schermata del tentativo mostra, in un'istantanea.
///
/// La schermata sceglie cosa disegnare da [phase] e legge il resto solo dove
/// serve: lo scramble e le correzioni in [SessionPhase.scramble], il
/// risultato in [SessionPhase.finished], l'avviso a riposo dopo
/// un'interruzione e l'orientamento scelto prima di cominciare.
final class AttemptViewState {
  const AttemptViewState({
    this.phase = SessionPhase.idle,
    this.scramble,
    this.corrections = const [],
    this.result,
    this.savedAttemptId,
    this.saveFailed = false,
    this.interruption,
    this.cubeNotConnected = false,
    this.orientation = Orientation.standard,
  });

  /// A che punto è il tentativo.
  final SessionPhase phase;

  /// I passi dello scramble, in [SessionPhase.scramble] dopo che lo scramble è
  /// pronto; `null` negli altri casi e finché lo scramble si calcola.
  final List<ScrambleStep>? scramble;

  /// Le mosse da eseguire per tornare al punto raggiunto dopo una mossa
  /// sbagliata, in notazione e nell'ordine in cui vanno eseguite; vuota se
  /// l'utente è sulla strada giusta. Finché non è vuota la schermata mostra
  /// queste al posto dello scramble.
  final List<String> corrections;

  /// L'esito e i tempi, in [SessionPhase.finished].
  final AttemptResult? result;

  /// L'id con cui il deposito ritrova il tentativo finito; `null` se il
  /// salvataggio è fallito o il tentativo non è finito.
  final int? savedAttemptId;

  /// Vero se il tentativo è finito ma non si è salvato.
  final bool saveFailed;

  /// Perché l'ultimo tentativo si è interrotto, a riposo; `null` altrimenti.
  final InterruptionReason? interruption;

  /// Vero se l'utente ha chiesto un nuovo tentativo a cubo non connesso.
  final bool cubeNotConnected;

  /// L'orientamento scelto per il prossimo tentativo: come l'utente tiene il
  /// cubo da memo ed esecuzione in poi.
  final Orientation orientation;
}
