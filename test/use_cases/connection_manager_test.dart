import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../fixtures/fake_cube_connection.dart';
import '../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _otherCube = FoundCube(id: 'cube-2', name: 'GANi4_altro');
const _busy = CubeConnectionException('cubo occupato');
const _noReply = CubeConnectionException('nessuna risposta');
const _r = Move(Face.right, Turn.clockwise);

const _solved = KnownCubeState(CubeState.solved);
const _unknown = UnknownCubeState();

/// Uno stato diverso dal risolto, da proporre all'utente.
CubeState _afterR() => CubeState.solved.apply(_r);

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    addTearDown(manager.dispose);
  });

  group('ricerca', () {
    test('findCubes passa i cubi trovati', () async {
      final found = collect(manager.findCubes());

      connection
        ..findCube(_cube)
        ..findCube(_otherCube);
      await settle();

      expect(found, [_cube, _otherCube]);
      expect(connection.isSearching, isTrue);
    });

    test('un cubo già trovato nella stessa ricerca non si ripete', () async {
      final found = collect(manager.findCubes());

      connection
        ..findCube(_cube)
        ..findCube(_cube)
        ..findCube(_otherCube)
        ..findCube(_cube);
      await settle();

      expect(found, [_cube, _otherCube]);
    });

    test('una nuova ricerca ripresenta i cubi già visti', () async {
      final first = collect(manager.findCubes());
      connection.findCube(_cube);
      await settle();

      final second = collect(manager.findCubes());
      connection.findCube(_cube);
      await settle();

      expect(first, [_cube]);
      expect(second, [_cube]);
    });

    test("la ricerca si ferma quando finisce l'ascolto", () async {
      final subscription = manager.findCubes().listen((_) {});
      expect(connection.isSearching, isTrue);

      await subscription.cancel();

      expect(connection.isSearching, isFalse);
    });
  });

  group('connessione', () {
    test("all'inizio non c'è nessuna connessione", () {
      expect(manager.status, const Disconnected());
      expect(connection.calls, isEmpty);
    });

    test('connect passa da Connecting a Connected', () async {
      final changes = collect(manager.statusChanges);
      connection.connectGate = Completer<void>();

      final connecting = manager.connect(_cube);
      await settle();
      expect(manager.status, const Connecting(_cube));

      connection.connectGate!.complete();
      await connecting;
      await settle();

      expect(manager.status, const Connected(_cube));
      expect(changes, [const Connecting(_cube), const Connected(_cube)]);
      expect(connection.calls, ['connect GANi4_prova']);
    });

    test('una connessione fallita lascia ConnectionFailed', () async {
      connection.connectFailure = _busy;
      final changes = collect(manager.statusChanges);

      await manager.connect(_cube);
      await settle();

      expect(manager.status, const ConnectionFailed(_cube, _busy));
      expect(changes, [
        const Connecting(_cube),
        const ConnectionFailed(_cube, _busy),
      ]);
    });

    test('dopo un errore si può riprovare', () async {
      connection.connectFailure = _busy;
      await manager.connect(_cube);

      connection.connectFailure = null;
      await manager.connect(_cube);

      expect(manager.status, const Connected(_cube));
    });

    test('un errore imprevisto riporta a Disconnected', () async {
      connection.connectFailure = StateError('guasto');

      await expectLater(manager.connect(_cube), throwsA(isA<StateError>()));

      expect(manager.status, const Disconnected());
    });

    test('connect non fa niente se già connesso o in connessione', () async {
      connection.connectGate = Completer<void>();
      final first = manager.connect(_cube);
      await manager.connect(_otherCube);

      connection.connectGate!.complete();
      await first;
      await manager.connect(_otherCube);

      expect(manager.status, const Connected(_cube));
      expect(connection.calls, ['connect GANi4_prova']);
    });
  });

  group('disconnessione', () {
    test('disconnect chiude la connessione e porta a Disconnected', () async {
      await manager.connect(_cube);
      final changes = collect(manager.statusChanges);

      await manager.disconnect();
      await settle();

      expect(manager.status, const Disconnected());
      expect(changes, [const Disconnected()]);
      expect(connection.calls, ['connect GANi4_prova', 'disconnect']);
    });

    test('disconnect senza connessione non fa niente', () async {
      await manager.disconnect();

      expect(manager.status, const Disconnected());
      expect(connection.calls, isEmpty);
    });

    test('una caduta del cubo porta a Disconnected', () async {
      await manager.connect(_cube);
      final changes = collect(manager.statusChanges);

      connection.dropConnection();
      await settle();

      expect(manager.status, const Disconnected());
      expect(changes, [const Disconnected()]);
    });

    test("durante la connessione decide l'esito di connect", () async {
      connection
        ..connectGate = Completer<void>()
        ..connectFailure = _busy;
      final changes = collect(manager.statusChanges);
      final connecting = manager.connect(_cube);
      await settle();

      connection.dropConnection();
      await settle();
      connection.connectGate!.complete();
      await connecting;
      await settle();

      expect(changes, [
        const Connecting(_cube),
        const ConnectionFailed(_cube, _busy),
      ]);
    });
  });

  group('stato proposto', () {
    test('requestProposedState restituisce lo stato e lo ricorda', () async {
      await manager.connect(_cube);
      connection.proposedState = _afterR();

      final proposed = await manager.requestProposedState();

      expect(proposed, _afterR());
      expect(manager.proposedState, _afterR());
      expect(connection.state, _unknown);
    });

    test('requestProposedState senza connessione lancia un errore', () async {
      await expectLater(
        manager.requestProposedState(),
        throwsA(isA<CubeConnectionException>()),
      );

      expect(connection.calls, isEmpty);
    });

    test('una richiesta fallita lascia la proposta vuota', () async {
      await manager.connect(_cube);
      await manager.requestProposedState();
      connection.proposedStateFailure = _noReply;

      await expectLater(
        manager.requestProposedState(),
        throwsA(isA<CubeConnectionException>()),
      );

      expect(manager.proposedState, isNull);
    });

    test('confirmProposedState rende noto lo stato proposto', () async {
      await manager.connect(_cube);
      connection.proposedState = _afterR();
      await manager.requestProposedState();

      final confirmed = manager.confirmProposedState();

      expect(confirmed, isTrue);
      expect(connection.state, KnownCubeState(_afterR()));
      expect(manager.proposedState, isNull);
    });

    test('confirmProposedState senza proposta non fa niente', () async {
      await manager.connect(_cube);

      expect(manager.confirmProposedState(), isFalse);
      expect(connection.state, _unknown);
    });

    test('una mossa del cubo annulla la proposta', () async {
      await manager.connect(_cube);
      await manager.requestProposedState();

      connection.emitMove(const TimedMove(_r, 100));
      await settle();

      expect(manager.proposedState, isNull);
      expect(manager.confirmProposedState(), isFalse);
      expect(connection.state, _unknown);
    });

    test('una caduta del cubo annulla la proposta', () async {
      await manager.connect(_cube);
      await manager.requestProposedState();

      connection.dropConnection();
      await settle();

      expect(manager.proposedState, isNull);
      expect(manager.confirmProposedState(), isFalse);
    });
  });

  group('cubo risolto e stato sconosciuto', () {
    test('confirmSolved rende noto lo stato risolto', () async {
      await manager.connect(_cube);

      await manager.confirmSolved();

      expect(connection.state, _solved);
      expect(connection.state.isSolved, isTrue);
    });

    test('confirmSolved annulla la proposta in attesa', () async {
      await manager.connect(_cube);
      await manager.requestProposedState();

      await manager.confirmSolved();

      expect(manager.proposedState, isNull);
    });

    test('confirmSolved senza connessione non fa niente', () async {
      await manager.confirmSolved();

      expect(connection.state, _unknown);
      expect(connection.calls, isEmpty);
    });

    test('confirmSolved porta a risolto anche lo stato interno', () async {
      await manager.connect(_cube);

      await manager.confirmSolved();

      expect(connection.calls, [
        'connect GANi4_prova',
        'setKnownState',
        'resetInternalState',
      ]);
    });

    test('lo stato è noto subito, senza aspettare il reset', () async {
      await manager.connect(_cube);
      connection.resetGate = Completer<void>();

      final confirming = manager.confirmSolved();
      await settle();

      expect(connection.state, _solved);
      expect(connection.calls.last, 'resetInternalState');

      connection.resetGate!.complete();
      await confirming;
    });

    test('se il reset fallisce lo stato resta risolto, senza errori', () async {
      await manager.connect(_cube);
      connection.resetFailure = _noReply;

      await manager.confirmSolved();

      expect(connection.state, _solved);
      expect(connection.calls.last, 'resetInternalState');
    });

    test('il reset lo fa solo "Cubo risolto"', () async {
      await manager.connect(_cube);
      connection.proposedState = _afterR();
      await manager.requestProposedState();

      manager.confirmProposedState();
      manager.setStateUnknown();

      expect(connection.calls, isNot(contains('resetInternalState')));
    });

    test('setStateUnknown torna a sconosciuto e annulla la proposta', () async {
      await manager.connect(_cube);
      await manager.confirmSolved();
      await manager.requestProposedState();

      manager.setStateUnknown();

      expect(connection.state, _unknown);
      expect(manager.proposedState, isNull);
    });

    test('setStateUnknown senza connessione non fa niente', () {
      manager.setStateUnknown();

      expect(connection.calls, isEmpty);
    });
  });

  group('stato del cubo', () {
    test('cubeState parte sconosciuto e segue le conferme', () async {
      await manager.connect(_cube);
      expect(manager.cubeState, _unknown);

      await manager.confirmSolved();

      expect(manager.cubeState, _solved);
    });

    test('cubeStateChanges passa i cambiamenti dello stato noto', () async {
      await manager.connect(_cube);
      final changes = collect(manager.cubeStateChanges);

      await manager.confirmSolved();
      connection.dropConnection();
      await settle();

      expect(changes, [_solved, _unknown]);
    });
  });

  group('mosse', () {
    test('moves passa le mosse del cubo con il loro istante', () async {
      final moves = collect(manager.moves);
      final first = TimedMove(_r, 1200);
      final second = TimedMove(_r.inverse, 1300);

      connection
        ..emitMove(first)
        ..emitMove(second);
      await settle();

      expect(moves, [first, second]);
    });
  });

  group('batteria', () {
    test('requestBattery chiede il livello alla connessione', () async {
      await manager.requestBattery();

      expect(connection.calls, ['requestBattery']);
    });

    test('batteryLevels passa i livelli ricevuti', () async {
      final levels = collect(manager.batteryLevels);

      connection
        ..emitBattery(80)
        ..emitBattery(79);
      await settle();

      expect(levels, [80, 79]);
    });
  });

  group('dispose', () {
    test('dispose chiude il flusso degli stati', () async {
      final done = expectLater(manager.statusChanges, emitsDone);

      await manager.dispose();

      await done;
    });

    test('una connessione ancora in corso può finire dopo dispose', () async {
      connection.connectGate = Completer<void>();
      final connecting = manager.connect(_cube);
      await manager.dispose();

      connection.connectGate!.complete();
      await connecting;

      expect(manager.status, const Connected(_cube));
    });
  });
}
