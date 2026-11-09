import 'dart:async';
import 'dart:math';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

/// Conduce un tentativo cronometrato, fase dopo fase.
///
/// Realizza il componente SessionOrchestrator del Sequence diagram "Tentativo
/// cronometrato": [startAttempt] è `avviaTentativo()`, [confirmSolved] è
/// `confermaRisolto()`, il controllo dello stato del cubo a ogni cambiamento
/// è `cuboRisolto()` e [finishAttempt] è `terminaTentativo()`. L'interruzione
/// con il suo avviso e il salvataggio si aggiungono con le card seguenti.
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
/// avanzare ([guide] e [guideChanges]).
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
/// **Memo ed esecuzione.** Quando l'ultima mossa dello scramble è eseguita
/// l'app controlla che lo stato noto del cubo sia quello dello scramble; se è
/// sconosciuto o diverso lo scramble si scarta come per una mossa sbagliata.
/// Altrimenti parte la memo ([SessionPhase.memo]) dall'istante di quella mossa
/// ([memoStartedAt]). La prima mossa del cubo dopo lo scramble è l'inizio
/// dell'esecuzione ([SessionPhase.execution], [executionStartedAt]), come
/// vuole la regola WCA B4a1. Da lì ogni mossa si registra con il suo istante.
///
/// **Fine.** L'utente chiude il tentativo toccando lo schermo
/// ([finishAttempt]), in memo o in esecuzione. L'istante del tocco si legge
/// con `now` (stessa scala degli istanti delle mosse: vedi sotto) e comincia
/// l'attesa di [SessionPhase.ending]: per `lateMovesWait` l'app aspetta le
/// mosse eseguite prima del tocco e arrivate in ritardo per il Bluetooth. Una
/// mossa conta se il suo istante non supera quello del tocco di più di
/// `lateMoveTolerance`; le mosse dopo il tocco non fanno parte del tentativo
/// (lo stato del cubo le segue lo stesso, perché lo tiene il connettore).
/// Finita l'attesa la fase è [SessionPhase.finished], [attempt] è pronto e
/// [result] dà l'esito e i tempi, valutati da `AttemptEvaluator`.
///
/// L'istante di una mossa contiene il ritardo medio del Bluetooth (qualche
/// decina di millisecondi), mentre il tocco no: per questo la tolleranza, e
/// per questo il tempo che arriva fino al tocco è più corto del vero di quel
/// ritardo. Il tocco non precede mai l'ultima mossa contata né l'inizio della
/// memo. L'attesa di un secondo copre le mosse perse in coda che il
/// connettore scopre dallo stato periodico del cubo; sia l'attesa sia la
/// tolleranza vanno confermate su solve vere (F9).
///
/// `now` deve contare i millisecondi sulla stessa scala degli istanti delle
/// mosse: lo stesso orologio che si dà al `SmartCubeConnector`.
///
/// **Preferenze.** Quando il cubo è risolto il SessionOrchestrator legge il
/// metodo e lo schema da [MethodConfigService] e l'orientazione dalla funzione
/// `readOrientation`, e le tiene in [preferences] fino alla fine del
/// tentativo. Senza `readOrientation` vale l'orientazione standard: la
/// scelta dell'utente arriva con la card #68. Le setup moves e gli algoritmi
/// si aggiungono alla copia con la card #64.
///
/// **Disconnessione.** Se il cubo non è più connesso il tentativo si annulla,
/// in qualunque fase tranne [SessionPhase.finished], e quello che c'era si
/// scarta. L'avviso all'utente e le altre cause di interruzione (uscita dalla
/// schermata, app in background) sono della card #62. Alla disconnessione lo
/// stato noto torna sconosciuto un istante prima che la connessione risulti
/// chiusa, quindi in attesa può comparire per un attimo
/// [SessionPhase.needsSolvedConfirmation] prima di [SessionPhase.idle].
///
/// **Quello che non fa.** Non confronta lo stato noto con quello che il cubo
/// manda da solo (la "verifica continua" del piano): se il reset dello stato
/// interno non è riuscito dopo "Cubo risolto", il cubo continua a mandare uno
/// stato diverso da quello vero e ogni avvio verrebbe rifiutato a torto.
/// Durante lo scramble, la memo e l'esecuzione ignora i cambiamenti dello
/// stato del cubo, che sono le mosse dell'utente: come trattare uno stato che
/// torna sconosciuto in quei momenti si decide nella card #62.
class SessionOrchestrator {
  /// Crea l'orchestratore e si mette in ascolto dello stato del cubo, della
  /// connessione e delle mosse di [_manager]. Il tentativo non parte finché
  /// non si chiama [startAttempt].
  ///
  /// [generateScramble] dà uno scramble nella forma del cubo, da eseguire con
  /// il bianco in alto e il verde davanti: di norma
  /// `ScrambleService.randomScramble`.
  ///
  /// [now] dà l'istante corrente in millisecondi, sulla scala degli istanti
  /// delle mosse del cubo; serve a leggere l'istante del tocco.
  ///
  /// [lateMovesWait] è l'attesa, dopo il tocco, delle mosse in ritardo: senza,
  /// un secondo. [lateMoveTolerance] è di quanto l'istante di una mossa può
  /// superare quello del tocco e contare ancora: senza, 50 millisecondi.
  /// [evaluator] valuta il tentativo finito.
  SessionOrchestrator(
    this._manager,
    this._methodConfig, {
    required this._generateScramble,
    required this._now,
    this._lateMovesWait = const Duration(seconds: 1),
    this._lateMoveTolerance = const Duration(milliseconds: 50),
    this._evaluator = const AttemptEvaluator(),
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
  final int Function() _now;
  final Duration _lateMovesWait;
  final Duration _lateMoveTolerance;
  final AttemptEvaluator _evaluator;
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
  Object? _scrambleError;

  /// Lo scramble eseguito, dalla memo in poi.
  List<Move>? _scramble;
  int? _memoStartedAt;
  int? _executionStartedAt;

  /// Le mosse dell'esecuzione contate finora.
  final List<TimedMove> _executionMoves = [];

  /// L'istante del tocco che ha chiuso il tentativo.
  int? _tapAt;

  /// L'attesa delle mosse in ritardo dopo il tocco.
  Timer? _endTimer;

  Attempt? _attempt;
  AttemptResult? _result;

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

  /// Le preferenze lette quando il cubo è risolto: ci sono dallo scramble al
  /// tentativo finito e sono `null` negli altri casi.
  AttemptPreferences? get preferences => _preferences;

  /// La guida allo scramble, o `null` fuori da [SessionPhase.scramble] e
  /// finché lo scramble non è pronto.
  ScrambleGuide? get guide => _guide;

  /// Ogni guida nuova: quando lo scramble è pronto e dopo ogni mossa del cubo
  /// che la guida accetta, anche l'ultima. Flusso broadcast.
  Stream<ScrambleGuide> get guideChanges => _guideChanges.stream;

  /// L'istante dell'ultima mossa dello scramble, da cui parte la memo, sulla
  /// stessa scala delle mosse del cubo (`TimedMove.timestamp`). Ce l'ha chi è
  /// in memo, in esecuzione, in attesa della fine o a tentativo finito.
  int? get memoStartedAt => _memoStartedAt;

  /// L'istante della prima mossa dopo lo scramble, da cui parte
  /// l'esecuzione, o `null` finché non c'è.
  int? get executionStartedAt => _executionStartedAt;

  /// Il tentativo finito, in [SessionPhase.finished]; `null` negli altri
  /// casi.
  Attempt? get attempt => _attempt;

  /// L'esito e i tempi del tentativo finito, in [SessionPhase.finished];
  /// `null` negli altri casi.
  AttemptResult? get result => _result;

  /// Perché non si è trovato lo scramble, se è stato così. Si azzera a ogni
  /// nuovo tentativo.
  Object? get scrambleError => _scrambleError;

  /// Avvia un tentativo. Dà vero se è partito, falso se un tentativo è già in
  /// corso o se il cubo non è connesso. A tentativo finito ne avvia uno
  /// nuovo, e il risultato del precedente si perde.
  bool startAttempt() {
    if (_manager.status is! Connected) {
      return false;
    }
    if (_phase == SessionPhase.finished) {
      _setPhase(SessionPhase.idle);
    }
    if (_phase != SessionPhase.idle) {
      return false;
    }
    _scrambleError = null;
    _setPhase(_phaseForCube());
    return true;
  }

  /// L'utente ha toccato "Cubo risolto". Vale solo mentre l'app aspetta che il
  /// cubo sia risolto ([SessionPhase.isStarting]); negli altri casi, e quindi
  /// anche durante il tentativo, non fa niente.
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

  /// L'utente ha toccato lo schermo per chiudere il tentativo. Vale in memo e
  /// in esecuzione: dà vero e comincia l'attesa delle mosse in ritardo;
  /// negli altri casi, compreso un secondo tocco durante l'attesa, dà falso e
  /// non fa niente.
  bool finishAttempt() {
    if (_phase != SessionPhase.memo && _phase != SessionPhase.execution) {
      return false;
    }
    _tapAt = _now();
    _setPhase(SessionPhase.ending);
    _endTimer = Timer(_lateMovesWait, _completeAttempt);
    return true;
  }

  /// Annulla il tentativo, in qualunque fase, e torna a [SessionPhase.idle]:
  /// quello che c'era si scarta, anche un tentativo finito. Non fa niente se
  /// non c'è un tentativo.
  void cancelAttempt() {
    _setPhase(SessionPhase.idle);
  }

  /// Smette di ascoltare il [ConnectionManager], ferma l'attesa della fine e
  /// chiude i flussi di [phaseChanges] e [guideChanges]. Non chiude la
  /// connessione con il cubo.
  Future<void> dispose() async {
    _disposed = true;
    _endTimer?.cancel();
    _endTimer = null;
    await _stateSubscription.cancel();
    await _statusSubscription.cancel();
    await _moveSubscription.cancel();
    await _changes.close();
    await _guideChanges.close();
  }

  /// Lo stato del cubo o della connessione è cambiato.
  void _onChange() {
    if (_disposed ||
        _phase == SessionPhase.idle ||
        _phase == SessionPhase.finished) {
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

  /// Il cubo ha comunicato una mossa. Conta dallo scramble alla fine.
  void _onMove(TimedMove timed) {
    if (_disposed) {
      return;
    }
    switch (_phase) {
      case SessionPhase.scramble:
        if (_guide == null) {
          _early.add(timed);
        } else {
          _feed(timed);
        }
      case SessionPhase.memo:
        _countMove(timed);
        _setPhase(SessionPhase.execution);
      case SessionPhase.execution:
        _countMove(timed);
      case SessionPhase.ending:
        if (timed.timestamp <= _tapAt! + _lateMoveTolerance.inMilliseconds) {
          _countMove(timed);
        }
      case SessionPhase.idle ||
          SessionPhase.needsSolvedConfirmation ||
          SessionPhase.needsSolvedCube ||
          SessionPhase.scrambleMistake ||
          SessionPhase.finished:
        return;
    }
  }

  /// Registra una mossa dell'esecuzione. La prima ne fissa l'inizio.
  void _countMove(TimedMove timed) {
    _executionStartedAt ??= timed.timestamp;
    _executionMoves.add(timed);
  }

  /// Dà la mossa alla guida: se è giusta la guida avanza, altrimenti lo
  /// scramble è sbagliato. All'ultima mossa dello scramble parte la memo.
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
    _emitGuide(next);
    if (next.isComplete) {
      _completeScramble(next.moves, timed.timestamp);
    }
  }

  /// L'ultima mossa dello scramble è stata eseguita, all'istante
  /// [timestamp]: se lo stato noto del cubo è quello dello scramble parte la
  /// memo, altrimenti lo scramble si scarta.
  void _completeScramble(List<Move> scramble, int timestamp) {
    final state = _manager.cubeState;
    final expected = CubeState.solved.applyAll(scramble);
    if (state is! KnownCubeState || state.state != expected) {
      _failScramble();
      return;
    }
    _scramble = scramble;
    _memoStartedAt = timestamp;
    _setPhase(SessionPhase.memo);
  }

  /// L'utente ha sbagliato una mossa: lo scramble si scarta e si aspetta che il
  /// cubo sia risolto. Se lo è già, si ricomincia subito.
  void _failScramble() {
    _restarting = true;
    _setPhase(SessionPhase.scrambleMistake);
    _onChange();
  }

  /// L'attesa dopo il tocco è finita: il tentativo è completo.
  void _completeAttempt() {
    _endTimer = null;
    if (_disposed || _phase != SessionPhase.ending) {
      return;
    }
    // Il tocco non può precedere l'inizio della memo né l'ultima mossa
    // contata, i cui istanti contengono il ritardo medio del Bluetooth.
    var end = max(_tapAt!, _memoStartedAt!);
    if (_executionMoves.isNotEmpty) {
      end = max(end, _executionMoves.last.timestamp);
    }
    final attempt = Attempt(
      scramble: _scramble!,
      preferences: _preferences!,
      moves: _executionMoves,
      memoStartedAt: _memoStartedAt!,
      executionStartedAt: _executionStartedAt,
      endedAt: end,
    );
    _attempt = attempt;
    _result = _evaluator.evaluate(attempt);
    _setPhase(SessionPhase.finished);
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
  /// preferenze si leggono entrando nello scramble e restano fino alla fine
  /// del tentativo; i dati del tentativo si tolgono uscendo dalle sue fasi.
  void _setPhase(SessionPhase next) {
    if (next == _phase) {
      return;
    }
    if (_phase == SessionPhase.scramble) {
      _clearScramble();
    }
    _phase = next;
    if (!next.isAttempt) {
      _clearAttempt();
    }
    if (next == SessionPhase.idle || next == SessionPhase.scramble) {
      _restarting = false;
    }
    if (next == SessionPhase.scramble) {
      _preferences = _readPreferences();
    }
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
  }

  /// Scarta le preferenze e tutto ciò che il tentativo ha raccolto, e ferma
  /// l'attesa della fine.
  void _clearAttempt() {
    _endTimer?.cancel();
    _endTimer = null;
    _preferences = null;
    _scramble = null;
    _memoStartedAt = null;
    _executionStartedAt = null;
    _executionMoves.clear();
    _tapAt = null;
    _attempt = null;
    _result = null;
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
