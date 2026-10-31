import 'dart:async';

import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// Driver finto per i test: simula un cubo senza Bluetooth.
///
/// Il test lo pilota con [findCube], [emit] e [dropConnection], decide come
/// risponde con [stateReply], [historyReply], [resetReply], [connectFailure] e
/// [historyFailure], e controlla cosa gli è stato chiesto con [calls].
class FakeCubeDriver implements ICubeDriver {
  /// Se non è null, ogni `requestState` fa arrivare questo evento.
  StateReceived? stateReply;

  /// Se non è null, ogni `requestMoveHistory` fa arrivare queste mosse.
  List<HistoryMove>? historyReply;

  /// Se non è null, ogni `resetState` fa arrivare questo evento, come il cubo
  /// che dopo il reset manda il suo nuovo stato.
  StateReceived? resetReply;

  /// Se non è null, `connect` lancia questa eccezione.
  CubeConnectionException? connectFailure;

  /// Se non è null, `requestMoveHistory` lancia questa eccezione.
  CubeConnectionException? historyFailure;

  /// Le chiamate ricevute, nell'ordine: `scan`, `connect <nome>`,
  /// `disconnect`, `requestState`, `requestBattery`,
  /// `requestMoveHistory <ultimo numero di serie> <quante>`, `resetState`.
  final List<String> calls = [];

  /// Vero finché qualcuno ascolta il flusso di `scan`.
  bool isScanning = false;

  /// Vero dopo una `connect` riuscita e fino alla disconnessione.
  bool isConnected = false;

  late final StreamController<FoundCube> _found =
      StreamController<FoundCube>.broadcast(
        onListen: () {
          isScanning = true;
        },
        onCancel: () {
          isScanning = false;
        },
      );

  final StreamController<CubeDriverEvent> _events =
      StreamController<CubeDriverEvent>.broadcast();

  /// Fa trovare [cube] a chi sta ascoltando la scansione.
  void findCube(FoundCube cube) => _found.add(cube);

  /// Fa arrivare [event] a chi ascolta gli eventi del cubo.
  void emit(CubeDriverEvent event) => _events.add(event);

  /// Simula il cubo che chiude la connessione per conto suo.
  void dropConnection() {
    isConnected = false;
    emit(const DisconnectionDetected());
  }

  @override
  Stream<FoundCube> scan() {
    calls.add('scan');
    return _found.stream;
  }

  @override
  Future<void> connect(FoundCube cube) async {
    calls.add('connect ${cube.name}');
    final failure = connectFailure;
    if (failure != null) {
      throw failure;
    }
    isConnected = true;
  }

  @override
  Future<void> disconnect() async {
    calls.add('disconnect');
    if (isConnected) {
      dropConnection();
    }
  }

  @override
  Stream<CubeDriverEvent> get events => _events.stream;

  @override
  Future<void> requestState() async {
    calls.add('requestState');
    final reply = stateReply;
    if (reply != null) {
      emit(reply);
    }
  }

  @override
  Future<void> requestBattery() async {
    calls.add('requestBattery');
  }

  @override
  Future<void> requestMoveHistory({
    required int newestSerial,
    required int count,
  }) async {
    calls.add('requestMoveHistory $newestSerial $count');
    final failure = historyFailure;
    if (failure != null) {
      throw failure;
    }
    final reply = historyReply;
    if (reply != null) {
      emit(MoveHistoryReceived(reply));
    }
  }

  @override
  Future<void> resetState() async {
    calls.add('resetState');
    final reply = resetReply;
    if (reply != null) {
      emit(reply);
    }
  }
}
