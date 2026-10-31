import 'dart:async';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// Connessione finta al cubo, per i test dei casi d'uso e dei presenter.
///
/// Si comporta come SmartCubeConnector nei punti che contano per chi la usa:
/// lo stato noto parte sconosciuto, `setKnownState` lo rende noto e ogni
/// disconnessione lo riporta a sconosciuto. Il test la pilota con [findCube],
/// [failSearch], [emitMove], [emitBattery] e [dropConnection], decide come
/// risponde con [connectGate], [connectFailure], [proposedState],
/// [proposedStateGate] e [proposedStateFailure], decide come finisce il reset
/// dello stato interno con [resetGate] e [resetFailure], e controlla cosa le è
/// stato chiesto con [calls].
class FakeCubeConnection implements ICubeConnection {
  /// Se non è null, `connect` resta in attesa finché il test lo completa: serve
  /// a osservare la connessione "in corso".
  Completer<void>? connectGate;

  /// Se non è null, `connect` lancia questo errore, dopo l'attesa di
  /// [connectGate].
  Object? connectFailure;

  /// Lo stato che `requestProposedState` restituisce.
  CubeState proposedState = CubeState.solved;

  /// Se non è null, `requestProposedState` resta in attesa finché il test lo
  /// completa: serve a osservare la richiesta "in corso".
  Completer<void>? proposedStateGate;

  /// Se non è null, `requestProposedState` lancia questo errore, dopo l'attesa
  /// di [proposedStateGate].
  CubeConnectionException? proposedStateFailure;

  /// Se non è null, `resetInternalState` resta in attesa finché il test lo
  /// completa: serve a osservare il reset "in corso".
  Completer<void>? resetGate;

  /// Se non è null, `resetInternalState` lancia questo errore, dopo l'attesa
  /// di [resetGate].
  CubeConnectionException? resetFailure;

  /// Le chiamate ricevute, nell'ordine: `findCubes`, `connect <nome>`,
  /// `disconnect`, `requestProposedState`, `setKnownState`, `setStateUnknown`,
  /// `resetInternalState`, `requestBattery`.
  final List<String> calls = [];

  /// Vero finché qualcuno ascolta il flusso di `findCubes`.
  bool isSearching = false;

  TrackedCubeState _state = const UnknownCubeState();

  late final StreamController<FoundCube> _found =
      StreamController<FoundCube>.broadcast(
        onListen: () {
          isSearching = true;
        },
        onCancel: () {
          isSearching = false;
        },
      );

  final StreamController<TrackedCubeState> _stateChanges =
      StreamController<TrackedCubeState>.broadcast();
  final StreamController<TimedMove> _moves =
      StreamController<TimedMove>.broadcast();
  final StreamController<int> _batteryLevels =
      StreamController<int>.broadcast();
  final StreamController<void> _disconnections =
      StreamController<void>.broadcast();

  /// Fa trovare [cube] a chi sta ascoltando la ricerca.
  void findCube(FoundCube cube) => _found.add(cube);

  /// Fa arrivare [error] a chi sta ascoltando la ricerca, come quando il
  /// Bluetooth è spento o i permessi mancano.
  void failSearch(Object error) => _found.addError(error);

  /// Fa arrivare [move] a chi ascolta le mosse.
  void emitMove(TimedMove move) => _moves.add(move);

  /// Fa arrivare [level] a chi ascolta la batteria.
  void emitBattery(int level) => _batteryLevels.add(level);

  /// Simula il cubo che chiude la connessione per conto suo.
  void dropConnection() {
    _setState(const UnknownCubeState());
    _disconnections.add(null);
  }

  @override
  Stream<FoundCube> findCubes() {
    calls.add('findCubes');
    return _found.stream;
  }

  @override
  Future<void> connect(FoundCube cube) async {
    calls.add('connect ${cube.name}');
    final gate = connectGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = connectFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Future<void> disconnect() async {
    calls.add('disconnect');
    dropConnection();
  }

  @override
  Future<CubeState> requestProposedState() async {
    calls.add('requestProposedState');
    final gate = proposedStateGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = proposedStateFailure;
    if (failure != null) {
      throw failure;
    }
    return proposedState;
  }

  @override
  TrackedCubeState get state => _state;

  @override
  Stream<TrackedCubeState> get stateChanges => _stateChanges.stream;

  @override
  void setKnownState(CubeState state) {
    calls.add('setKnownState');
    _setState(KnownCubeState(state));
  }

  @override
  void setStateUnknown() {
    calls.add('setStateUnknown');
    _setState(const UnknownCubeState());
  }

  @override
  Future<void> resetInternalState() async {
    calls.add('resetInternalState');
    final gate = resetGate;
    if (gate != null) {
      await gate.future;
    }
    final failure = resetFailure;
    if (failure != null) {
      throw failure;
    }
  }

  @override
  Stream<TimedMove> get moves => _moves.stream;

  @override
  Future<void> requestBattery() async {
    calls.add('requestBattery');
  }

  @override
  Stream<int> get batteryLevels => _batteryLevels.stream;

  @override
  Stream<void> get disconnections => _disconnections.stream;

  void _setState(TrackedCubeState newState) {
    if (newState == _state) {
      return;
    }
    _state = newState;
    _stateChanges.add(newState);
  }
}
