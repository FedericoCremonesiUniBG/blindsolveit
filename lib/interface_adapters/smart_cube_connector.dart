import 'dart:async';

import 'package:blindsolveit/entities/cube_clock_window.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// Una mossa arrivata dal cubo, con il suo numero di serie, l'istante in cui
/// è arrivata sul telefono e, se c'è, quello della mossa sull'orologio del
/// cubo. Le mosse recuperate dalla cronologia non hanno l'istante del cubo, e
/// il loro istante di arrivo è una stima.
class _ArrivedMove {
  const _ArrivedMove(
    this.serial,
    this.move,
    this.arrival, {
    this.cubeTimestamp,
  });

  final int serial;
  final Move move;
  final int arrival;
  final int? cubeTimestamp;
}

/// Il recupero in corso di mosse perse, in attesa della cronologia del cubo.
class _Recovery {
  _Recovery({required this.first, required this.newest, required this.waiting});

  /// Numero di serie della prima mossa persa e dell'ultima, senza passare
  /// per lo 0: `first` non supera mai `newest`.
  final int first;
  final int newest;

  /// Le mosse arrivate mentre si aspetta la cronologia, in ordine di arrivo.
  /// Si comunicano dopo quelle recuperate.
  final List<_ArrivedMove> waiting;

  /// Scatta se la cronologia non arriva in tempo.
  Timer? timer;
}

/// Realizza [ICubeConnection] sopra un [ICubeDriver].
///
/// Il driver parla con il cubo di una marca precisa; il connector aggiunge ciò
/// che non dipende dalla marca: l'istante di ogni mossa, lo stato del cubo
/// che l'app tiene aggiornato mossa dopo mossa, la risposta alla richiesta
/// dello stato proposto, il recupero delle mosse perse e le notifiche di
/// disconnessione.
///
/// L'istante di una mossa viene dall'orologio del cubo, regolare ma non
/// allineato con quello del telefono: una [CubeClockWindow] lo porta sulla
/// scala del telefono usando le mosse più recenti. Si ricomincia da capo a
/// ogni disconnessione e a ogni reset dello stato interno. Gli istanti
/// comunicati non diminuiscono mai.
///
/// Lo stato parte sconosciuto e torna tale a ogni disconnessione. Diventa noto
/// solo con [setKnownState]; da lì ogni mossa lo aggiorna. Lo stato che il
/// cubo manda da solo non lo modifica mai: va prima proposto all'utente.
///
/// Ogni mossa ha un numero di serie progressivo (da 0 a 255, poi riparte da
/// 0). Se tra due mosse mancano dei numeri, o se lo stato che il cubo manda da
/// solo è più avanti dell'ultima mossa ricevuta, alcune mosse si sono perse
/// per strada. Il connector le chiede al cubo, che ricorda le ultime mosse, e
/// le comunica nel loro ordine prima di quelle arrivate dopo. Se non riesce
/// (cronologia mancante, troppe mosse perse, richiesta fallita) lo stato torna
/// sconosciuto, perché non è più sicuro.
class SmartCubeConnector implements ICubeConnection {
  /// Crea il connector e si mette in ascolto degli eventi di [driver].
  ///
  /// [clock] restituisce l'istante corrente del telefono in millisecondi. Serve
  /// a leggere l'arrivo di ogni mossa e a misurare il silenzio dopo l'ultima.
  /// Senza [clock] conta il tempo trascorso dalla creazione del connector con
  /// un orologio monotono (`Stopwatch`), che non salta se cambia l'ora del
  /// telefono; conta solo la differenza tra due istanti. Le mosse recuperate
  /// dalla cronologia non hanno né l'istante di arrivo né quello del cubo: il
  /// loro è una stima, distribuita in parti uguali tra la mossa prima e quella
  /// dopo.
  ///
  /// [stateTimeout] è l'attesa massima della risposta del cubo a
  /// [requestProposedState]. Senza, l'attesa è di 5 secondi: sul Samsung S24
  /// la risposta è arrivata sempre prima (prova della card #34).
  ///
  /// [historyTimeout] è l'attesa massima della cronologia delle mosse perse.
  /// Senza, l'attesa è di 2 secondi: sul Samsung S24 la risposta è arrivata in
  /// meno di un quarto di secondo (prova della card #35).
  SmartCubeConnector(
    this._driver, {
    int Function()? clock,
    Duration? stateTimeout,
    Duration? historyTimeout,
  }) : _clock = clock ?? _stopwatchClock(),
       _stateTimeout = stateTimeout ?? _defaultStateTimeout,
       _historyTimeout = historyTimeout ?? _defaultHistoryTimeout {
    _subscription = _driver.events.listen(_onEvent);
  }

  static const Duration _defaultStateTimeout = Duration(seconds: 5);
  static const Duration _defaultHistoryTimeout = Duration(seconds: 2);

  /// Il massimo di mosse perse che si recuperano: quelle che il cubo manda con
  /// sicurezza in un solo pacchetto (prova della card #35). Con più mosse
  /// perse lo stato diventa sconosciuto.
  static const int _maxLostMoves = 16;

  /// Lo stato arriva circa una volta al secondo, anche a cubo fermo, e di
  /// solito dopo la notifica della mossa che include. Un numero di serie
  /// avanti rispetto all'ultima mossa conta come mossa persa solo dopo questo
  /// silenzio, in millisecondi, per non confondere una mossa ancora in arrivo
  /// con una persa.
  static const int _quietMilliseconds = 500;

  final ICubeDriver _driver;
  final int Function() _clock;
  final Duration _stateTimeout;
  final Duration _historyTimeout;
  late final StreamSubscription<CubeDriverEvent> _subscription;

  final StreamController<TimedMove> _moves =
      StreamController<TimedMove>.broadcast();
  final StreamController<TrackedCubeState> _stateChanges =
      StreamController<TrackedCubeState>.broadcast();
  final StreamController<int> _batteryLevels =
      StreamController<int>.broadcast();
  final StreamController<void> _disconnections =
      StreamController<void>.broadcast();

  TrackedCubeState _state = const UnknownCubeState();

  /// La richiesta di stato in attesa di risposta, se ce n'è una.
  Completer<CubeState?>? _pendingProposal;

  /// Numero di serie dell'ultima mossa già contata, o null se ancora non lo
  /// si conosce (dopo la connessione si impara dalla prima mossa o dal primo
  /// stato).
  int? _lastSerial;

  /// Istante di arrivo sul telefono dell'ultima mossa comunicata.
  int? _lastArrival;

  /// Istante, già corretto, dell'ultima mossa comunicata.
  int? _lastMoveTimestamp;

  /// Le ultime mosse con i due istanti, per portare l'orologio del cubo su
  /// quello del telefono.
  final CubeClockWindow _clockWindow = CubeClockWindow();

  /// Il recupero di mosse perse in corso, se ce n'è uno.
  _Recovery? _recovery;

  static int Function() _stopwatchClock() {
    final stopwatch = Stopwatch()..start();
    return () => stopwatch.elapsedMilliseconds;
  }

  @override
  Stream<FoundCube> findCubes() => _driver.scan();

  @override
  Future<void> connect(FoundCube cube) async {
    await _driver.connect(cube);
    _setState(const UnknownCubeState());
  }

  @override
  Future<void> disconnect() => _driver.disconnect();

  @override
  Future<CubeState> requestProposedState() async {
    final pending = Completer<CubeState?>();
    _pendingProposal = pending;
    try {
      await _driver.requestState();
      final proposed = await pending.future.timeout(
        _stateTimeout,
        onTimeout: () => null,
      );
      if (proposed == null) {
        throw const CubeConnectionException(
          'Stato del cubo non ricevuto: nessuna risposta o cubo disconnesso',
        );
      }
      return proposed;
    } finally {
      if (identical(_pendingProposal, pending)) {
        _pendingProposal = null;
      }
    }
  }

  @override
  TrackedCubeState get state => _state;

  @override
  Stream<TrackedCubeState> get stateChanges => _stateChanges.stream;

  /// Se era in corso il recupero di mosse perse lo chiude: lo stato che
  /// l'utente conferma è quello del cubo adesso, che le include già. Le mosse
  /// arrivate nel frattempo si comunicano, ma non cambiano lo stato noto.
  @override
  void setKnownState(CubeState state) {
    final recovery = _recovery;
    if (recovery != null) {
      _endRecovery();
      _lastSerial = recovery.newest;
      recovery.waiting.forEach(_handleMove);
    }
    _setState(KnownCubeState(state));
  }

  @override
  void setStateUnknown() => _setState(const UnknownCubeState());

  /// Dopo il reset il cubo potrebbe numerare le mosse da capo (non è stato
  /// verificato): il connector dimentica i numeri di serie e li impara di
  /// nuovo dalla prossima mossa o dal prossimo stato, così la nuova
  /// numerazione non sembra un insieme di mosse perse. Lo fa prima di mandare
  /// il comando, perché la risposta del cubo può arrivare prima che l'invio
  /// sia finito. Anche l'orologio del cubo potrebbe ripartire: la finestra per
  /// la correzione si svuota. Lo stato noto non cambia: lo imposta
  /// [setKnownState].
  @override
  Future<void> resetInternalState() async {
    _lastSerial = null;
    _lastArrival = null;
    _lastMoveTimestamp = null;
    _clockWindow.clear();
    await _driver.resetState();
  }

  @override
  Stream<TimedMove> get moves => _moves.stream;

  @override
  Future<void> requestBattery() => _driver.requestBattery();

  @override
  Stream<int> get batteryLevels => _batteryLevels.stream;

  @override
  Stream<void> get disconnections => _disconnections.stream;

  /// Smette di ascoltare il driver e chiude i flussi. Non chiude la
  /// connessione con il cubo: per quella c'è [disconnect].
  Future<void> dispose() async {
    _endRecovery();
    await _subscription.cancel();
    await _moves.close();
    await _stateChanges.close();
    await _batteryLevels.close();
    await _disconnections.close();
  }

  /// Cambia lo stato e lo comunica, ma solo se è diverso da quello attuale.
  void _setState(TrackedCubeState newState) {
    if (newState == _state) {
      return;
    }
    _state = newState;
    _stateChanges.add(newState);
  }

  void _onEvent(CubeDriverEvent event) {
    switch (event) {
      case MoveReceived(:final serial, :final move, :final cubeTimestamp):
        final arrived = _ArrivedMove(
          serial & 0xFF,
          move,
          _clock(),
          cubeTimestamp: cubeTimestamp,
        );
        _handleMove(arrived);
      case MoveHistoryReceived(:final moves):
        _onHistory(moves);
      case StateReceived(:final serial, :final state):
        _onStateReceived(serial & 0xFF, state);
      case BatteryReceived(:final level):
        _batteryLevels.add(level);
      case DisconnectionDetected():
        _onDisconnection();
    }
  }

  /// Smista una mossa arrivata dal cubo secondo il suo numero di serie: se è
  /// la successiva all'ultima si comunica; se manca qualcosa in mezzo parte il
  /// recupero; se è già stata contata si ignora. Durante un recupero la mossa
  /// aspetta in coda.
  void _handleMove(_ArrivedMove arrived) {
    final recovery = _recovery;
    if (recovery != null) {
      recovery.waiting.add(arrived);
      return;
    }
    final last = _lastSerial;
    if (last == null) {
      _deliver(arrived);
      return;
    }
    final step = (arrived.serial - last) & 0xFF;
    if (step == 1) {
      _deliver(arrived);
    } else if (step > 1 && step <= 128) {
      _startRecovery(
        first: (last + 1) & 0xFF,
        newest: (arrived.serial - 1) & 0xFF,
        waiting: [arrived],
      );
    }
    // Con un passo di 0 o di più di 128 la mossa è già stata contata (il cubo
    // la rimanda o arriva in ritardo): si ignora.
  }

  /// Lo stato si aggiorna prima di comunicare la mossa, così chi riceve la
  /// mossa trova già lo stato che la include.
  void _deliver(_ArrivedMove arrived) {
    final timestamp = _timestampOf(arrived);
    _lastSerial = arrived.serial;
    _lastArrival = arrived.arrival;
    _lastMoveTimestamp = timestamp;
    final current = _state;
    if (current is KnownCubeState) {
      _setState(KnownCubeState(current.state.apply(arrived.move)));
    }
    _moves.add(TimedMove(arrived.move, timestamp));
  }

  /// L'istante da comunicare per una mossa. Se ha l'istante del cubo, entra
  /// nella finestra e l'istante è quello corretto: la finestra vede solo le
  /// mosse comunicate, non quelle ignorate perché già contate. Senza (mossa
  /// recuperata) è la stima di arrivo. In ogni caso non è minore dell'istante
  /// dell'ultima mossa comunicata: la media dei ritardi, dopo una pausa del
  /// Bluetooth, può dare per un momento istanti che tornano indietro.
  int _timestampOf(_ArrivedMove arrived) {
    final cubeTimestamp = arrived.cubeTimestamp;
    var timestamp = arrived.arrival;
    if (cubeTimestamp != null) {
      timestamp = _clockWindow.add(
        cubeTimestamp: cubeTimestamp,
        phoneTimestamp: arrived.arrival,
      );
    }
    final last = _lastMoveTimestamp;
    if (last != null && timestamp < last) {
      return last;
    }
    return timestamp;
  }

  /// Avvia il recupero delle mosse con numero di serie da [first] a [newest],
  /// mettendo in coda [waiting]. Se sono troppe, o se il tratto passa per lo
  /// 0, non si recupera.
  void _startRecovery({
    required int first,
    required int newest,
    required List<_ArrivedMove> waiting,
  }) {
    final count = newest - first + 1;
    if (count < 1 || count > _maxLostMoves) {
      _loseMoves(newest, waiting);
      return;
    }
    final recovery = _Recovery(first: first, newest: newest, waiting: waiting);
    recovery.timer = Timer(_historyTimeout, _giveUp);
    _recovery = recovery;
    unawaited(_requestHistory(recovery, count));
  }

  Future<void> _requestHistory(_Recovery recovery, int count) async {
    try {
      await _driver.requestMoveHistory(
        newestSerial: recovery.newest,
        count: count,
      );
    } on CubeConnectionException {
      if (identical(_recovery, recovery)) {
        _giveUp();
      }
    }
  }

  /// La cronologia è arrivata: se contiene tutte le mosse perse si
  /// comunicano, datate in modo stimato, e poi si smaltisce la coda.
  void _onHistory(List<HistoryMove> history) {
    final recovery = _recovery;
    if (recovery == null) {
      return;
    }
    final bySerial = <int, Move>{
      for (final item in history) item.serial: item.move,
    };
    final lost = <Move>[];
    for (var serial = recovery.first; serial <= recovery.newest; serial++) {
      final move = bySerial[serial];
      if (move == null) {
        _giveUp();
        return;
      }
      lost.add(move);
    }
    _endRecovery();

    final waiting = recovery.waiting;
    final arrival = waiting.isEmpty ? _clock() : waiting.first.arrival;
    final before = _lastMoveTimestamp ?? arrival;
    final after = arrival < before ? before : arrival;
    final span = after - before;
    for (var i = 0; i < lost.length; i++) {
      final timestamp = before + span * (i + 1) ~/ (lost.length + 1);
      final serial = (recovery.first + i) & 0xFF;
      _deliver(_ArrivedMove(serial, lost[i], timestamp));
    }
    waiting.forEach(_handleMove);
  }

  /// Si rinuncia al recupero (tempo scaduto, richiesta fallita, cronologia
  /// incompleta): le mosse perse restano ignote e lo stato non è più sicuro.
  void _giveUp() {
    final recovery = _recovery;
    if (recovery == null) {
      return;
    }
    _endRecovery();
    _loseMoves(recovery.newest, recovery.waiting);
  }

  /// Dà per perse le mosse fino al numero di serie [newest]: lo stato
  /// diventa sconosciuto e si comunicano le mosse in coda [waiting].
  void _loseMoves(int newest, List<_ArrivedMove> waiting) {
    _setState(const UnknownCubeState());
    _lastSerial = newest;
    waiting.forEach(_handleMove);
  }

  void _endRecovery() {
    _recovery?.timer?.cancel();
    _recovery = null;
  }

  /// Lo stato serve a chi lo ha chiesto, se c'è una richiesta in attesa.
  /// Quello che il cubo manda da solo, senza richiesta, non cambia lo stato
  /// noto; serve però a capire se mancano mosse in coda.
  void _onStateReceived(int serial, CubeState state) {
    final pending = _pendingProposal;
    if (pending != null && !pending.isCompleted) {
      pending.complete(state);
    }
    _checkForLostTail(serial);
  }

  /// Se il numero di serie dello stato è più avanti dell'ultima mossa
  /// ricevuta, e da un po' non arrivano mosse, l'ultima o le ultime mosse si
  /// sono perse: nessuna mossa seguente lo rivelerebbe. Il numero 0 si
  /// ignora, come fa la libreria di riferimento (gan-web-bluetooth).
  void _checkForLostTail(int serial) {
    if (serial == 0) {
      return;
    }
    final last = _lastSerial;
    if (last == null) {
      _lastSerial = serial;
      return;
    }
    if (_recovery != null) {
      return;
    }
    final step = (serial - last) & 0xFF;
    if (step == 0 || step > 128) {
      return;
    }
    final lastArrival = _lastArrival;
    if (lastArrival != null && _clock() - lastArrival < _quietMilliseconds) {
      return;
    }
    _startRecovery(first: (last + 1) & 0xFF, newest: serial, waiting: []);
  }

  void _onDisconnection() {
    _endRecovery();
    _lastSerial = null;
    _lastArrival = null;
    _lastMoveTimestamp = null;
    _clockWindow.clear();
    _setState(const UnknownCubeState());
    final pending = _pendingProposal;
    if (pending != null && !pending.isCompleted) {
      pending.complete(null);
    }
    _disconnections.add(null);
  }
}
