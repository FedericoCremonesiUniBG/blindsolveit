import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_cube_driver.dart';
import 'package:blindsolveit/interface_adapters/smart_cube_connector.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../fixtures/fake_cube_driver.dart';
import '../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _r = Move(Face.right, Turn.clockwise);
const _rPrime = Move(Face.right, Turn.counterclockwise);
const _u = Move(Face.up, Turn.clockwise);
const _f = Move(Face.front, Turn.clockwise);

const _solved = KnownCubeState(CubeState.solved);
const _unknown = UnknownCubeState();

/// Il numero di serie della prossima mossa che il cubo manda, a partire da 1.
var _nextSerial = 1;

/// L'evento del driver per una mossa. Il numero di serie segue quello della
/// mossa precedente; con [serial] il test lo sceglie, per simulare mosse perse
/// o già ricevute. L'orologio del cubo questi test non lo guardano.
MoveReceived _moveEvent(Move move, {int? serial}) {
  final number = serial ?? _nextSerial;
  _nextSerial = (number + 1) & 0xFF;
  return MoveReceived(serial: number, move: move, cubeTimestamp: 0);
}

void main() {
  late FakeCubeDriver driver;
  late int now;
  late SmartCubeConnector connector;

  setUp(() {
    driver = FakeCubeDriver();
    now = 0;
    _nextSerial = 1;
    connector = SmartCubeConnector(
      driver,
      clock: () => now,
      stateTimeout: const Duration(milliseconds: 50),
      historyTimeout: const Duration(milliseconds: 50),
    );
    addTearDown(connector.dispose);
  });

  group('ricerca', () {
    test('findCubes passa i cubi trovati dal driver', () async {
      final found = collect(connector.findCubes());

      driver.findCube(_cube);
      await settle();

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
      final changes = collect(connector.stateChanges);

      connector.setKnownState(CubeState.solved);
      await settle();

      expect(connector.state, _solved);
      expect(connector.state.isSolved, isTrue);
      expect(changes, [_solved]);
    });

    test('uno stato impostato due volte è comunicato una volta', () async {
      final changes = collect(connector.stateChanges);

      connector.setKnownState(CubeState.solved);
      connector.setKnownState(CubeState.solved);
      await settle();

      expect(changes, [_solved]);
    });

    test('setStateUnknown torna a sconosciuto e lo comunica', () async {
      connector.setKnownState(CubeState.solved);
      final changes = collect(connector.stateChanges);

      connector.setStateUnknown();
      await settle();

      expect(connector.state, _unknown);
      expect(changes, [_unknown]);
    });
  });

  group('mosse', () {
    test("ogni mossa arriva con l'istante in cui è stata ricevuta", () async {
      final moves = collect(connector.moves);

      now = 1000;
      driver.emit(_moveEvent(_r));
      await settle();
      now = 1450;
      driver.emit(_moveEvent(_u));
      await settle();

      expect(moves, [const TimedMove(_r, 1000), const TimedMove(_u, 1450)]);
    });

    test('con lo stato noto ogni mossa lo aggiorna', () async {
      final changes = collect(connector.stateChanges);
      connector.setKnownState(CubeState.solved);

      driver
        ..emit(_moveEvent(_r))
        ..emit(_moveEvent(_u));
      await settle();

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
      await settle();

      expect(connector.state.isSolved, isTrue);
    });

    test('con lo stato sconosciuto le mosse arrivano ma lo stato no', () async {
      final moves = collect(connector.moves);
      final changes = collect(connector.stateChanges);

      driver.emit(_moveEvent(_r));
      await settle();

      expect(moves, hasLength(1));
      expect(connector.state, _unknown);
      expect(changes, isEmpty);
    });
  });

  group('mosse perse', () {
    const pause = Duration(milliseconds: 100);

    // La R con numero di serie 10 arriva all'istante 1000. Si perdono la 11 (U)
    // e la 12 (F), poi all'istante 1300 arriva la 13 (R'). Il cubo risponde
    // alla richiesta con la cronologia, dalla mossa più recente.
    Future<void> loseTwoMoves() async {
      driver.historyReply = const [
        HistoryMove(serial: 12, move: _f),
        HistoryMove(serial: 11, move: _u),
      ];
      now = 1000;
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();
      now = 1300;
      driver.emit(_moveEvent(_rPrime, serial: 13));
      await settle();
    }

    test('mosse con numeri consecutivi non chiedono la cronologia', () async {
      final moves = collect(connector.moves);

      driver
        ..emit(_moveEvent(_r))
        ..emit(_moveEvent(_u))
        ..emit(_moveEvent(_f));
      await settle();

      expect(moves, hasLength(3));
      expect(driver.calls, isEmpty);
    });

    test('dopo il 255 la numerazione riparte da 0 senza richieste', () async {
      final moves = collect(connector.moves);

      driver
        ..emit(_moveEvent(_r, serial: 254))
        ..emit(_moveEvent(_u))
        ..emit(_moveEvent(_f))
        ..emit(_moveEvent(_r));
      await settle();

      expect(moves, hasLength(4));
      expect(driver.calls, isEmpty);
    });

    test('le mosse perse in mezzo vengono recuperate in ordine', () async {
      final moves = collect(connector.moves);

      await loseTwoMoves();

      expect(driver.calls, ['requestMoveHistory 12 2']);
      // Gli istanti delle due mosse recuperate sono stimati: dividono in
      // parti uguali il tempo tra la R (1000) e la R' (1300).
      expect(moves, [
        const TimedMove(_r, 1000),
        const TimedMove(_u, 1100),
        const TimedMove(_f, 1200),
        const TimedMove(_rPrime, 1300),
      ]);
    });

    test('lo stato noto include le mosse recuperate', () async {
      connector.setKnownState(CubeState.solved);
      final changes = collect(connector.stateChanges);

      await loseTwoMoves();

      final afterR = CubeState.solved.apply(_r);
      final afterRU = afterR.apply(_u);
      final afterRUF = afterRU.apply(_f);
      final afterAll = afterRUF.apply(_rPrime);
      expect(connector.state, KnownCubeState(afterAll));
      expect(changes, [
        KnownCubeState(afterR),
        KnownCubeState(afterRU),
        KnownCubeState(afterRUF),
        KnownCubeState(afterAll),
      ]);
    });

    test("le mosse arrivate durante l'attesa seguono le recuperate", () async {
      final moves = collect(connector.moves);
      driver.historyReply = const [
        HistoryMove(serial: 12, move: _f),
        HistoryMove(serial: 11, move: _u),
      ];
      now = 1000;
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();

      now = 1300;
      driver
        ..emit(_moveEvent(_rPrime, serial: 13))
        ..emit(_moveEvent(_u, serial: 14));
      await settle();

      expect(moves, [
        const TimedMove(_r, 1000),
        const TimedMove(_u, 1100),
        const TimedMove(_f, 1200),
        const TimedMove(_rPrime, 1300),
        const TimedMove(_u, 1300),
      ]);
    });

    test('senza cronologia lo stato diventa sconosciuto', () async {
      final moves = collect(connector.moves);
      connector.setKnownState(CubeState.solved);
      now = 1000;
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();
      final changes = collect(connector.stateChanges);

      now = 1300;
      driver.emit(_moveEvent(_rPrime, serial: 13));
      await Future<void>.delayed(pause);

      expect(driver.calls, ['requestMoveHistory 12 2']);
      expect(connector.state, _unknown);
      expect(changes, [_unknown]);
      expect(moves, [
        const TimedMove(_r, 1000),
        const TimedMove(_rPrime, 1300),
      ]);
    });

    test('una cronologia incompleta lascia lo stato sconosciuto', () async {
      final moves = collect(connector.moves);
      driver.historyReply = const [HistoryMove(serial: 12, move: _f)];
      connector.setKnownState(CubeState.solved);
      now = 1000;
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();

      now = 1300;
      driver.emit(_moveEvent(_rPrime, serial: 13));
      await settle();

      expect(connector.state, _unknown);
      expect(moves, [
        const TimedMove(_r, 1000),
        const TimedMove(_rPrime, 1300),
      ]);
    });

    test('se la richiesta fallisce lo stato diventa sconosciuto', () async {
      driver.historyFailure = const CubeConnectionException('radio spenta');
      final moves = collect(connector.moves);
      connector.setKnownState(CubeState.solved);
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();

      driver.emit(_moveEvent(_rPrime, serial: 13));
      await settle();

      expect(driver.calls, ['requestMoveHistory 12 2']);
      expect(connector.state, _unknown);
      expect(moves, hasLength(2));
    });

    test('16 mosse perse si chiedono al cubo', () async {
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();

      driver.emit(_moveEvent(_u, serial: 27));
      await settle();

      expect(driver.calls, ['requestMoveHistory 26 16']);
    });

    test('con più di 16 mosse perse lo stato diventa sconosciuto', () async {
      final moves = collect(connector.moves);
      connector.setKnownState(CubeState.solved);
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();

      driver.emit(_moveEvent(_u, serial: 28));
      await settle();

      expect(driver.calls, isEmpty);
      expect(connector.state, _unknown);
      expect(moves, hasLength(2));
    });

    test('una perdita a cavallo dello 0 non si recupera', () async {
      final moves = collect(connector.moves);
      connector.setKnownState(CubeState.solved);
      driver.emit(_moveEvent(_r, serial: 254));
      await settle();

      driver.emit(_moveEvent(_u, serial: 2));
      await settle();

      expect(driver.calls, isEmpty);
      expect(connector.state, _unknown);
      expect(moves, hasLength(2));
    });

    test('una mossa già ricevuta o troppo vecchia è ignorata', () async {
      final moves = collect(connector.moves);
      connector.setKnownState(CubeState.solved);

      driver
        ..emit(_moveEvent(_r, serial: 10))
        ..emit(_moveEvent(_u))
        ..emit(_moveEvent(_u, serial: 11))
        ..emit(_moveEvent(_f, serial: 5));
      await settle();

      expect(moves, hasLength(2));
      expect(
        connector.state,
        KnownCubeState(CubeState.solved.apply(_r).apply(_u)),
      );
      expect(driver.calls, isEmpty);
    });

    test('dopo una disconnessione la numerazione riparte da capo', () async {
      final moves = collect(connector.moves);
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();
      driver.dropConnection();
      await settle();

      driver.emit(_moveEvent(_u, serial: 200));
      await settle();

      expect(moves, hasLength(2));
      expect(driver.calls, isEmpty);
    });

    test('una disconnessione durante il recupero lo annulla', () async {
      final moves = collect(connector.moves);
      final disconnections = collect(connector.disconnections);
      connector.setKnownState(CubeState.solved);
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();

      driver
        ..emit(_moveEvent(_rPrime, serial: 13))
        ..dropConnection();
      await Future<void>.delayed(pause);

      expect(moves, hasLength(1));
      expect(connector.state, _unknown);
      expect(disconnections, hasLength(1));
    });

    test('setKnownState durante la richiesta ha la precedenza', () async {
      final moves = collect(connector.moves);
      connector.setKnownState(CubeState.solved);
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();
      driver.emit(_moveEvent(_u, serial: 13));
      await settle();

      connector.setKnownState(CubeState.solved);
      await Future<void>.delayed(pause);

      expect(connector.state, _solved);
      expect(moves, hasLength(2));
    });
  });

  group('mosse perse in coda', () {
    // La R con numero di serie 10 arriva all'istante 1000. Il cubo ha poi
    // eseguito la U (11), che non è arrivata. All'istante [stateTime] arriva
    // uno stato con numero di serie [stateSerial].
    Future<void> playRThenState({
      required int stateSerial,
      required int stateTime,
    }) async {
      connector.setKnownState(CubeState.solved);
      now = 1000;
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();
      now = stateTime;
      driver.emit(StateReceived(serial: stateSerial, state: CubeState.solved));
      await settle();
    }

    test("lo stato più avanti dell'ultima mossa la fa recuperare", () async {
      final moves = collect(connector.moves);
      driver.historyReply = const [HistoryMove(serial: 11, move: _u)];

      await playRThenState(stateSerial: 11, stateTime: 1700);

      expect(driver.calls, ['requestMoveHistory 11 1']);
      // L'istante stimato è a metà tra la R (1000) e l'arrivo dello stato.
      expect(moves, [const TimedMove(_r, 1000), const TimedMove(_u, 1350)]);
      expect(
        connector.state,
        KnownCubeState(CubeState.solved.apply(_r).apply(_u)),
      );
    });

    test('meno di mezzo secondo dopo una mossa non chiede nulla', () async {
      await playRThenState(stateSerial: 11, stateTime: 1499);

      expect(driver.calls, isEmpty);

      now = 1500;
      driver.emit(const StateReceived(serial: 11, state: CubeState.solved));
      await settle();

      expect(driver.calls, ['requestMoveHistory 11 1']);
    });

    test('una mossa arrivata in ritardo non è contata due volte', () async {
      final moves = collect(connector.moves);
      driver.historyReply = const [HistoryMove(serial: 11, move: _u)];
      connector.setKnownState(CubeState.solved);
      now = 1000;
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();

      now = 1700;
      driver
        ..emit(const StateReceived(serial: 11, state: CubeState.solved))
        ..emit(_moveEvent(_u, serial: 11));
      await settle();

      expect(moves, [const TimedMove(_r, 1000), const TimedMove(_u, 1350)]);
      expect(
        connector.state,
        KnownCubeState(CubeState.solved.apply(_r).apply(_u)),
      );
    });

    test('il primo stato ricevuto fissa il numero di serie', () async {
      final moves = collect(connector.moves);

      driver.emit(const StateReceived(serial: 50, state: CubeState.solved));
      await settle();
      driver.emit(_moveEvent(_r, serial: 51));
      await settle();

      expect(moves, hasLength(1));
      expect(driver.calls, isEmpty);
    });

    test('dopo il primo stato una mossa troppo avanti fa recuperare', () async {
      driver.emit(const StateReceived(serial: 50, state: CubeState.solved));
      await settle();

      driver.emit(_moveEvent(_r, serial: 55));
      await settle();

      expect(driver.calls, ['requestMoveHistory 54 4']);
    });

    test('lo stato con numero di serie 0 non fissa la numerazione', () async {
      final moves = collect(connector.moves);

      driver.emit(const StateReceived(serial: 0, state: CubeState.solved));
      await settle();
      driver.emit(_moveEvent(_r, serial: 100));
      await settle();

      expect(moves, hasLength(1));
      expect(driver.calls, isEmpty);
    });

    test('lo stato con numero di serie 0 non fa recuperare nulla', () async {
      connector.setKnownState(CubeState.solved);
      now = 1000;
      driver.emit(_moveEvent(_r, serial: 250));
      await settle();

      now = 2000;
      driver.emit(const StateReceived(serial: 0, state: CubeState.solved));
      await settle();

      expect(driver.calls, isEmpty);
      expect(connector.state, KnownCubeState(CubeState.solved.apply(_r)));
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
      await settle();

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
      final levels = collect(connector.batteryLevels);

      await connector.requestBattery();
      driver.emit(const BatteryReceived(level: 80));
      await settle();

      expect(driver.calls, ['requestBattery']);
      expect(levels, [80]);
    });
  });

  group('reset dello stato interno', () {
    // Dopo il reset il cubo potrebbe numerare le mosse da capo (non è stato
    // verificato). I test mandano un numero di serie che, contato dopo la R
    // (numero 10), sarebbe quello di due mosse perse.
    Future<void> playRThenConfirmSolved() async {
      connector.setKnownState(CubeState.solved);
      now = 1000;
      driver.emit(_moveEvent(_r, serial: 10));
      await settle();
      connector.setKnownState(CubeState.solved);
    }

    test('dopo il reset il numero di serie si impara di nuovo', () async {
      final moves = collect(connector.moves);
      await playRThenConfirmSolved();
      final changes = collect(connector.stateChanges);

      await connector.resetInternalState();
      now = 2000;
      driver.emit(const StateReceived(serial: 12, state: CubeState.solved));
      await settle();
      driver.emit(_moveEvent(_u, serial: 13));
      await settle();

      final afterU = KnownCubeState(CubeState.solved.apply(_u));
      expect(driver.calls, ['resetState']);
      expect(moves, [const TimedMove(_r, 1000), const TimedMove(_u, 2000)]);
      expect(connector.state, afterU);
      expect(changes, [afterU]);
    });

    test('la risposta del cubo al reset non avvia un recupero', () async {
      final moves = collect(connector.moves);
      await playRThenConfirmSolved();
      now = 2000;
      const reply = StateReceived(serial: 12, state: CubeState.solved);
      driver.resetReply = reply;

      await connector.resetInternalState();
      await settle();

      expect(driver.calls, ['resetState']);
      expect(moves, [const TimedMove(_r, 1000)]);
      expect(connector.state, _solved);
    });
  });

  group('disconnessione', () {
    test('se il cubo si disconnette lo stato torna sconosciuto', () async {
      await connector.connect(_cube);
      connector.setKnownState(CubeState.solved);
      final changes = collect(connector.stateChanges);
      final disconnections = collect(connector.disconnections);

      driver.dropConnection();
      await settle();

      expect(connector.state, _unknown);
      expect(changes, [_unknown]);
      expect(disconnections, hasLength(1));
    });

    test('con lo stato già sconosciuto lo stato non cambia', () async {
      await connector.connect(_cube);
      final changes = collect(connector.stateChanges);
      final disconnections = collect(connector.disconnections);

      driver.dropConnection();
      await settle();

      expect(changes, isEmpty);
      expect(disconnections, hasLength(1));
    });

    test("chiusa dall'app segue la stessa strada", () async {
      await connector.connect(_cube);
      connector.setKnownState(CubeState.solved);
      final disconnections = collect(connector.disconnections);

      await connector.disconnect();
      await settle();

      expect(connector.state, _unknown);
      expect(disconnections, hasLength(1));
    });
  });

  group('dispose', () {
    test('chiude i flussi e smette di ascoltare il driver', () async {
      final moves = collect(connector.moves);

      await connector.dispose();
      driver.emit(_moveEvent(_r));
      await settle();

      expect(moves, isEmpty);
      await expectLater(connector.moves, emitsDone);
    });
  });
}
