import 'dart:async';

import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_view_state.dart';
import 'package:blindsolveit/use_cases/interruption_reason.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/session_orchestrator.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

/// Il presenter della schermata del tentativo cronometrato.
///
/// Sta tra la schermata e il [SessionOrchestrator]: traduce le sue fasi e i
/// suoi dati in un [AttemptViewState] e inoltra i comandi dell'utente
/// (`avviaTentativo()`, `confermaRisolto()`, `fineTentativo()` e
/// `interrompiTentativo()` del Sequence diagram "Tentativo cronometrato").
/// Non decide niente del tentativo: le regole sono dell'orchestratore.
///
/// **Una sola attività sulle mosse alla volta.** La schermata del tentativo è
/// l'unica che comanda l'orchestratore, e si apre sopra la schermata iniziale:
/// per cominciare un'altra attività bisogna chiuderla, e chiuderla è
/// [leave], che interrompe il tentativo in corso.
///
/// **Orientamento.** L'utente sceglie prima di cominciare come terrà il cubo da
/// memo ed esecuzione in poi ([chooseOrientation]); la scelta sta in
/// [OrientationPreference], la stessa che l'orchestratore legge all'avvio del
/// tentativo, e lo stato la riporta in `orientation`.
///
/// **Vista del cubo.** Il cubo in 3D si vede con il bianco in alto e il verde
/// davanti durante lo scramble e si mostra nell'orientamento scelto da memo
/// ed esecuzione, cioè mentre il cronometro corre. Il presenter non conosce la
/// vista: quando il cronometro parte o si ferma avvisa chi gli ha dato
/// `onViewOrientation`, con l'orientamento da mostrare.
///
/// **Cronometro.** Lo stato non contiene il tempo che corre, perché cambierebbe
/// a ogni istante: la schermata lo legge con [elapsed] a intervalli regolari.
/// L'orologio [now] è quello dell'orchestratore e del connettore, perché i
/// tempi sono sulla stessa scala degli istanti delle mosse.
final class AttemptPresenter {
  /// Crea il presenter sopra [_orchestrator] e si mette in ascolto dei suoi
  /// cambiamenti. [now] dà l'istante corrente in millisecondi, come il `now`
  /// dell'orchestratore. [orientation] deve essere la stessa preferenza che
  /// l'orchestratore legge con `readOrientation`, altrimenti la scelta non
  /// arriva al tentativo. [onOrientationChosen], se c'è, si chiama a ogni
  /// scelta dell'orientazione, dopo che è in memoria: serve a salvarla sul
  /// telefono. [onViewOrientation], se c'è, si chiama quando il cronometro
  /// parte, con l'orientamento scelto per il tentativo, e quando si ferma
  /// (tocco, interruzione, uscita), con l'orientamento standard: serve a
  /// portare la vista 3D del cubo nell'orientamento giusto.
  AttemptPresenter(
    this._orchestrator, {
    required this._now,
    required this._orientation,
    this._onOrientationChosen,
    this._onViewOrientation,
  }) {
    _subscriptions.addAll([
      _orchestrator.phaseChanges.listen((_) => _onPhaseChanged()),
      _orchestrator.guideChanges.listen((_) => _emit()),
      _orchestrator.interruptions.listen((_) => _emit()),
    ]);
  }

  final SessionOrchestrator _orchestrator;
  final int Function() _now;
  final OrientationPreference _orientation;
  final void Function(Orientation orientation)? _onOrientationChosen;
  final void Function(Orientation orientation)? _onViewOrientation;

  final List<StreamSubscription<Object?>> _subscriptions = [];
  final StreamController<AttemptViewState> _changes =
      StreamController<AttemptViewState>.broadcast();

  /// Vero dopo un avvio rifiutato perché il cubo non è connesso.
  bool _startRefused = false;

  /// Vero mentre il cronometro corre (memo ed esecuzione), cioè mentre la vista
  /// 3D è nell'orientamento scelto.
  bool _viewHeld = false;

  /// Ciò che la schermata mostra adesso.
  AttemptViewState get state {
    final guide = _orchestrator.guide;
    final phase = _orchestrator.phase;
    return AttemptViewState(
      phase: phase,
      scramble: guide == null
          ? null
          : [
              for (var i = 0; i < guide.moves.length; i++)
                ScrambleStep(guide.moves[i].toString(), guide.statusOf(i)),
            ],
      corrections: guide == null
          ? const []
          : [for (final move in guide.corrections) move.toString()],
      result: _orchestrator.result,
      savedAttemptId: _orchestrator.savedAttemptId,
      saveFailed: _orchestrator.saveError != null,
      interruption: _orchestrator.interruption,
      cubeNotConnected: _startRefused && phase == SessionPhase.idle,
      orientation: _orientation.current,
    );
  }

  /// Ogni nuova istantanea, a ogni cambiamento di fase, a ogni mossa dello
  /// scramble (che avanza, sbaglia o corregge) e a ogni interruzione. Flusso
  /// broadcast.
  Stream<AttemptViewState> get changes => _changes.stream;

  /// Il tempo del cronometro: dall'ultima mossa dello scramble a ora. C'è solo
  /// in memo e in esecuzione; negli altri casi è `null`. Non è mai negativo.
  Duration? get elapsed {
    final start = _orchestrator.memoStartedAt;
    final phase = _orchestrator.phase;
    if (start == null ||
        (phase != SessionPhase.memo && phase != SessionPhase.execution)) {
      return null;
    }
    final milliseconds = _now() - start;
    return Duration(milliseconds: milliseconds < 0 ? 0 : milliseconds);
  }

  /// L'utente sceglie come terrà il cubo da memo ed esecuzione in poi. Vale dal
  /// tentativo che parte da ora: l'orchestratore legge la scelta una volta sola
  /// per tentativo, quindi un tentativo già avviato non cambia.
  void chooseOrientation(Orientation orientation) {
    _orientation.choose(orientation);
    _onOrientationChosen?.call(orientation);
    _emit();
  }

  /// L'utente chiede un nuovo tentativo. Se il cubo non è connesso non parte e
  /// lo stato lo segnala con `cubeNotConnected`.
  void start() {
    final started = _orchestrator.startAttempt();
    _startRefused = !started && !_orchestrator.phase.isActive;
    _emit();
  }

  /// L'utente tocca "Cubo risolto". Vale solo mentre l'app aspetta il cubo
  /// risolto; negli altri casi non fa niente.
  Future<void> confirmSolved() => _orchestrator.confirmSolved();

  /// L'utente tocca lo schermo per chiudere il tentativo. Dà vero se in memo o
  /// in esecuzione.
  bool finish() => _orchestrator.finishAttempt();

  /// La schermata chiede di interrompere il tentativo per [reason]. Dà vero se
  /// c'era un tentativo da interrompere.
  bool interrupt(InterruptionReason reason) =>
      _orchestrator.interruptAttempt(reason);

  /// Toglie il tentativo, anche finito, e l'avviso dell'ultima interruzione,
  /// senza dare nessun avviso.
  void cancel() {
    _startRefused = false;
    _orchestrator.cancelAttempt();
    _emit();
  }

  /// L'utente lascia la schermata: un tentativo in corso si interrompe per
  /// [InterruptionReason.leftScreen] e tutto torna a riposo, perché alla
  /// prossima apertura la schermata riparta pulita.
  void leave() {
    _orchestrator.interruptAttempt(InterruptionReason.leftScreen);
    cancel();
  }

  /// Smette di ascoltare l'orchestratore e chiude [changes]. Non tocca
  /// l'orchestratore, che ha un altro proprietario.
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _changes.close();
  }

  void _onPhaseChanged() {
    _startRefused = false;
    _updateView();
    _emit();
  }

  /// Avvisa la vista 3D quando il cronometro parte (con l'orientamento scelto
  /// per questo tentativo) e quando si ferma (con lo standard). Dentro memo ed
  /// esecuzione non cambia niente, quindi non avvisa.
  void _updateView() {
    final phase = _orchestrator.phase;
    final held = phase == SessionPhase.memo || phase == SessionPhase.execution;
    if (held == _viewHeld) {
      return;
    }
    _viewHeld = held;
    final orientation = held
        ? _orchestrator.preferences?.orientation ?? Orientation.standard
        : Orientation.standard;
    _onViewOrientation?.call(orientation);
  }

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(state);
    }
  }
}
