import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_view_state.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/interruption_reason.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/session_orchestrator.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_screen_wake_lock.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

/// L'attesa delle mosse in ritardo, nei test, e il tempo da aspettare perché
/// sia finita.
const _lateWait = Duration(milliseconds: 150);
Future<void> _afterWait() =>
    Future<void>.delayed(const Duration(milliseconds: 250));

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// Bianco in alto e rosso davanti: la rotazione `y` rispetto allo standard.
Orientation _redFront() =>
    Orientation.fromTopAndFront(top: Face.up, front: Face.right);

/// Gli stati dei passi dello scramble, nell'ordine.
List<ScrambleMoveStatus> _statuses(AttemptViewState state) => [
  for (final step in state.scramble!) step.status,
];

void main() {
  late FakeCubeConnection connection;
  late FakeUserDataRepository repository;
  late ConnectionManager manager;
  late SessionOrchestrator orchestrator;
  late AttemptPresenter presenter;
  late OrientationPreference orientationPreference;
  late int nowMs;

  /// Gli orientamenti dati alla vista del cubo dal presenter, nell'ordine.
  final viewOrientations = <Orientation>[];

  setUp(() {
    viewOrientations.clear();
    connection = FakeCubeConnection();
    repository = FakeUserDataRepository();
    manager = ConnectionManager(connection);
    nowMs = 0;
    orientationPreference = OrientationPreference();
    orchestrator = SessionOrchestrator(
      manager,
      MethodConfigService(),
      generateScramble: () async => readMoves("R U' F2"),
      now: () => nowMs,
      screenWakeLock: FakeScreenWakeLock(),
      repository: repository,
      lateMovesWait: _lateWait,
      readOrientation: () => orientationPreference.current,
    );
    presenter = AttemptPresenter(
      orchestrator,
      now: () => nowMs,
      orientation: orientationPreference,
      onViewOrientation: viewOrientations.add,
    );
    addTearDown(manager.dispose);
    addTearDown(orchestrator.dispose);
    addTearDown(presenter.dispose);
  });

  /// Connette il cubo finto e, se [known] non è null, ne rende noto lo stato.
  Future<void> connectCube([CubeState? known]) async {
    await manager.connect(_cube);
    if (known != null) {
      connection.setKnownState(known);
    }
    await settle();
  }

  /// Le mosse di [notation] eseguite sul cubo una dopo l'altra, a 100 ms
  /// l'una dall'altra a partire da [from]. Come fa il connettore, per ogni
  /// mossa prima aggiorna lo stato noto e poi comunica la mossa.
  Future<void> userMoves(String notation, {int from = 1000}) async {
    var timestamp = from;
    for (final move in readMoves(notation)) {
      final current = connection.state;
      if (current is KnownCubeState) {
        connection.setKnownState(current.state.apply(move));
      }
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await settle();
    }
  }

  /// Connette il cubo risolto e avvia il tentativo: lo scramble è pronto.
  Future<void> startSolved() async {
    await connectCube(CubeState.solved);
    presenter.start();
    await settle();
  }

  /// Porta il tentativo in memo, che parte all'istante 1300.
  Future<void> reachMemo() async {
    await startSolved();
    await userMoves("R U' F F");
  }

  group('AttemptPresenter: avvio', () {
    test("a riposo non c'è niente da mostrare", () {
      final state = presenter.state;

      expect(state.phase, SessionPhase.idle);
      expect(state.scramble, isNull);
      expect(state.corrections, isEmpty);
      expect(state.result, isNull);
      expect(state.savedAttemptId, isNull);
      expect(state.saveFailed, isFalse);
      expect(state.interruption, isNull);
      expect(state.cubeNotConnected, isFalse);
      expect(presenter.elapsed, isNull);
    });

    test('senza il cubo connesso il tentativo non parte', () async {
      final states = collect(presenter.changes);

      presenter.start();
      await settle();

      expect(presenter.state.phase, SessionPhase.idle);
      expect(presenter.state.cubeNotConnected, isTrue);
      expect(states, isNotEmpty);
      expect(states.last.cubeNotConnected, isTrue);
    });

    test('connesso il cubo, un nuovo avvio toglie il rifiuto', () async {
      presenter.start();
      await connectCube(CubeState.solved);

      presenter.start();
      await settle();

      expect(presenter.state.cubeNotConnected, isFalse);
      expect(presenter.state.phase, SessionPhase.scramble);
    });

    test('a stato sconosciuto serve la conferma', () async {
      await connectCube();

      presenter.start();
      await settle();
      expect(presenter.state.phase, SessionPhase.needsSolvedConfirmation);

      await presenter.confirmSolved();
      await settle();

      expect(presenter.state.phase, SessionPhase.scramble);
    });

    test('a cubo non risolto serve risolverlo', () async {
      const right = Move(Face.right, Turn.clockwise);
      await connectCube(CubeState.solved.apply(right));

      presenter.start();
      await settle();

      expect(presenter.state.phase, SessionPhase.needsSolvedCube);
    });
  });

  group('AttemptPresenter: orientamento', () {
    test("all'inizio l'orientamento è lo standard", () {
      expect(presenter.state.orientation, Orientation.standard);
    });

    test('la scelta cambia lo stato e si comunica', () async {
      final states = collect(presenter.changes);

      presenter.chooseOrientation(_yellowTop());
      await settle();

      expect(presenter.state.orientation, _yellowTop());
      expect(states, hasLength(1));
      expect(states.single.orientation, _yellowTop());
    });

    test("l'orientamento scelto è quello del tentativo", () async {
      await connectCube(CubeState.solved);
      presenter.chooseOrientation(_yellowTop());

      presenter.start();
      await settle();

      expect(orchestrator.preferences!.orientation, _yellowTop());
    });

    test('scelto durante il tentativo vale da quello seguente', () async {
      await startSolved();

      presenter.chooseOrientation(_yellowTop());
      expect(orchestrator.preferences!.orientation, Orientation.standard);

      orchestrator.cancelAttempt();
      presenter.start();
      await settle();

      expect(orchestrator.preferences!.orientation, _yellowTop());
    });
  });

  group('AttemptPresenter: scramble', () {
    test('lo scramble arriva come elenco di passi da eseguire', () async {
      await startSolved();

      final steps = presenter.state.scramble!;

      expect([for (final step in steps) step.notation], ['R', "U'", 'F2']);
      expect(
        _statuses(presenter.state),
        everyElement(ScrambleMoveStatus.pending),
      );
    });

    test("le mosse eseguite fanno avanzare l'indicatore", () async {
      await startSolved();

      await userMoves("R U'");
      expect(_statuses(presenter.state), [
        ScrambleMoveStatus.done,
        ScrambleMoveStatus.done,
        ScrambleMoveStatus.pending,
      ]);

      await userMoves('F', from: 1200);
      expect(_statuses(presenter.state), [
        ScrambleMoveStatus.done,
        ScrambleMoveStatus.done,
        ScrambleMoveStatus.partial,
      ]);
    });

    test('ogni avanzamento arriva su changes', () async {
      await startSolved();
      final states = collect(presenter.changes);

      await userMoves('R');

      expect(states, isNotEmpty);
      expect(states.last.scramble!.first.status, ScrambleMoveStatus.done);
    });

    test('senza errori non ci sono correzioni', () async {
      await startSolved();
      expect(presenter.state.corrections, isEmpty);

      await userMoves("R U'");

      expect(presenter.state.corrections, isEmpty);
    });

    test('una mossa sbagliata dà le correzioni e lo scramble resta', () async {
      await startSolved();

      await userMoves('F');

      expect(presenter.state.phase, SessionPhase.scramble);
      expect(presenter.state.corrections, ["F'"]);
      expect(
        _statuses(presenter.state),
        everyElement(ScrambleMoveStatus.pending),
      );
    });

    test('ogni mossa sbagliata arriva su changes con le correzioni', () async {
      await startSolved();
      final states = collect(presenter.changes);

      await userMoves('F U');

      expect(states.map((state) => state.corrections), [
        ["F'"],
        ["U'", "F'"],
      ]);
    });

    test('eseguite le correzioni lo scramble riprende dal punto', () async {
      await startSolved();
      await userMoves('R');

      await userMoves('F L', from: 2000);
      expect(presenter.state.corrections, ["L'", "F'"]);

      await userMoves("L'", from: 3000);
      expect(presenter.state.corrections, ["F'"]);

      await userMoves("F'", from: 3100);
      expect(presenter.state.corrections, isEmpty);
      expect(_statuses(presenter.state), [
        ScrambleMoveStatus.done,
        ScrambleMoveStatus.pending,
        ScrambleMoveStatus.pending,
      ]);
    });

    test('se le correzioni non bastano la fase è scrambleMistake', () async {
      const right = Move(Face.right, Turn.clockwise);
      await startSolved();
      await userMoves('F');

      // Lo stato noto del cubo non è quello del punto raggiunto.
      connection.setKnownState(CubeState.solved.apply(right));
      connection.emitMove(TimedMove(readMoves("F'").single, 1100));
      await settle();

      expect(presenter.state.phase, SessionPhase.scrambleMistake);
      expect(presenter.state.scramble, isNull);
      expect(presenter.state.corrections, isEmpty);
    });

    test('changes comunica le fasi nel loro ordine', () async {
      final phases = collect(presenter.changes.map((state) => state.phase));

      await reachMemo();

      expect(
        phases,
        containsAllInOrder([SessionPhase.scramble, SessionPhase.memo]),
      );
    });
  });

  group('AttemptPresenter: cronometro', () {
    test("in memo conta dall'ultima mossa dello scramble", () async {
      await reachMemo();

      expect(presenter.state.phase, SessionPhase.memo);
      nowMs = 2300;
      expect(presenter.elapsed, const Duration(milliseconds: 1000));
      nowMs = 4300;
      expect(presenter.elapsed, const Duration(milliseconds: 3000));
    });

    test('in esecuzione continua dallo stesso istante', () async {
      await reachMemo();

      await userMoves('U', from: 2000);

      expect(presenter.state.phase, SessionPhase.execution);
      nowMs = 3300;
      expect(presenter.elapsed, const Duration(milliseconds: 2000));
    });

    test("non va sotto zero se l'orologio è indietro", () async {
      await reachMemo();

      nowMs = 1000;

      expect(presenter.elapsed, Duration.zero);
    });

    test("fuori da memo ed esecuzione non c'è", () async {
      expect(presenter.elapsed, isNull);

      await startSolved();
      expect(presenter.state.phase, SessionPhase.scramble);
      expect(presenter.elapsed, isNull);
    });
  });

  group('AttemptPresenter: fine', () {
    test("il tocco in memo apre l'attesa e poi dà il risultato", () async {
      await reachMemo();
      nowMs = 5000;

      expect(presenter.finish(), isTrue);
      await settle();
      expect(presenter.state.phase, SessionPhase.ending);
      expect(presenter.elapsed, isNull);

      await _afterWait();

      final state = presenter.state;
      expect(state.phase, SessionPhase.finished);
      expect(state.result, isNotNull);
      expect(state.savedAttemptId, 1);
      expect(state.saveFailed, isFalse);
      expect(repository.saved, hasLength(1));
    });

    test('un cubo risolto dà successo con i suoi tempi', () async {
      await reachMemo();
      // Le mosse che annullano lo scramble R U' F2.
      await userMoves("F F U R'", from: 2000);
      nowMs = 5000;

      presenter.finish();
      await _afterWait();

      final result = presenter.state.result!;
      expect(result.outcome, Outcome.success);
      expect(result.memoTime, const Duration(milliseconds: 700));
      expect(result.executionTime, const Duration(milliseconds: 3000));
      expect(result.totalTime, const Duration(milliseconds: 3700));
    });

    test('se il salvataggio fallisce il risultato resta', () async {
      repository.saveFailure = StateError('disco pieno');
      await reachMemo();
      nowMs = 5000;

      presenter.finish();
      await _afterWait();

      final state = presenter.state;
      expect(state.phase, SessionPhase.finished);
      expect(state.result, isNotNull);
      expect(state.saveFailed, isTrue);
      expect(state.savedAttemptId, isNull);
    });

    test('il tocco fuori da memo ed esecuzione non fa niente', () async {
      await startSolved();

      expect(presenter.finish(), isFalse);
      expect(presenter.state.phase, SessionPhase.scramble);
    });
  });

  group('AttemptPresenter: interruzioni', () {
    test("l'uscita porta a riposo con il motivo", () async {
      await reachMemo();

      expect(presenter.interrupt(InterruptionReason.leftScreen), isTrue);
      await settle();

      final state = presenter.state;
      expect(state.phase, SessionPhase.idle);
      expect(state.interruption, InterruptionReason.leftScreen);
      expect(repository.saved, isEmpty);
    });

    test('la disconnessione interrompe e lo stato lo dice', () async {
      await reachMemo();

      connection.dropConnection();
      await settle();

      expect(presenter.state.phase, SessionPhase.idle);
      expect(presenter.state.interruption, InterruptionReason.disconnected);
    });

    test('senza un tentativo da interrompere non fa niente', () {
      expect(presenter.interrupt(InterruptionReason.appInBackground), isFalse);
      expect(presenter.state.interruption, isNull);
    });

    test("annullare toglie l'avviso e lo comunica", () async {
      await reachMemo();
      presenter.interrupt(InterruptionReason.appInBackground);
      await settle();
      final states = collect(presenter.changes);

      presenter.cancel();
      await settle();

      expect(presenter.state.interruption, isNull);
      expect(states, isNotEmpty);
      expect(states.last.interruption, isNull);
    });

    test("un nuovo avvio toglie l'avviso", () async {
      await reachMemo();
      presenter.interrupt(InterruptionReason.leftScreen);
      await settle();

      presenter.start();
      await settle();

      expect(presenter.state.interruption, isNull);
      expect(presenter.state.phase, SessionPhase.needsSolvedCube);
    });
  });

  group('AttemptPresenter: uscita dalla schermata', () {
    test('leave interrompe il tentativo in corso', () async {
      await reachMemo();
      final reasons = collect(orchestrator.interruptions);

      presenter.leave();
      await settle();

      expect(reasons, [InterruptionReason.leftScreen]);
      expect(presenter.state.phase, SessionPhase.idle);
      expect(presenter.state.interruption, isNull);
      expect(repository.saved, isEmpty);
    });

    test('leave a tentativo finito toglie solo il risultato', () async {
      await reachMemo();
      nowMs = 5000;
      presenter.finish();
      await _afterWait();
      expect(presenter.state.phase, SessionPhase.finished);

      presenter.leave();
      await settle();

      expect(presenter.state.phase, SessionPhase.idle);
      expect(presenter.state.result, isNull);
      expect(repository.saved, hasLength(1));
    });
  });

  group('AttemptPresenter: vista del cubo', () {
    test('durante lo scramble non avvisa', () async {
      presenter.chooseOrientation(_yellowTop());

      await startSolved();

      expect(presenter.state.phase, SessionPhase.scramble);
      expect(viewOrientations, isEmpty);
    });

    test('il memo parte con lo standard se non si è scelto niente', () async {
      await reachMemo();

      expect(presenter.state.phase, SessionPhase.memo);
      expect(viewOrientations, [Orientation.standard]);
    });

    test("il memo parte con l'orientamento scelto", () async {
      presenter.chooseOrientation(_yellowTop());

      await reachMemo();

      expect(viewOrientations, [_yellowTop()]);
    });

    test("vale la scelta che c'era all'avvio del tentativo", () async {
      await startSolved();
      presenter.chooseOrientation(_yellowTop());

      await userMoves("R U' F F");

      expect(presenter.state.phase, SessionPhase.memo);
      expect(viewOrientations, [Orientation.standard]);
    });

    test('dentro memo ed esecuzione non avvisa di nuovo', () async {
      presenter.chooseOrientation(_yellowTop());
      await reachMemo();

      await userMoves('U', from: 2000);

      expect(presenter.state.phase, SessionPhase.execution);
      expect(viewOrientations, [_yellowTop()]);
    });

    test('il tocco riporta lo standard', () async {
      presenter.chooseOrientation(_yellowTop());
      await reachMemo();
      nowMs = 5000;

      expect(presenter.finish(), isTrue);
      await settle();

      expect(presenter.state.phase, SessionPhase.ending);
      expect(viewOrientations, [_yellowTop(), Orientation.standard]);
    });

    test("l'interruzione riporta lo standard", () async {
      presenter.chooseOrientation(_yellowTop());
      await reachMemo();

      expect(presenter.interrupt(InterruptionReason.appInBackground), isTrue);
      await settle();

      expect(viewOrientations, [_yellowTop(), Orientation.standard]);
    });

    test('la disconnessione riporta lo standard', () async {
      presenter.chooseOrientation(_yellowTop());
      await reachMemo();

      connection.dropConnection();
      await settle();

      expect(presenter.state.phase, SessionPhase.idle);
      expect(viewOrientations, [_yellowTop(), Orientation.standard]);
    });

    test("l'uscita dalla schermata riporta lo standard", () async {
      presenter.chooseOrientation(_yellowTop());
      await reachMemo();

      presenter.leave();
      await settle();

      expect(viewOrientations, [_yellowTop(), Orientation.standard]);
    });

    test('uscire durante lo scramble non cambia la vista', () async {
      presenter.chooseOrientation(_yellowTop());
      await startSolved();

      presenter.leave();
      await settle();

      expect(presenter.state.phase, SessionPhase.idle);
      expect(viewOrientations, isEmpty);
    });

    test('ogni tentativo avvisa con la sua scelta', () async {
      presenter.chooseOrientation(_yellowTop());
      await reachMemo();
      presenter.leave();
      await settle();
      presenter.chooseOrientation(_redFront());
      connection.setKnownState(CubeState.solved);
      await settle();
      presenter.start();
      await settle();

      await userMoves("R U' F F");

      expect(presenter.state.phase, SessionPhase.memo);
      expect(viewOrientations, [
        _yellowTop(),
        Orientation.standard,
        _redFront(),
      ]);
    });

    test('senza chi ascolta il tentativo va avanti lo stesso', () async {
      final alone = AttemptPresenter(
        orchestrator,
        now: () => nowMs,
        orientation: orientationPreference,
      );
      addTearDown(alone.dispose);

      await reachMemo();
      nowMs = 5000;

      expect(alone.state.phase, SessionPhase.memo);
      expect(alone.finish(), isTrue);
      await settle();
      expect(alone.state.phase, SessionPhase.ending);
    });
  });

  group('AttemptPresenter: chiusura', () {
    test('dopo dispose non emette più e non chiude il tentativo', () async {
      await presenter.dispose();

      await expectLater(presenter.changes, emitsDone);
      await connectCube(CubeState.solved);
      expect(orchestrator.startAttempt(), isTrue);
    });
  });
}
