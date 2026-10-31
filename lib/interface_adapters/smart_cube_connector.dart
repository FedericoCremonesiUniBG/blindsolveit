import 'dart:async';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// Realizza [ICubeConnection] sopra un [ICubeDriver].
///
/// Il driver parla con il cubo di una marca precisa; il connector aggiunge ciò
/// che non dipende dalla marca: l'istante di ogni mossa, lo stato del cubo
/// che l'app tiene aggiornato mossa dopo mossa, la risposta alla richiesta
/// dello stato proposto e le notifiche di disconnessione.
///
/// Lo stato parte sconosciuto e torna tale a ogni disconnessione. Diventa noto
/// solo con [setKnownState]; da lì ogni mossa lo aggiorna. Lo stato che il
/// cubo manda da solo non lo modifica mai: va prima proposto all'utente.
class SmartCubeConnector implements ICubeConnection {
  /// Crea il connector e si mette in ascolto degli eventi di [driver].
  ///
  /// [clock] restituisce l'istante corrente in millisecondi ed è usato per
  /// datare le mosse. Senza [clock] conta il tempo trascorso dalla creazione
  /// del connector; conta solo la differenza tra due istanti. La data è quella
  /// di arrivo sul telefono: la correzione con l'orologio del cubo è prevista
  /// nella card #37.
  ///
  /// [stateTimeout] è l'attesa massima della risposta del cubo a
  /// [requestProposedState]. Senza, l'attesa è di 5 secondi: sul Samsung S24
  /// la risposta è arrivata sempre prima (prova della card #34).
  SmartCubeConnector(
    this._driver, {
    int Function()? clock,
    Duration? stateTimeout,
  }) : _clock = clock ?? _stopwatchClock(),
       _stateTimeout = stateTimeout ?? _defaultStateTimeout {
    _subscription = _driver.events.listen(_onEvent);
  }

  static const Duration _defaultStateTimeout = Duration(seconds: 5);

  final ICubeDriver _driver;
  final int Function() _clock;
  final Duration _stateTimeout;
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

  @override
  void setKnownState(CubeState state) => _setState(KnownCubeState(state));

  @override
  void setStateUnknown() => _setState(const UnknownCubeState());

  @override
  Future<void> resetInternalState() => _driver.resetState();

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
      case MoveReceived(:final move):
        _onMove(move);
      case StateReceived(:final state):
        _onStateReceived(state);
      case BatteryReceived(:final level):
        _batteryLevels.add(level);
      case DisconnectionDetected():
        _onDisconnection();
    }
  }

  /// Lo stato si aggiorna prima di comunicare la mossa, così chi riceve la
  /// mossa trova già lo stato che la include.
  void _onMove(Move move) {
    final timestamp = _clock();
    final current = _state;
    if (current is KnownCubeState) {
      _setState(KnownCubeState(current.state.apply(move)));
    }
    _moves.add(TimedMove(move, timestamp));
  }

  /// Lo stato serve solo se c'è una richiesta in attesa. Quello che il cubo
  /// manda da solo, senza richiesta, viene ignorato. Il numero di serie dello
  /// stato non è ancora usato.
  void _onStateReceived(CubeState state) {
    final pending = _pendingProposal;
    if (pending != null && !pending.isCompleted) {
      pending.complete(state);
    }
  }

  void _onDisconnection() {
    _setState(const UnknownCubeState());
    final pending = _pendingProposal;
    if (pending != null && !pending.isCompleted) {
      pending.complete(null);
    }
    _disconnections.add(null);
  }
}
