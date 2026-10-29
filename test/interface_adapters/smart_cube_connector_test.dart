import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/interface_adapters/smart_cube_connector.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../fixtures/fake_cube_driver.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _r = Move(Face.right, Turn.clockwise);
const _rPrime = Move(Face.right, Turn.counterclockwise);
const _u = Move(Face.up, Turn.clockwise);

const _solved = KnownCubeState(CubeState.solved);
const _unknown = UnknownCubeState();

/// Lascia passare gli eventi in coda: i flussi broadcast li consegnano un
/// momento dopo che sono stati emessi.
Future<void> _settle() => Future<void>.delayed(Duration.zero);

/// Raccoglie in una lista ciò che arriva su [stream] da questo momento.
List<T> _collect<T>(Stream<T> stream) {
  final items = <T>[];
  stream.listen(items.add);
  return items;
}

/// L'evento del driver per una mossa, con numero di serie e orologio del cubo
/// che questi test non guardano.
MoveReceived _moveEvent(Move move) {
  return MoveReceived(serial: 0, move: move, cubeTimestamp: 0);
}

void main() {
  late FakeCubeDriver driver;
  late int now;
  late SmartCubeConnector connector;

  setUp(() {
    driver = FakeCubeDriver();
    now = 0;
    connector = SmartCubeConnector(
      driver,
      clock: () => now,
      stateTimeout: const Duration(milliseconds: 50),
    );
    addTearDown(connector.dispose);
  });

  group('ricerca', () {
    test('findCubes passa i cubi trovati dal driver', () async {
      final found = _collect(connector.findCubes());

      driver.findCube(_cube);
      await _settle();

      expect(found, [_cube]);
      expect(driver.isScanning, isTrue);
    });
  });

  group('connessione', () {
    test('connect inoltra la richiesta al driver', () async {
      await connector.connect(_cube);

      expect(driver.calls, ['connect GANi4_prova']);
      expect(connector.state, _unknown);
    });

    test('una connessione fallita lancia CubeConnectionException', () async {
      driver.connectFailure = const CubeConnectionException('cubo occupato');

      await expectLater(
        connector.connect(_cube),
        throwsA(isA<CubeConnectionException>()),
      );
    });

    test('disconnect chiude la connessione del driver', () async {
      await connector.connect(_cube);
      await connector.disconnect();

      expect(driver.calls, ['connect GANi4_prova', 'disconnect']);
    });
  });

  group('stato noto', () {
    test("all'inizio lo stato è sconosciuto", () {
      expect(connector.state, _unknown);
    });

    test('setKnownState rende lo stato noto e lo comunica', () async {
      final changes = _collect(connector.stateChanges);

      connector.setKnownState(CubeState.solved);
      await _settle();

      expect(connector.state, _solved);
      expect(connector.state.isSolved, isTrue);
      expect(changes, [_solved]);
    });

    test('uno stato impostato due volte è comunicato una volta', () async {
      final changes = _collect(connector.stateChanges);

      connector.setKnownState(CubeState.solved);
      connector.setKnownState(CubeState.solved);
      await _settle();

      expect(changes, [_solved]);
    });

    test('setStateUnknown torna a sconosciuto e lo comunica', () async {
      connector.setKnownState(CubeState.solved);
      final changes = _collect(connector.stateChanges);

      connector.setStateUnknown();
      await _settle();

      expect(connector.state, _unknown);
      expect(changes, [_unknown]);
    });
  });

  group('mosse', () {
    test("ogni mossa arriva con l'istante in cui è stata ricevuta", () async {
      final moves = _collect(connector.moves);

      now = 1000;
      driver.emit(_moveEvent(_r));
      await _settle();
      now = 1450;
      driver.emit(_moveEvent(_u));
      await _settle();

      expect(moves, [const TimedMove(_r, 1000), const TimedMove(_u, 1450)]);
    });

    test('con lo stato noto ogni mossa lo aggiorna', () async {
      final changes = _collect(connector.stateChanges);
      connector.setKnownState(CubeState.solved);

      driver
        ..emit(_moveEvent(_r))
        ..emit(_moveEvent(_u));
      await _settle();

      final afterR = CubeState.solved.apply(_r);
      final afterRU = afterR.apply(_u);
      expect(connector.state, KnownCubeState(afterRU));
      expect(changes, [
        _solved,
        KnownCubeState(afterR),
        KnownCubeState(afterRU),
      ]);
    });

    test('una mossa seguita dalla sua inversa riporta al risolto', () async {
      connector.setKnownState(CubeState.solved);

      driver
        ..emit(_moveEvent(_r))
        ..emit(_moveEvent(_rPrime));
      await _settle();

      expect(connector.state.isSolved, isTrue);
    });

    test('con lo stato sconosciuto le mosse arrivano ma lo stato no', () async {
      final moves = _collect(connector.moves);
      final changes = _collect(connector.stateChanges);

      driver.emit(_moveEvent(_r));
      await _settle();

      expect(moves, hasLength(1));
      expect(connector.state, _unknown);
      expect(changes, isEmpty);
    });
  });

  group('stato proposto', () {
    test('requestProposedState restituisce lo stato del cubo', () async {
      final proposed = CubeState.solved.apply(_r);
      driver.stateReply = StateReceived(serial: 4, state: proposed);

      expect(await connector.requestProposedState(), proposed);
      expect(driver.calls, ['requestState']);
    });

    test('lo stato proposto non cambia lo stato noto', () async {
      driver.stateReply = StateReceived(
        serial: 4,
        state: CubeState.solved.apply(_r),
      );

      await connector.requestProposedState();

      expect(connector.state, _unknown);
    });

    test('senza risposta del cubo la richiesta scade', () async {
      await expectLater(
        connector.requestProposedState(),
        throwsA(isA<CubeConnectionException>()),
      );
    });

    test('lo stato arrivato prima della richiesta è ignorato', () async {
      driver.emit(StateReceived(serial: 1, state: CubeState.solved.apply(_r)));
      await _settle();

      await expectLater(
        connector.requestProposedState(),
        throwsA(isA<CubeConnectionException>()),
      );
    });

    test('una disconnessione durante la richiesta la fa fallire', () async {
      final request = expectLater(
        connector.requestProposedState(),
        throwsA(isA<CubeConnectionException>()),
      );

      driver.dropConnection();

      await request;
    });
  });

  group('altri comandi', () {
    test('resetInternalState chiede il reset al driver', () async {
      await connector.resetInternalState();

      expect(driver.calls, ['resetState']);
    });

    test('requestBattery chiede la batteria e i livelli arrivano', () async {
      final levels = _collect(connector.batteryLevels);

      await connector.requestBattery();
      driver.emit(const BatteryReceived(level: 80));
      await _settle();

      expect(driver.calls, ['requestBattery']);
      expect(levels, [80]);
    });
  });

  group('disconnessione', () {
    test('se il cubo si disconnette lo stato torna sconosciuto', () async {
      await connector.connect(_cube);
      connector.setKnownState(CubeState.solved);
      final changes = _collect(connector.stateChanges);
      final disconnections = _collect(connector.disconnections);

      driver.dropConnection();
      await _settle();

      expect(connector.state, _unknown);
      expect(changes, [_unknown]);
      expect(disconnections, hasLength(1));
    });

    test('con lo stato già sconosciuto lo stato non cambia', () async {
      await connector.connect(_cube);
      final changes = _collect(connector.stateChanges);
      final disconnections = _collect(connector.disconnections);

      driver.dropConnection();
      await _settle();

      expect(changes, isEmpty);
      expect(disconnections, hasLength(1));
    });

    test("chiusa dall'app segue la stessa strada", () async {
      await connector.connect(_cube);
      connector.setKnownState(CubeState.solved);
      final disconnections = _collect(connector.disconnections);

      await connector.disconnect();
      await _settle();

      expect(connector.state, _unknown);
      expect(disconnections, hasLength(1));
    });
  });

  group('dispose', () {
    test('chiude i flussi e smette di ascoltare il driver', () async {
      final moves = _collect(connector.moves);

      await connector.dispose();
      driver.emit(_moveEvent(_r));
      await _settle();

      expect(moves, isEmpty);
      await expectLater(connector.moves, emitsDone);
    });
  });
}
