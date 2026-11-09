import 'dart:async';

import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

/// Conduce un tentativo cronometrato, fase dopo fase.
///
/// Realizza il componente SessionOrchestrator del Sequence diagram "Tentativo
/// cronometrato". Per ora copre l'avvio e lo scramble guidato: [startAttempt]
/// è `avviaTentativo()`, [confirmSolved] è `confermaRisolto()` e il controllo
/// dello stato del cubo a ogni cambiamento è `cuboRisolto()`. Il cronometro,
/// la fine, la valutazione e il salvataggio si aggiungono con le card
/// seguenti.
///
/// **Avvio.** Un tentativo parte sempre da cubo risolto. [startAttempt] guarda
/// lo stato noto del cubo:
/// - sconosciuto: la fase è [SessionPhase.needsSolvedConfirmation] e l'utente,
///   risolto il cubo, tocca "Cubo risolto" ([confirmSolved]);
/// - noto ma non risolto: la fase è [SessionPhase.needsSolvedCube] e l'app si
///   accorge da sola quando le mosse dell'utente lo risolvono (l'utente può
///   anche toccare "Cubo risolto", se è l'app a sbagliarsi);
/// - risolto: si passa subito a [SessionPhase.scramble].
///
/// Durante l'attesa l'app segue lo stato del cubo: se cambia (per esempio
/// torna sconosciuto) la fase cambia di conseguenza.
///
/// **Scramble.** Entrando in [SessionPhase.scramble] l'orchestratore legge le
/// preferenze, chiede uno scramble a `generateScramble` e lo tiene in una
/// [ScrambleGuide]. Finché lo scramble non è pronto [guide] è `null`; le
/// mosse che l'utente esegue nel frattempo non si perdono e si applicano
/// appena la guida c'è. Ogni mossa del cubo che la guida accetta la fa
/// avanzare ([guide] e [guideChanges]); quando lo scramble è completo
/// [scrambleCompletedAt] è l'istante dell'ultima mossa, da cui parte la memo
/// (card #60). Le mosse dopo lo scramble completo non sono più dello scramble
/// e le userà la #60.
///
/// Una mossa sbagliata scarta lo scramble: la fase diventa
/// [SessionPhase.scrambleMistake] e l'utente deve risolvere il cubo, o dire
/// con "Cubo risolto" che lo è, per ricominciare con un nuovo scramble (le
/// preferenze si leggono di nuovo). Se il cubo è già risolto, per esempio
/// perché l'utente ha annullato la mossa sbagliata, si ricomincia subito. Le
/// correzioni al posto del nuovo inizio sono la card #67.
///
/// Se lo scramble non si trova (`generateScramble` fallisce) il tentativo si
/// annulla e la causa resta in [scrambleError] fino al tentativo successivo;
/// il messaggio all'utente è della card #62.
///
/// **Preferenze.** Quando il cubo è risolto il SessionOrchestrator legge il
/// metodo e lo schema da [MethodConfigService] e l'orientazione dalla funzione
/// `readOrientation`, e le tiene in [preferences] fino alla fine dello
/// scramble. Senza `readOrientation` vale l'orientazione standard: la scelta
/// dell'utente arriva con la card #68. Le setup moves e gli algoritmi si
/// aggiungono alla copia con la card #64.
///
/// **Disconnessione.** Se il cubo non è più connesso il tentativo si annulla,
/// in qualunque fase. L'avviso all'utente e le altre cause di interruzione
/// (uscita dalla schermata, app in background) sono della card #62. Alla
/// disconnessione lo stato noto torna sconosciuto un istante prima che la
/// connessione risulti chiusa, quindi in attesa può comparire per un attimo
/// [SessionPhase.needsSolvedConfirmation] prima di [SessionPhase.idle].
///
/// **Quello che non fa.** Non confronta lo stato noto con quello che il cubo
/// manda da solo (la "verifica continua" del piano): se il reset dello stato
/// interno non è riuscito dopo "Cubo risolto", il cubo continua a mandare uno
/// stato diverso da quello vero e ogni avvio verrebbe rifiutato a torto.
/// Durante lo scramble ignora i cambiamenti dello stato del cubo, che sono le
/// mosse dello scramble: come trattare uno stato che torna sconosciuto in quel
/// momento si decide nella card #62.
class SessionOrchestrator {
  /// Crea l'orchestratore e si mette in ascolto dello stato del cubo, della
  /// connessione e delle mosse di [_manager]. Il tentativo non parte finché
  /// non si chiama [startAttempt].
  ///
  /// [generateScramble] dà uno scramble nella forma del cubo, da eseguire con
  /// il bianco in alto e il verde davanti: di norma
  /// `ScrambleService.randomScramble`.
  SessionOrchestrator(
    this._manager,
    this._methodConfig, {
    required this._generateScramble,
    Orientation Function()? readOrientation,
  }) : _readOrientation = readOrientation ?? _standardOrientation {
    // Il connettore aggiorna lo stato noto prima di comunicare una mossa, e
    // le due notizie arrivano una dopo l'altra. La mossa che risolve il cubo
    // arriva quindi dopo il cambiamento di stato che fa passare allo
    // scramble: guardare lo stato un momento dopo la lascia fuori dallo
    // scramble, a cui non appartiene.
    _stateSubscription = _manager.cubeStateChanges.listen(
      (_) => scheduleMicrotask(_onChange),
    );
    _statusSubscription = _manager.statusChanges.listen((_) => _onChange());
    _moveSubscription = _manager.moves.listen(_onMove);
  }

  final ConnectionManager _manager;
  final MethodConfigService _methodConfig;
  final Future<List<Move>> Function() _generateScramble;
  final Orientation Function() _readOrientation;

  late final StreamSubscription<TrackedCubeState> _stateSubscription;
  late final StreamSubscription<ConnectionStatus> _statusSubscription;
  late final StreamSubscription<TimedMove> _moveSubscription;

  final StreamController<SessionPhase> _changes =
      StreamController<SessionPhase>.broadcast();
  final StreamController<ScrambleGuide> _guideChanges =
      StreamController<ScrambleGuide>.broadcast();

  SessionPhase _phase = SessionPhase.idle;
  AttemptPreferences? _preferences;
  ScrambleGuide? _guide;
  int? _scrambleCompletedAt;
  Object? _scrambleError;

  /// Vero dopo una mossa sbagliata, finché non si torna allo scramble o al
  /// tentativo annullato: serve a distinguere [SessionPhase.scrambleMistake]
  /// da [SessionPhase.needsSolvedCube].
  bool _restarting = false;

  /// Numero della richiesta di scramble in corso, per scartare la risposta di
  /// una richiesta ormai superata (tentativo annullato o scramble ricominciato
  /// nel frattempo).
  int _scrambleToken = 0;

  /// Le mosse arrivate mentre lo scramble veniva calcolato.
  final List<TimedMove> _early = [];

  bool _disposed = false;

  static Orientation _standardOrientation() => Orientation.standard;

  /// A che punto è il tentativo.
  SessionPhase get phase => _phase;

  /// Ogni cambiamento di [phase], solo quando cambia. Flusso broadcast.
  Stream<SessionPhase> get phaseChanges => _changes.stream;

  /// Le preferenze lette quando il cubo è risolto, o `null` finché il
  /// tentativo non è arrivato allo scramble e dopo che lo scramble è finito.
  AttemptPreferences? get preferences => _preferences;

  /// La guida allo scramble, o `null` fuori da [SessionPhase.scramble] e
  /// finché lo scramble non è pronto.
  ScrambleGuide? get guide => _guide;

  /// Ogni guida nuova: quando lo scramble è pronto e dopo ogni mossa del cubo
  /// che la guida accetta. Flusso broadcast.
  Stream<ScrambleGuide> get guideChanges => _guideChanges.stream;

  /// L'istante dell'ultima mossa dello scramble, sulla stessa scala delle
  /// mosse del cubo (`TimedMove.timestamp`): da qui parte la memo. È `null`
  /// finché lo scramble non è completo.
  int? get scrambleCompletedAt => _scrambleCompletedAt;

  /// Perché non si è trovato lo scramble, se è stato così. Si azzera a ogni
  /// nuovo tentativo.
  Object? get scrambleError => _scrambleError;

  /// Avvia un tentativo. Dà vero se è partito, falso se un tentativo è già
  /// in corso o se il cubo non è connesso.
  bool startAttempt() {
    if (_phase != SessionPhase.idle || _manager.status is! Connected) {
      return false;
    }
    _scrambleError = null;
    _setPhase(_phaseForCube());
    return true;
  }

  /// L'utente ha toccato "Cubo risolto". Vale solo mentre l'app aspetta che il
  /// cubo sia risolto ([SessionPhase.isStarting]); negli altri casi, e quindi
  /// anche durante lo scramble, non fa niente.
  ///
  /// Lo stato noto diventa risolto e il cubo riceve il comando di reset (vedi
  /// `ConnectionManager.confirmSolved`); la fase passa allo scramble.
  Future<void> confirmSolved() async {
    if (!_phase.isStarting) {
      return;
    }
    await _manager.confirmSolved();
    _onChange();
  }

  /// Annulla il tentativo, in qualunque fase, e torna a [SessionPhase.idle].
  /// Non fa niente se non c'è un tentativo.
  void cancelAttempt() {
    _setPhase(SessionPhase.idle);
  }

  /// Smette di ascoltare il [ConnectionManager] e chiude i flussi di
  /// [phaseChanges] e [guideChanges]. Non chiude la connessione con il cubo.
  Future<void> dispose() async {
    _disposed = true;
    await _stateSubscription.cancel();
    await _statusSubscription.cancel();
    await _moveSubscription.cancel();
    await _changes.close();
    await _guideChanges.close();
  }

  /// Lo stato del cubo o della connessione è cambiato.
  void _onChange() {
    if (_disposed || _phase == SessionPhase.idle) {
      return;
    }
    if (_manager.status is! Connected) {
      _setPhase(SessionPhase.idle);
      return;
    }
    if (_phase.isStarting) {
      _setPhase(_phaseForCube());
    }
  }

  /// Il cubo ha comunicato una mossa. Conta solo durante lo scramble.
  void _onMove(TimedMove timed) {
    if (_disposed || _phase != SessionPhase.scramble) {
      return;
    }
    if (_guide == null) {
      _early.add(timed);
      return;
    }
    _feed(timed);
  }

  /// Dà la mossa alla guida: se è giusta la guida avanza, altrimenti lo
  /// scramble è sbagliato.
  void _feed(TimedMove timed) {
    final guide = _guide;
    if (guide == null || guide.isComplete) {
      return;
    }
    final next = guide.accept(timed.move);
    if (next == null) {
      _failScramble();
      return;
    }
    _guide = next;
    if (next.isComplete) {
      _scrambleCompletedAt = timed.timestamp;
    }
    _emitGuide(next);
  }

  /// L'utente ha sbagliato una mossa: lo scramble si scarta e si aspetta che il
  /// cubo sia risolto. Se lo è già, si ricomincia subito.
  void _failScramble() {
    _restarting = true;
    _setPhase(SessionPhase.scrambleMistake);
    _onChange();
  }

  /// La fase che spetta a un tentativo appena richiesto o in attesa, secondo
  /// lo stato noto del cubo.
  SessionPhase _phaseForCube() {
    final tracked = _manager.cubeState;
    if (tracked is! KnownCubeState) {
      return SessionPhase.needsSolvedConfirmation;
    }
    if (tracked.isSolved) {
      return SessionPhase.scramble;
    }
    return _restarting
        ? SessionPhase.scrambleMistake
        : SessionPhase.needsSolvedCube;
  }

  /// Cambia fase e lo comunica, ma solo se è diversa da quella attuale. Le
  /// preferenze e lo scramble si preparano entrando nello scramble e si
  /// tolgono uscendone.
  void _setPhase(SessionPhase next) {
    if (next == _phase) {
      return;
    }
    if (_phase == SessionPhase.scramble) {
      _clearScramble();
    }
    _phase = next;
    if (next == SessionPhase.idle || next == SessionPhase.scramble) {
      _restarting = false;
    }
    _preferences = next == SessionPhase.scramble ? _readPreferences() : null;
    if (!_changes.isClosed) {
      _changes.add(next);
    }
    if (next == SessionPhase.scramble) {
      unawaited(_generate(++_scrambleToken));
    }
  }

  /// Scarta lo scramble in corso e ogni richiesta ancora in attesa.
  void _clearScramble() {
    _scrambleToken++;
    _guide = null;
    _early.clear();
    _scrambleCompletedAt = null;
  }

  /// Chiede uno scramble e lo mette nella guida. [token] dice di quale
  /// richiesta si tratta: se nel frattempo il tentativo è cambiato la risposta
  /// si scarta.
  Future<void> _generate(int token) async {
    final List<Move> moves;
    try {
      moves = await _generateScramble();
    } catch (error) {
      if (!_isCurrent(token)) {
        return;
      }
      _scrambleError = error;
      _setPhase(SessionPhase.idle);
      return;
    }
    if (!_isCurrent(token)) {
      return;
    }
    final guide = ScrambleGuide(moves);
    _guide = guide;
    _emitGuide(guide);
    final early = List<TimedMove>.of(_early);
    _early.clear();
    for (final timed in early) {
      if (!_isCurrent(token)) {
        return;
      }
      _feed(timed);
    }
  }

  bool _isCurrent(int token) =>
      !_disposed && token == _scrambleToken && _phase == SessionPhase.scramble;

  void _emitGuide(ScrambleGuide guide) {
    if (!_guideChanges.isClosed) {
      _guideChanges.add(guide);
    }
  }

  AttemptPreferences _readPreferences() {
    return AttemptPreferences(
      method: _methodConfig.method,
      scheme: _methodConfig.scheme,
      orientation: _readOrientation(),
    );
  }
}
