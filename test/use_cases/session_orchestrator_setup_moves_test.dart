import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/session_orchestrator.dart';

import '../fixtures/fake_cube_connection.dart';
import '../fixtures/fake_screen_wake_lock.dart';
import '../fixtures/fake_user_data_repository.dart';
import '../fixtures/move_text.dart';
import '../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

/// L'attesa delle mosse in ritardo, nei test, e il tempo da aspettare perché
/// sia finita.
const _lateWait = Duration(milliseconds: 150);
Future<void> _afterWait() =>
    Future<void>.delayed(const Duration(milliseconds: 250));

/// I dati di default con la setup move degli spigoli della lettera L uguale a
/// quella della lettera R.
SetupMovesData _changed() {
  return defaultSetupMovesData.replaced(
    const SetupMovesEntry.edgeSetup('L'),
    defaultSetupMovesData.algorithmOf(const SetupMovesEntry.edgeSetup('R'))!,
  );
}

void main() {
  late FakeCubeConnection connection;
  late FakeUserDataRepository repository;
  late ConnectionManager manager;
  late SessionOrchestrator orchestrator;

  // Come le setup moves scelte dall'utente: il test le cambia e conta quante
  // volte il SessionOrchestrator le legge.
  late SetupMovesData chosen;
  late int reads;
  late int nowMs;

  setUp(() {
    connection = FakeCubeConnection();
    repository = FakeUserDataRepository();
    manager = ConnectionManager(connection);
    chosen = defaultSetupMovesData;
    reads = 0;
    nowMs = 0;
    orchestrator = SessionOrchestrator(
      manager,
      MethodConfigService(),
      generateScramble: () async => readMoves("R U' F2"),
      now: () => nowMs,
      screenWakeLock: FakeScreenWakeLock(),
      repository: repository,
      lateMovesWait: _lateWait,
      readSetupMoves: () {
        reads++;
        return chosen;
      },
    );
    addTearDown(manager.dispose);
    addTearDown(orchestrator.dispose);
  });

  /// Connette il cubo finto e, se [known] non è null, ne rende noto lo stato.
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
    await settle();
  }

  /// Le mosse di [notation] eseguite sul cubo una dopo l'altra, a 100 ms
  /// l'una dall'altra a partire da [from].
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

  /// Porta il tentativo alla fine: lo scramble, una mossa in memo, una in
  /// esecuzione e il tocco all'istante 5000; poi aspetta il salvataggio.
  Future<void> finishAttempt() async {
    await startWith(CubeState.solved);
    await userMoves("R U' F F");
    await userMoves('U', from: 2000);
    nowMs = 5000;
    expect(orchestrator.finishAttempt(), isTrue);
    await _afterWait();
  }

  group('setup moves del tentativo', () {
    test('senza una fonte la copia non ha le setup moves', () async {
      final plain = SessionOrchestrator(
        manager,
        MethodConfigService(),
        generateScramble: () async => readMoves("R U' F2"),
        now: () => nowMs,
        screenWakeLock: FakeScreenWakeLock(),
        repository: repository,
      );
      addTearDown(plain.dispose);
      await connectCube(CubeState.solved);

      expect(plain.startAttempt(), isTrue);

      expect(plain.preferences!.setupMoves, isNull);
    });

    test('la copia ha le setup moves in uso', () async {
      chosen = _changed();

      await startWith(CubeState.solved);

      expect(orchestrator.preferences!.setupMoves, same(chosen));
    });

    test("si leggono quando il cubo è risolto, non all'avvio", () async {
      await startWith(null);
      expect(reads, 0);

      chosen = _changed();
      await orchestrator.confirmSolved();
      await settle();

      expect(reads, 1);
      expect(orchestrator.preferences!.setupMoves, same(chosen));
    });

    test('si leggono una volta sola per tentativo', () async {
      await startWith(CubeState.solved);
      final first = orchestrator.preferences;
      expect(reads, 1);

      await userMoves('R');
      await userMoves("U'", from: 1100);

      expect(reads, 1);
      expect(orchestrator.preferences, same(first));
    });

    test('un nuovo tentativo le legge di nuovo', () async {
      await startWith(CubeState.solved);
      orchestrator.cancelAttempt();
      chosen = _changed();

      expect(orchestrator.startAttempt(), isTrue);

      expect(reads, 2);
      expect(orchestrator.preferences!.setupMoves, same(chosen));
    });

    test('cambiarle durante il tentativo non lo tocca', () async {
      await startWith(CubeState.solved);

      chosen = _changed();
      await userMoves('R');

      expect(orchestrator.preferences!.setupMoves, same(defaultSetupMovesData));
    });

    test('il tentativo salvato ne porta la copia', () async {
      chosen = _changed();

      await finishAttempt();

      final saved = repository.saved.single.attempt.preferences;
      expect(saved.setupMoves, same(chosen));
    });
  });
}
