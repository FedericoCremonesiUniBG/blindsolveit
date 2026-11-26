import 'dart:async';
import 'dart:math';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_screen_wake_lock.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';
import 'package:blindsolveit/use_cases/interruption_reason.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

/// Conduce un tentativo cronometrato, fase dopo fase.
///
/// Realizza il componente SessionOrchestrator del Sequence diagram "Tentativo
/// cronometrato": [startAttempt] è `avviaTentativo()`, [confirmSolved] è
/// `confermaRisolto()`, il controllo dello stato del cubo a ogni cambiamento
/// è `cuboRisolto()`, [finishAttempt] è `terminaTentativo()` e
/// [interruptAttempt] è `interrompiTentativo()`; il salvataggio del tentativo
/// finito è `salvaTentativo()`.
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
/// **Correzioni.** Una mossa sbagliata non scarta lo scramble: la fase resta
/// [SessionPhase.scramble], la guida tiene il punto raggiunto e passa fuori
/// strada ([ScrambleGuide.isOffTrack]), e [ScrambleGuide.corrections] dà le
/// mosse che riportano il cubo a quel punto (le inverse delle mosse errate, in
/// ordine inverso). Finché non sono eseguite ogni mossa le accorcia, se
/// annulla una mossa errata, o le allunga. Eseguite tutte, la sequenza
/// riprende dal punto raggiunto, con lo stesso scramble.
///
/// Se a correzioni finite lo stato noto del cubo non è quello del punto
/// raggiunto (una mossa persa o un cubo girato a mano), le correzioni non
/// bastano e vale il ripiego: lo scramble si scarta, la fase diventa
/// [SessionPhase.scrambleMistake] e l'utente deve risolvere il cubo, o dire
/// con "Cubo risolto" che lo è, per ricominciare con un nuovo scramble (le
/// preferenze si leggono di nuovo). Se il cubo è già risolto si ricomincia
/// subito.
///
/// Se lo scramble non si trova (`generateScramble` fallisce) il tentativo si
/// interrompe per [InterruptionReason.scrambleUnavailable] e la causa resta in
/// [scrambleError] fino al tentativo successivo.
///
/// **Memo ed esecuzione.** Quando l'ultima mossa dello scramble è eseguita
/// l'app controlla che lo stato noto del cubo sia quello dello scramble; se è
/// sconosciuto il tentativo si interrompe, se è diverso lo scramble si scarta
/// come nel ripiego delle correzioni. Altrimenti parte la memo
/// ([SessionPhase.memo]) dall'istante di quella mossa ([memoStartedAt]). La
/// prima mossa del cubo dopo lo scramble è l'inizio dell'esecuzione
/// ([SessionPhase.execution], [executionStartedAt]), come vuole la regola WCA
/// B4a1. Da lì ogni mossa si registra con il suo istante.
///
/// **Fine.** L'utente chiude il tentativo toccando lo schermo
/// ([finishAttempt]), in memo o in esecuzione. L'istante del tocco si legge
/// con `now` (stessa scala degli istanti delle mosse: vedi sotto) e comincia
/// l'attesa di [SessionPhase.ending]: per `lateMovesWait` l'app aspetta le
/// mosse eseguite prima del tocco e arrivate in ritardo per il Bluetooth. Una
/// mossa conta se il suo istante non supera quello del tocco di più di
/// `lateMoveTolerance`; le mosse dopo il tocco non fanno parte del tentativo
/// (lo stato del cubo le segue lo stesso, perché lo tiene il connettore).
/// Finita l'attesa il tentativo si valuta con `AttemptEvaluator` e si salva
/// (vedi "Salvataggio"); poi la fase è [SessionPhase.finished], [attempt] è
/// pronto, [result] dà l'esito e i tempi e [savedAttemptId] l'id del tentativo
/// salvato.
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
/// **Salvataggio.** Finita l'attesa delle mosse in ritardo l'orchestratore
/// valuta il tentativo e lo salva con `repository.saveAttempt`, insieme
/// all'esito. La fase resta [SessionPhase.ending] finché il salvataggio non è
/// finito (qualche millisecondo), poi diventa [SessionPhase.finished] e
/// [savedAttemptId] dà l'id con cui si ritrova il tentativo. Se il salvataggio
/// fallisce il tentativo finisce lo stesso e il risultato si può mostrare:
/// [savedAttemptId] è `null` e la causa è in [saveError], perché la schermata
/// avvisi che il tentativo non è stato salvato. Se invece l'utente annulla o il
/// tentativo si interrompe proprio mentre si salva, il risultato si scarta ma
/// il tentativo già scritto resta nel database.
///
/// **Preferenze.** Quando il cubo è risolto il SessionOrchestrator legge il
/// metodo e lo schema da [MethodConfigService] e l'orientazione dalla funzione
/// `readOrientation`, e le tiene in [preferences] fino alla fine del
/// tentativo; il tentativo salvato ne porta la copia. Di norma
/// `readOrientation` legge `OrientationPreference`, la scelta dell'utente (card
/// #68); senza, vale l'orientazione standard.
/// Nella copia ci sono anche le setup moves e gli algoritmi in uso, che la
/// funzione `readSetupMoves` legge da `SetupMovesPreference` (card #75): la
/// revisione del tentativo usa di norma quelli che l'utente aveva allora (può
/// chiedere quelli attuali, card #83). Senza `readSetupMoves` la copia non li
/// ha (`AttemptPreferences.setupMoves` è null) e valgono i dati di default.
///
/// **Interruzioni.** Un tentativo si interrompe, in qualunque fase tranne
/// [SessionPhase.finished], per uno di questi motivi ([InterruptionReason]):
/// - il cubo si disconnette;
/// - lo stato noto del cubo torna sconosciuto durante lo scramble, la memo,
///   l'esecuzione o l'attesa della fine: il connettore non ha recuperato delle
///   mosse perse (per esempio a cavallo del numero di serie 255-0), il
///   tentativo non sarebbe attendibile e l'app non sa più in che stato sia il
///   cubo. Nelle fasi di attesa dell'avvio lo stato sconosciuto non interrompe:
///   serve solo la conferma;
/// - la schermata lo chiede con [interruptAttempt], perché l'utente l'ha
///   lasciata o l'app è andata in background;
/// - lo scramble non si trova.
///
/// Il tentativo interrotto si scarta e non si salva. La fase torna
/// [SessionPhase.idle]; il motivo resta in [interruption] fino al tentativo
/// successivo ([startAttempt]) o a [cancelAttempt] e arriva su [interruptions],
/// perché la schermata avvisi l'utente. Annullare di proposito con
/// [cancelAttempt] non è un'interruzione e non dà nessun avviso. A tentativo
/// finito niente interrompe più: il risultato resta finché l'utente non
/// annulla o ne avvia un altro.
///
/// Alla disconnessione lo stato noto torna sconosciuto un istante prima che la
/// connessione risulti chiusa. Lo stato si guarda un momento dopo il suo
/// cambiamento (vedi sopra), quando la connessione è già chiusa: il motivo è
/// la disconnessione, una sola volta, e non lo stato sconosciuto.
///
/// **Schermo acceso.** Dall'avvio del tentativo alla sua fine
/// ([SessionPhase.isActive]) l'orchestratore chiede a `screenWakeLock` di
/// tenere acceso lo schermo, e lo lascia spegnere quando il tentativo finisce,
/// si annulla o si interrompe, e con [dispose]. Se il telefono rifiuta la
/// richiesta il tentativo va avanti lo stesso.
///
/// **Quello che non fa.** Non confronta lo stato noto con quello che il cubo
/// manda da solo (la "verifica continua" del piano): se il reset dello stato
/// interno non è riuscito dopo "Cubo risolto", il cubo continua a mandare uno
/// stato diverso da quello vero e ogni avvio verrebbe rifiutato a torto.
/// Durante lo scramble, la memo e l'esecuzione i cambiamenti dello stato del
/// cubo sono le mosse dell'utente e si ignorano, tranne il ritorno a
/// sconosciuto.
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
  /// [screenWakeLock] tiene acceso lo schermo durante il tentativo.
  ///
  /// [repository] salva il tentativo finito.
  ///
  /// [readOrientation] dà l'orientazione scelta dall'utente e [readSetupMoves]
  /// le sue setup moves e i suoi algoritmi: si chiamano una volta per
  /// tentativo, quando il cubo è risolto, e danno la copia delle preferenze
  /// del tentativo. Senza, l'orientazione è quella standard e le setup moves
  /// mancano (valgono quelle di default).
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
    required this._screenWakeLock,
    required this._repository,
    this._lateMovesWait = const Duration(seconds: 1),
    this._lateMoveTolerance = const Duration(milliseconds: 50),
    this._evaluator = const AttemptEvaluator(),
    Orientation Function()? readOrientation,
    SetupMovesData? Function()? readSetupMoves,
  }) : _readOrientation = readOrientation ?? _standardOrientation,
       _readSetupMoves = readSetupMoves ?? _noSetupMoves {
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
  final IScreenWakeLock _screenWakeLock;
  final IUserDataRepository _repository;
  final Duration _lateMovesWait;
  final Duration _lateMoveTolerance;
  final AttemptEvaluator _evaluator;
  final Orientation Function() _readOrientation;
  final SetupMovesData? Function() _readSetupMoves;

  late final StreamSubscription<TrackedCubeState> _stateSubscription;
  late final StreamSubscription<ConnectionStatus> _statusSubscription;
  late final StreamSubscription<TimedMove> _moveSubscription;

  final StreamController<SessionPhase> _changes =
      StreamController<SessionPhase>.broadcast();
  final StreamController<ScrambleGuide> _guideChanges =
      StreamController<ScrambleGuide>.broadcast();
  final StreamController<InterruptionReason> _interruptions =
      StreamController<InterruptionReason>.broadcast();

  SessionPhase _phase = SessionPhase.idle;
  AttemptPreferences? _preferences;
  ScrambleGuide? _guide;
  Object? _scrambleError;
  InterruptionReason? _interruption;

  /// Vero se lo schermo è stato chiesto acceso e non ancora lasciato spegnere.
  bool _screenOn = false;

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
  int? _savedAttemptId;
  Object? _saveError;

  /// Numero del tentativo che si sta salvando, per scartare l'esito di un
  /// salvataggio quando nel frattempo il tentativo è stato tolto. Cresce a
  /// ogni [_clearAttempt].
  int _saveToken = 0;

  /// Vero dopo uno scramble scartato, finché non si torna allo scramble o al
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

  static SetupMovesData? _noSetupMoves() => null;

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
  /// durante lo scramble, giusta (la guida avanza, anche l'ultima), sbagliata
  /// (la guida va fuori strada) o di correzione. Flusso broadcast.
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

  /// L'id con cui il deposito ritrova il tentativo finito, in
  /// [SessionPhase.finished]; `null` negli altri casi e se il salvataggio è
  /// fallito ([saveError]).
  int? get savedAttemptId => _savedAttemptId;

  /// Perché il tentativo finito non si è salvato, se è stato così; `null`
  /// negli altri casi. Si azzera con il tentativo.
  Object? get saveError => _saveError;

  /// Perché non si è trovato lo scramble, se è stato così. Si azzera a ogni
  /// nuovo tentativo.
  Object? get scrambleError => _scrambleError;

  /// Perché l'ultimo tentativo si è interrotto, se è successo. Si azzera a
  /// ogni nuovo tentativo e con [cancelAttempt].
  InterruptionReason? get interruption => _interruption;

  /// Ogni interruzione di un tentativo, con il suo motivo; quando arriva la
  /// fase è già [SessionPhase.idle]. Flusso broadcast.
  Stream<InterruptionReason> get interruptions => _interruptions.stream;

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
    _interruption = null;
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

  /// La schermata chiede di interrompere il tentativo, perché l'utente l'ha
  /// lasciata ([InterruptionReason.leftScreen]) o l'app è andata in background
  /// ([InterruptionReason.appInBackground]). Vale in ogni fase in cui c'è un
  /// tentativo da portare avanti ([SessionPhase.isActive]): il tentativo si
  /// scarta, la fase torna [SessionPhase.idle] e il motivo è in [interruption]
  /// e su [interruptions]. Dà vero se ha interrotto un tentativo; falso se non
  /// c'era niente da interrompere, anche a tentativo finito (per toglierlo c'è
  /// [cancelAttempt]).
  bool interruptAttempt(InterruptionReason reason) {
    if (_disposed || !_phase.isActive) {
      return false;
    }
    _interrupt(reason);
    return true;
  }

  /// Annulla il tentativo, in qualunque fase, e torna a [SessionPhase.idle]:
  /// quello che c'era si scarta, anche un tentativo finito, insieme al motivo
  /// dell'ultima interruzione. Non è un'interruzione e non dà nessun avviso.
  /// Un tentativo finito e già salvato resta nel database. Non fa niente se
  /// non c'è un tentativo.
  void cancelAttempt() {
    _interruption = null;
    _setPhase(SessionPhase.idle);
  }

  /// Smette di ascoltare il [ConnectionManager], ferma l'attesa della fine,
  /// lascia spegnere lo schermo e chiude i flussi di [phaseChanges],
  /// [guideChanges] e [interruptions]. Non chiude la connessione con il cubo.
  Future<void> dispose() async {
    _disposed = true;
    _endTimer?.cancel();
    _endTimer = null;
    if (_screenOn) {
      _screenOn = false;
      await _requestScreen(keepOn: false);
    }
    await _stateSubscription.cancel();
    await _statusSubscription.cancel();
    await _moveSubscription.cancel();
    await _changes.close();
    await _guideChanges.close();
    await _interruptions.close();
  }

  /// Lo stato del cubo o della connessione è cambiato.
  void _onChange() {
    if (_disposed || !_phase.isActive) {
      return;
    }
    if (_manager.status is! Connected) {
      _interrupt(InterruptionReason.disconnected);
      return;
    }
    if (_phase.isStarting) {
      _setPhase(_phaseForCube());
      return;
    }
    if (_manager.cubeState is! KnownCubeState) {
      _interrupt(InterruptionReason.unknownState);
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
        // Dopo la fine dell'attesa (`_endTimer` è null) il tentativo è già
        // completo e si sta salvando: le mosse non si contano più.
        if (_endTimer != null &&
            timed.timestamp <= _tapAt! + _lateMoveTolerance.inMilliseconds) {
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

  /// Dà la mossa alla guida: se è giusta la guida avanza, se è sbagliata va
  /// fuori strada e dà le correzioni. All'ultima mossa dello scramble parte
  /// la memo; eseguita l'ultima correzione si controlla lo stato del cubo.
  void _feed(TimedMove timed) {
    final guide = _guide;
    if (guide == null || guide.isComplete) {
      return;
    }
    final next = guide.follow(timed.move);
    _guide = next;
    _emitGuide(next);
    if (next.isComplete) {
      _completeScramble(next.moves, timed.timestamp);
    } else if (guide.isOffTrack && !next.isOffTrack) {
      _checkAfterCorrections(next);
    }
  }

  /// L'utente ha eseguito l'ultima correzione: se lo stato noto del cubo non è
  /// quello del punto raggiunto le correzioni non sono bastate e lo scramble
  /// si scarta. Se lo stato è sconosciuto non si fa niente: la sua
  /// comunicazione interrompe il tentativo.
  void _checkAfterCorrections(ScrambleGuide guide) {
    final state = _manager.cubeState;
    if (state is KnownCubeState && state.state != guide.reachedState) {
      _failScramble();
    }
  }

  /// L'ultima mossa dello scramble è stata eseguita, all'istante
  /// [timestamp]: se lo stato noto del cubo è quello dello scramble parte la
  /// memo; se è diverso lo scramble si scarta; se è sconosciuto il tentativo
  /// si interrompe.
  void _completeScramble(List<Move> scramble, int timestamp) {
    final state = _manager.cubeState;
    if (state is! KnownCubeState) {
      _interrupt(
        _manager.status is Connected
            ? InterruptionReason.unknownState
            : InterruptionReason.disconnected,
      );
      return;
    }
    if (state.state != CubeState.solved.applyAll(scramble)) {
      _failScramble();
      return;
    }
    _scramble = scramble;
    _memoStartedAt = timestamp;
    _setPhase(SessionPhase.memo);
  }

  /// Le correzioni non hanno riportato il cubo al punto raggiunto, o lo stato
  /// alla fine dello scramble non è quello dello scramble: lo scramble si
  /// scarta e si aspetta che il cubo sia risolto. Se lo è già, si ricomincia
  /// subito.
  void _failScramble() {
    _restarting = true;
    _setPhase(SessionPhase.scrambleMistake);
    _onChange();
  }

  /// L'attesa dopo il tocco è finita: il tentativo è completo. Si valuta e si
  /// salva; la fase resta [SessionPhase.ending] fino alla fine del salvataggio.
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
    unawaited(_saveAndFinish(attempt, _evaluator.evaluate(attempt)));
  }

  /// Salva il tentativo con il suo esito e poi lo dà per finito, con l'id
  /// del salvataggio o con la causa dell'errore. Se nel frattempo il tentativo
  /// è stato tolto (annullato, interrotto, [dispose]) il risultato si scarta.
  Future<void> _saveAndFinish(Attempt attempt, AttemptResult result) async {
    final token = _saveToken;
    int? id;
    Object? error;
    try {
      id = await _repository.saveAttempt(attempt, result.outcome);
    } catch (caught) {
      error = caught;
    }
    if (_disposed || token != _saveToken || _phase != SessionPhase.ending) {
      return;
    }
    _attempt = attempt;
    _result = result;
    _savedAttemptId = id;
    _saveError = error;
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
    _setScreenOn(next.isActive);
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

  /// Interrompe il tentativo per [reason]: lo scarta, torna a
  /// [SessionPhase.idle] e lo comunica. Si chiama solo con un tentativo in
  /// corso. Il motivo si imposta prima del cambio di fase, così chi legge
  /// [interruption] alla comunicazione della fase lo trova già.
  void _interrupt(InterruptionReason reason) {
    _interruption = reason;
    _setPhase(SessionPhase.idle);
    if (!_interruptions.isClosed) {
      _interruptions.add(reason);
    }
  }

  /// Accende o lascia spegnere lo schermo, ma solo se serve un cambiamento.
  /// Dopo [dispose] non si accende più.
  void _setScreenOn(bool keepOn) {
    final wanted = keepOn && !_disposed;
    if (wanted == _screenOn) {
      return;
    }
    _screenOn = wanted;
    unawaited(_requestScreen(keepOn: wanted));
  }

  /// Fa la richiesta allo schermo. Se fallisce non si fa niente: il blocco è
  /// una comodità e il tentativo non ne dipende.
  Future<void> _requestScreen({required bool keepOn}) async {
    try {
      await (keepOn ? _screenWakeLock.enable() : _screenWakeLock.disable());
    } catch (_) {
      // Il sistema può rifiutare o togliere il blocco in qualunque momento.
    }
  }

  /// Scarta le preferenze e tutto ciò che il tentativo ha raccolto, e ferma
  /// l'attesa della fine. Un salvataggio ancora in corso non darà più nessun
  /// risultato.
  void _clearAttempt() {
    _saveToken++;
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
    _savedAttemptId = null;
    _saveError = null;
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
      _interrupt(InterruptionReason.scrambleUnavailable);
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
      setupMoves: _readSetupMoves(),
    );
  }
}
