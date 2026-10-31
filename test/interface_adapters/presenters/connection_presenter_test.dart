import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/interface_adapters/presenters/connection_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/connection_view_state.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _otherCube = FoundCube(id: 'cube-2', name: 'GANi4_altro');
const _busy = CubeConnectionException('cubo occupato');
const _noReply = CubeConnectionException('nessuna risposta');
const _r = Move(Face.right, Turn.clockwise);

/// Uno stato diverso dal risolto, da proporre all'utente.
CubeState _afterR() => CubeState.solved.apply(_r);

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late ConnectionPresenter presenter;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    presenter = ConnectionPresenter(manager);
    addTearDown(manager.dispose);
    addTearDown(presenter.dispose);
  });

  /// Si connette al cubo e lascia arrivare lo stato proposto.
  Future<void> connectAndWait() async {
    await presenter.connect(_cube);
    await settle();
  }

  group('stato iniziale', () {
    test('parte senza connessione, senza ricerca e senza domande', () {
      final state = presenter.state;

      expect(state.status, const Disconnected());
      expect(state.foundCubes, isEmpty);
      expect(state.isSearching, isFalse);
      expect(state.searchFailed, isFalse);
      expect(state.step, StateCheckStep.none);
      expect(state.proposedNet, isNull);
      expect(state.knownNet, isNull);
      expect(state.batteryLevel, isNull);
      expect(connection.calls, isEmpty);
    });
  });

  group('ricerca', () {
    test('startSearch avvia la ricerca e avvisa la schermata', () async {
      final states = collect(presenter.changes);

      presenter.startSearch();
      await settle();

      expect(presenter.state.isSearching, isTrue);
      expect(connection.calls, ['findCubes']);
      expect(connection.isSearching, isTrue);
      expect(states, hasLength(1));
      expect(states.single.isSearching, isTrue);
    });

    test("i cubi trovati compaiono nell'elenco, senza doppioni", () async {
      presenter.startSearch();

      connection
        ..findCube(_cube)
        ..findCube(_cube)
        ..findCube(_otherCube);
      await settle();

      expect(presenter.state.foundCubes, [_cube, _otherCube]);
    });

    test("con la ricerca già avviata, startSearch non ne avvia un'altra", () {
      presenter.startSearch();
      presenter.startSearch();

      expect(connection.calls, ['findCubes']);
    });

    test("stopSearch ferma la ricerca e tiene l'elenco", () async {
      presenter.startSearch();
      connection.findCube(_cube);
      await settle();

      await presenter.stopSearch();

      expect(presenter.state.isSearching, isFalse);
      expect(presenter.state.foundCubes, [_cube]);
      expect(connection.isSearching, isFalse);
    });

    test('una nuova ricerca riparte da un elenco vuoto', () async {
      presenter.startSearch();
      connection.findCube(_cube);
      await settle();
      await presenter.stopSearch();

      presenter.startSearch();

      expect(presenter.state.foundCubes, isEmpty);
      expect(presenter.state.isSearching, isTrue);
    });

    test('un errore della ricerca la ferma e viene segnalato', () async {
      presenter.startSearch();

      connection.failSearch(StateError('bluetooth spento'));
      await settle();

      expect(presenter.state.searchFailed, isTrue);
      expect(presenter.state.isSearching, isFalse);
      expect(connection.isSearching, isFalse);
    });

    test('una nuova ricerca dopo un errore toglie la segnalazione', () async {
      presenter.startSearch();
      connection.failSearch(StateError('bluetooth spento'));
      await settle();

      presenter.startSearch();

      expect(presenter.state.searchFailed, isFalse);
      expect(presenter.state.isSearching, isTrue);
    });

    test('startSearch non fa niente a cubo connesso', () async {
      await connectAndWait();

      presenter.startSearch();

      expect(presenter.state.isSearching, isFalse);
      expect(connection.calls, isNot(contains('findCubes')));
    });
  });

  group('connessione', () {
    test('connect ferma la ricerca e porta a Connected', () async {
      presenter.startSearch();
      connection.findCube(_cube);
      await settle();

      await presenter.connect(_cube);
      await settle();

      expect(presenter.state.isSearching, isFalse);
      expect(connection.isSearching, isFalse);
      expect(presenter.state.status, const Connected(_cube));
      expect(presenter.state.foundCubes, [_cube]);
      expect(connection.calls.take(2).toList(), [
        'findCubes',
        'connect GANi4_prova',
      ]);
    });

    test('durante la connessione lo stato è Connecting', () async {
      connection.connectGate = Completer<void>();

      final connecting = presenter.connect(_cube);
      await settle();

      expect(presenter.state.status, const Connecting(_cube));
      expect(presenter.state.step, StateCheckStep.none);

      connection.connectGate!.complete();
      await connecting;
    });

    test('una connessione fallita lascia ConnectionFailed', () async {
      connection.connectFailure = _busy;

      await presenter.connect(_cube);
      await settle();

      expect(presenter.state.status, const ConnectionFailed(_cube, _busy));
      expect(presenter.state.step, StateCheckStep.none);
      expect(connection.calls, ['connect GANi4_prova']);
    });

    test('dopo un errore si può cercare di nuovo', () async {
      connection.connectFailure = _busy;
      await presenter.connect(_cube);
      await settle();

      presenter.startSearch();

      expect(presenter.state.isSearching, isTrue);
    });

    test('disconnect riporta a Disconnected e toglie i dati', () async {
      await connectAndWait();
      presenter.answerStateMatches(matches: true);
      connection.emitBattery(80);
      await settle();

      await presenter.disconnect();
      await settle();

      final state = presenter.state;
      expect(state.status, const Disconnected());
      expect(state.step, StateCheckStep.none);
      expect(state.proposedNet, isNull);
      expect(state.knownNet, isNull);
      expect(state.batteryLevel, isNull);
    });

    test('una caduta del cubo riporta a Disconnected', () async {
      await connectAndWait();

      connection.dropConnection();
      await settle();

      expect(presenter.state.status, const Disconnected());
      expect(presenter.state.step, StateCheckStep.none);
      expect(presenter.state.proposedNet, isNull);
    });
  });

  group('verifica dello stato', () {
    test('alla connessione chiede lo stato e la batteria', () async {
      connection.proposedStateGate = Completer<void>();

      await presenter.connect(_cube);
      await settle();

      expect(presenter.state.status, const Connected(_cube));
      expect(presenter.state.step, StateCheckStep.requesting);
      expect(presenter.state.proposedNet, isNull);
      expect(connection.calls, [
        'connect GANi4_prova',
        'requestProposedState',
        'requestBattery',
      ]);
    });

    test('quando arriva, mostra lo stato e chiede se coincide', () async {
      connection.proposedState = _afterR();

      await connectAndWait();

      expect(presenter.state.step, StateCheckStep.askingMatch);
      expect(presenter.state.proposedNet, FlatNet.fromState(_afterR()));
      expect(presenter.state.knownNet, isNull);
      expect(manager.proposedState, _afterR());
    });

    test('se coincide, lo stato diventa noto e la domanda finisce', () async {
      connection.proposedState = _afterR();
      await connectAndWait();

      presenter.answerStateMatches(matches: true);
      await settle();

      final state = presenter.state;
      expect(state.step, StateCheckStep.none);
      expect(state.proposedNet, isNull);
      expect(state.knownNet, FlatNet.fromState(_afterR()));
      expect(connection.state, KnownCubeState(_afterR()));
      expect(connection.calls, isNot(contains('resetInternalState')));
    });

    test('se coincide ma il cubo si è mosso, richiede lo stato', () async {
      connection.proposedState = _afterR();
      await connectAndWait();
      connection.emitMove(const TimedMove(_r, 100));
      await settle();
      final second = _afterR().apply(_r);
      connection.proposedState = second;

      presenter.answerStateMatches(matches: true);
      expect(presenter.state.step, StateCheckStep.requesting);
      await settle();

      expect(presenter.state.step, StateCheckStep.askingMatch);
      expect(presenter.state.proposedNet, FlatNet.fromState(second));
      expect(presenter.state.knownNet, isNull);
      expect(
        connection.calls.where((call) => call == 'requestProposedState'),
        hasLength(2),
      );
    });

    test('se non coincide, chiede se il cubo è risolto', () async {
      connection.proposedState = _afterR();
      await connectAndWait();

      presenter.answerStateMatches(matches: false);

      expect(presenter.state.step, StateCheckStep.askingSolved);
      expect(presenter.state.proposedNet, isNull);
      expect(connection.state, const UnknownCubeState());
    });

    test('se non coincide ma il cubo è risolto, lo stato è risolto', () async {
      connection.proposedState = _afterR();
      await connectAndWait();
      presenter.answerStateMatches(matches: false);

      await presenter.answerCubeSolved(solved: true);
      await settle();

      expect(presenter.state.step, StateCheckStep.none);
      expect(presenter.state.knownNet, FlatNet.fromState(CubeState.solved));
      expect(connection.state.isSolved, isTrue);
      expect(connection.calls.last, 'resetInternalState');
    });

    test('se non coincide e non è risolto, resta sconosciuto', () async {
      connection.proposedState = _afterR();
      await connectAndWait();
      presenter.answerStateMatches(matches: false);

      presenter.answerCubeSolved(solved: false);
      await settle();

      expect(presenter.state.step, StateCheckStep.none);
      expect(presenter.state.knownNet, isNull);
      expect(connection.state, const UnknownCubeState());
      expect(connection.calls, contains('setStateUnknown'));
      expect(connection.calls, isNot(contains('resetInternalState')));
    });

    test('se il cubo non risponde, si può riprovare', () async {
      connection.proposedStateFailure = _noReply;
      await connectAndWait();
      expect(presenter.state.step, StateCheckStep.failed);
      expect(presenter.state.status, const Connected(_cube));

      connection
        ..proposedStateFailure = null
        ..proposedState = _afterR();
      presenter.retryStateRequest();
      expect(presenter.state.step, StateCheckStep.requesting);
      await settle();

      expect(presenter.state.step, StateCheckStep.askingMatch);
      expect(presenter.state.proposedNet, FlatNet.fromState(_afterR()));
    });

    test('le risposte fuori dal loro momento non fanno niente', () async {
      await connectAndWait();
      final calls = List<String>.of(connection.calls);

      presenter.answerCubeSolved(solved: true);
      presenter.retryStateRequest();

      expect(presenter.state.step, StateCheckStep.askingMatch);
      expect(connection.calls, calls);
    });

    test('senza una domanda in corso, answerStateMatches non fa niente', () {
      final states = collect(presenter.changes);

      presenter.answerStateMatches(matches: true);

      expect(presenter.state.step, StateCheckStep.none);
      expect(connection.calls, isEmpty);
      expect(states, isEmpty);
    });

    test("una disconnessione durante l'attesa scarta la risposta", () async {
      connection.proposedStateGate = Completer<void>();
      await presenter.connect(_cube);
      await settle();
      expect(presenter.state.step, StateCheckStep.requesting);

      connection.dropConnection();
      await settle();
      connection.proposedStateGate!.complete();
      await settle();

      expect(presenter.state.status, const Disconnected());
      expect(presenter.state.step, StateCheckStep.none);
      expect(presenter.state.proposedNet, isNull);
    });

    test('"Cubo risolto" rende noto lo stato risolto', () async {
      connection.proposedState = _afterR();
      await connectAndWait();

      await presenter.confirmSolved();
      await settle();

      expect(presenter.state.step, StateCheckStep.none);
      expect(presenter.state.proposedNet, isNull);
      expect(presenter.state.knownNet, FlatNet.fromState(CubeState.solved));
      expect(connection.state.isSolved, isTrue);
      expect(connection.calls.last, 'resetInternalState');
    });

    test('"Cubo risolto" non fa aspettare il reset del cubo', () async {
      await connectAndWait();
      connection.resetGate = Completer<void>();

      final confirming = presenter.confirmSolved();
      await settle();

      expect(presenter.state.step, StateCheckStep.none);
      expect(presenter.state.knownNet, FlatNet.fromState(CubeState.solved));

      connection.resetGate!.complete();
      await confirming;
    });

    test('se il reset fallisce, la schermata mostra lo stato noto', () async {
      await connectAndWait();
      connection.resetFailure = _noReply;

      await presenter.confirmSolved();
      await settle();

      expect(presenter.state.step, StateCheckStep.none);
      expect(presenter.state.knownNet, FlatNet.fromState(CubeState.solved));
      expect(connection.state.isSolved, isTrue);
    });

    test('"Cubo risolto" senza connessione non fa niente', () async {
      final states = collect(presenter.changes);

      await presenter.confirmSolved();
      await settle();

      expect(connection.calls, isEmpty);
      expect(states, isEmpty);
    });

    test('lo stato noto segue i cambiamenti del cubo', () async {
      await connectAndWait();
      presenter.answerStateMatches(matches: true);
      await settle();
      final states = collect(presenter.changes);

      connection.setKnownState(_afterR());
      await settle();
      expect(states.last.knownNet, FlatNet.fromState(_afterR()));

      connection.setStateUnknown();
      await settle();
      expect(states.last.knownNet, isNull);
    });
  });

  group('batteria', () {
    test('mostra i livelli ricevuti', () async {
      await connectAndWait();

      connection.emitBattery(80);
      await settle();
      expect(presenter.state.batteryLevel, 80);

      connection.emitBattery(79);
      await settle();
      expect(presenter.state.batteryLevel, 79);
    });

    test('senza livelli ricevuti non mostra la batteria', () async {
      await connectAndWait();

      expect(presenter.state.batteryLevel, isNull);
      expect(connection.calls, contains('requestBattery'));
    });
  });

  group('dispose', () {
    test('dispose chiude il flusso dei cambiamenti', () async {
      final done = expectLater(presenter.changes, emitsDone);

      await presenter.dispose();

      await done;
    });

    test('dispose ferma la ricerca', () async {
      presenter.startSearch();

      await presenter.dispose();

      expect(connection.isSearching, isFalse);
    });

    test('una risposta che arriva dopo dispose viene scartata', () async {
      connection.proposedStateGate = Completer<void>();
      await presenter.connect(_cube);
      await settle();

      await presenter.dispose();
      connection.proposedStateGate!.complete();
      await settle();

      expect(presenter.state.proposedNet, isNull);
    });
  });
}
