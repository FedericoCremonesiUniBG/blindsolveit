import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/session_orchestrator.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

import '../fixtures/fake_cube_connection.dart';
import '../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');
const _r = Move(Face.right, Turn.clockwise);
const _u = Move(Face.up, Turn.clockwise);

/// Due stati non risolti e diversi tra loro: dopo R e dopo R U.
CubeState _afterR() => CubeState.solved.apply(_r);
CubeState _afterRU() => CubeState.solved.apply(_r).apply(_u);

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late SessionOrchestrator orchestrator;

  // Come l'orientazione scelta dall'utente: il test la cambia e conta quante
  // volte il SessionOrchestrator la legge.
  late Orientation chosenOrientation;
  late int orientationReads;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    chosenOrientation = Orientation.standard;
    orientationReads = 0;
    orchestrator = SessionOrchestrator(
      manager,
      MethodConfigService(),
      readOrientation: () {
        orientationReads++;
        return chosenOrientation;
      },
    );
    addTearDown(manager.dispose);
    addTearDown(orchestrator.dispose);
  });

  /// Connette il cubo finto e, se [known] non è null, ne rende noto lo stato,
  /// come se l'utente avesse confermato quello proposto.
  Future<void> connectCube([CubeState? known]) async {
    await manager.connect(_cube);
    if (known != null) {
      connection.setKnownState(known);
    }
    await settle();
  }

  /// Connette il cubo e avvia il tentativo. Lo stato noto parte da [known].
  Future<void> startWith(CubeState? known) async {
    await connectCube(known);
    expect(orchestrator.startAttempt(), isTrue);
  }

  // I tre modi in cui un tentativo può partire e la fase che ne segue.
  final startCases = <(String, CubeState?, SessionPhase)>[
    ('stato sconosciuto', null, SessionPhase.needsSolvedConfirmation),
    ('stato noto non risolto', _afterR(), SessionPhase.needsSolvedCube),
    ('cubo risolto', CubeState.solved, SessionPhase.scramble),
  ];

  group('avvio del tentativo', () {
    test("all'inizio non c'è nessun tentativo", () {
      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.preferences, isNull);
    });

    test('a cubo non connesso il tentativo non parte', () async {
      final changes = collect(orchestrator.phaseChanges);

      expect(orchestrator.startAttempt(), isFalse);
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(changes, isEmpty);
    });

    test('durante la connessione il tentativo non parte', () async {
      final gate = Completer<void>();
      connection.connectGate = gate;
      final connecting = manager.connect(_cube);
      await settle();
      expect(manager.status, isA<Connecting>());

      expect(orchestrator.startAttempt(), isFalse);
      expect(orchestrator.phase, SessionPhase.idle);

      gate.complete();
      await connecting;
    });

    for (final (name, known, expected) in startCases) {
      test('con $name il tentativo parte in ${expected.name}', () async {
        await connectCube(known);

        expect(orchestrator.startAttempt(), isTrue);

        expect(orchestrator.phase, expected);
      });
    }

    // Finché il cubo non è risolto non c'è nessuna preferenza da conservare.
    for (final (name, known, _) in startCases.take(2)) {
      test('con $name non ci sono preferenze', () async {
        await startWith(known);

        expect(orchestrator.preferences, isNull);
      });
    }

    for (final (name, known, _) in startCases) {
      test('con $name il tentativo non si avvia due volte', () async {
        await startWith(known);
        final phase = orchestrator.phase;
        final changes = collect(orchestrator.phaseChanges);

        expect(orchestrator.startAttempt(), isFalse);
        await settle();

        expect(orchestrator.phase, phase);
        expect(changes, isEmpty);
      });
    }
  });

  group('preferenze del tentativo', () {
    test('di default: Old Pochmann, Speffz e orientazione standard', () async {
      await startWith(CubeState.solved);

      final preferences = orchestrator.preferences!;
      expect(preferences.method, same(Method.oldPochmann));
      expect(preferences.scheme, same(LetterScheme.speffz));
      expect(preferences.orientation, Orientation.standard);
    });

    test("sono quelle del servizio e dell'orientazione scelta", () async {
      final otherMethod = Method(
        name: 'Altro',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      final yellowTop = _yellowTop();
      final custom = SessionOrchestrator(
        manager,
        MethodConfigService(method: otherMethod),
        readOrientation: () => yellowTop,
      );
      addTearDown(custom.dispose);
      await connectCube(CubeState.solved);

      expect(custom.startAttempt(), isTrue);

      expect(
        custom.preferences,
        AttemptPreferences(
          method: otherMethod,
          scheme: LetterScheme.speffz,
          orientation: yellowTop,
        ),
      );
    });

    test("senza una fonte dell'orientazione vale lo standard", () async {
      final plain = SessionOrchestrator(manager, MethodConfigService());
      addTearDown(plain.dispose);
      await connectCube(CubeState.solved);

      expect(plain.startAttempt(), isTrue);

      expect(plain.preferences!.orientation, Orientation.standard);
    });

    test("si leggono quando il cubo è risolto, non all'avvio", () async {
      await startWith(null);
      expect(orientationReads, 0);

      chosenOrientation = _yellowTop();
      await orchestrator.confirmSolved();
      await settle();

      expect(orientationReads, 1);
      expect(orchestrator.preferences!.orientation, _yellowTop());
    });

    test('si leggono una volta sola per tentativo', () async {
      await startWith(CubeState.solved);
      final first = orchestrator.preferences;
      expect(orientationReads, 1);

      connection.setKnownState(_afterR());
      await settle();
      connection.setKnownState(_afterRU());
      await settle();

      expect(orientationReads, 1);
      expect(orchestrator.preferences, same(first));
    });

    test('un nuovo tentativo le legge di nuovo', () async {
      await startWith(CubeState.solved);
      orchestrator.cancelAttempt();
      chosenOrientation = _yellowTop();

      expect(orchestrator.startAttempt(), isTrue);

      expect(orientationReads, 2);
      expect(orchestrator.preferences!.orientation, _yellowTop());
    });
  });

  group('"Cubo risolto"', () {
    test('da stato sconosciuto imposta lo stato risolto, manda il reset e '
        'passa allo scramble', () async {
      await startWith(null);

      await orchestrator.confirmSolved();
      await settle();

      expect(
        connection.calls,
        containsAllInOrder(['setKnownState', 'resetInternalState']),
      );
      expect(connection.state, const KnownCubeState(CubeState.solved));
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test("da stato non risolto l'utente può dire che è risolto", () async {
      await startWith(_afterR());

      await orchestrator.confirmSolved();
      await settle();

      expect(connection.state, const KnownCubeState(CubeState.solved));
      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test("un reset fallito non ferma l'avvio", () async {
      await startWith(null);
      connection.resetFailure = const CubeConnectionException('reset fallito');

      await orchestrator.confirmSolved();
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
    });

    test('senza un tentativo da avviare non fa niente', () async {
      await connectCube();
      connection.calls.clear();

      await orchestrator.confirmSolved();
      await settle();

      expect(connection.calls, isEmpty);
      expect(connection.state, const UnknownCubeState());
      expect(orchestrator.phase, SessionPhase.idle);
    });

    test('durante lo scramble è disabilitato', () async {
      await startWith(CubeState.solved);
      expect(orchestrator.phase, SessionPhase.scramble);
      connection.calls.clear();

      await orchestrator.confirmSolved();
      await settle();

      expect(connection.calls, isEmpty);
      expect(orchestrator.phase, SessionPhase.scramble);
    });
  });

  group("il cubo cambia stato durante l'attesa", () {
    test('quando le mosse risolvono il cubo si passa allo scramble', () async {
      await startWith(_afterR());
      final changes = collect(orchestrator.phaseChanges);

      connection.setKnownState(_afterRU());
      await settle();
      expect(orchestrator.phase, SessionPhase.needsSolvedCube);
      expect(changes, isEmpty);

      connection.setKnownState(CubeState.solved);
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
      expect(changes, [SessionPhase.scramble]);
      expect(orchestrator.preferences, isNotNull);
    });

    test('se lo stato torna sconosciuto serve di nuovo la conferma', () async {
      await startWith(_afterR());

      connection.setStateUnknown();
      await settle();

      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
    });

    test(
      'uno stato sconosciuto che diventa non risolto: serve risolvere',
      () async {
        await startWith(null);

        connection.setKnownState(_afterR());
        await settle();

        expect(orchestrator.phase, SessionPhase.needsSolvedCube);
      },
    );

    test('uno stato sconosciuto che diventa risolto: scramble', () async {
      await startWith(null);

      connection.setKnownState(CubeState.solved);
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
    });
  });

  group('durante lo scramble', () {
    test('le mosse del cubo non cambiano la fase né le preferenze', () async {
      await startWith(CubeState.solved);
      final preferences = orchestrator.preferences;
      final changes = collect(orchestrator.phaseChanges);

      connection.setKnownState(_afterR());
      await settle();
      connection.setKnownState(_afterRU());
      await settle();

      expect(orchestrator.phase, SessionPhase.scramble);
      expect(orchestrator.preferences, same(preferences));
      expect(changes, isEmpty);
    });
  });

  group('disconnessione', () {
    for (final (name, known, _) in startCases) {
      test('con $name il tentativo si annulla', () async {
        await startWith(known);
        final changes = collect(orchestrator.phaseChanges);

        connection.dropConnection();
        await settle();

        expect(orchestrator.phase, SessionPhase.idle);
        expect(orchestrator.preferences, isNull);
        expect(changes.last, SessionPhase.idle);
      });
    }

    test('dopo la riconnessione un nuovo tentativo può partire', () async {
      await startWith(CubeState.solved);
      connection.dropConnection();
      await settle();
      expect(orchestrator.startAttempt(), isFalse);

      await manager.connect(_cube);

      expect(orchestrator.startAttempt(), isTrue);
      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
    });
  });

  group('annullamento', () {
    for (final (name, known, _) in startCases) {
      test('con $name riporta a idle e toglie le preferenze', () async {
        await startWith(known);
        final changes = collect(orchestrator.phaseChanges);

        orchestrator.cancelAttempt();
        await settle();

        expect(orchestrator.phase, SessionPhase.idle);
        expect(orchestrator.preferences, isNull);
        expect(changes, [SessionPhase.idle]);
      });
    }

    test('senza un tentativo non emette niente', () async {
      await connectCube();
      final changes = collect(orchestrator.phaseChanges);

      orchestrator.cancelAttempt();
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(changes, isEmpty);
    });

    test('dopo un annullamento il tentativo può ripartire', () async {
      await startWith(null);
      orchestrator.cancelAttempt();

      expect(orchestrator.startAttempt(), isTrue);

      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
    });

    test('dopo un annullamento lo stato del cubo non muove la fase', () async {
      await startWith(null);
      orchestrator.cancelAttempt();

      connection.setKnownState(CubeState.solved);
      await settle();

      expect(orchestrator.phase, SessionPhase.idle);
      expect(orchestrator.preferences, isNull);
    });
  });

  group('fasi comunicate', () {
    test("phaseChanges emette solo i cambiamenti, nell'ordine", () async {
      await connectCube();
      final changes = collect(orchestrator.phaseChanges);

      orchestrator.startAttempt();
      await orchestrator.confirmSolved();
      await settle();
      orchestrator.cancelAttempt();
      await settle();

      expect(changes, [
        SessionPhase.needsSolvedConfirmation,
        SessionPhase.scramble,
        SessionPhase.idle,
      ]);
    });
  });

  group('dispose', () {
    test('chiude il flusso delle fasi', () async {
      await orchestrator.dispose();

      await expectLater(orchestrator.phaseChanges, emitsDone);
    });

    test('dopo dispose lo stato del cubo non muove più la fase', () async {
      await startWith(null);
      await orchestrator.dispose();

      connection.setKnownState(CubeState.solved);
      await settle();

      expect(orchestrator.phase, SessionPhase.needsSolvedConfirmation);
    });
  });
}
