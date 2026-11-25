import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_screen_wake_lock.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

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

  setUp(() {
    connection = FakeCubeConnection();
    repository = FakeUserDataRepository();
  });

  /// Un contenitore con il cubo e il deposito finti, uno scramble fisso e un
  /// orologio fermo.
  ProviderContainer newContainer() {
    return ProviderContainer.test(
      overrides: [
        cubeConnectionProvider.overrideWithValue(connection),
        userDataRepositoryProvider.overrideWith((ref) => repository),
        screenWakeLockProvider.overrideWithValue(FakeScreenWakeLock()),
        scrambleGeneratorProvider.overrideWithValue(
          () async => readMoves("R U' F2"),
        ),
        cubeClockProvider.overrideWithValue(() => 0),
      ],
    );
  }

  group('setupMovesPreferenceProvider', () {
    test('parte dai dati di default', () {
      final container = newContainer();

      final preference = container.read(setupMovesPreferenceProvider);

      expect(preference.current, defaultSetupMovesData);
    });

    test('è una sola per tutto il contenitore', () {
      final container = newContainer();

      container.read(setupMovesPreferenceProvider).replace(_changed());

      expect(container.read(setupMovesPreferenceProvider).current, _changed());
    });
  });

  group('userPreferencesServiceProvider', () {
    test('salva le preferenze in memoria sul deposito', () async {
      final container = newContainer();
      final service = await container.read(
        userPreferencesServiceProvider.future,
      );
      container.read(orientationPreferenceProvider).choose(_yellowTop());

      await service.savePreferences();

      expect(repository.preferences!.orientation, _yellowTop());
    });

    test('salva le setup moves in memoria sul deposito', () async {
      final container = newContainer();
      final service = await container.read(
        userPreferencesServiceProvider.future,
      );
      container.read(setupMovesPreferenceProvider).replace(_changed());

      await service.saveSetupMoves();

      expect(repository.setupMoves, _changed());
    });

    test('rimette in memoria quello che il deposito ha salvato', () async {
      final changed = _changed();
      repository.setupMoves = changed;
      final container = newContainer();
      final service = await container.read(
        userPreferencesServiceProvider.future,
      );

      await service.restore();

      expect(container.read(setupMovesPreferenceProvider).current, changed);
    });

    test('è lo stesso servizio a ogni lettura', () async {
      final container = newContainer();

      final first = await container.read(userPreferencesServiceProvider.future);
      final second = await container.read(
        userPreferencesServiceProvider.future,
      );

      expect(second, same(first));
    });
  });

  group('sessionOrchestratorProvider: setup moves', () {
    /// Connette il cubo risolto e avvia il tentativo dell'orchestratore.
    Future<void> startAttempt(ProviderContainer container) async {
      final orchestrator = await container.read(
        sessionOrchestratorProvider.future,
      );
      await container.read(connectionManagerProvider).connect(_cube);
      connection.setKnownState(CubeState.solved);
      await settle();
      expect(orchestrator.startAttempt(), isTrue);
    }

    test('senza scelte la copia del tentativo ha quelle di default', () async {
      final container = newContainer();

      await startAttempt(container);

      final orchestrator = container.read(sessionOrchestratorProvider).value!;
      expect(orchestrator.preferences!.setupMoves, defaultSetupMovesData);
    });

    test('la copia del tentativo ha le setup moves in uso', () async {
      final container = newContainer();
      container.read(setupMovesPreferenceProvider).replace(_changed());

      await startAttempt(container);

      final orchestrator = container.read(sessionOrchestratorProvider).value!;
      expect(orchestrator.preferences!.setupMoves, _changed());
    });
  });

  group('attemptPresenterProvider: vista del cubo', () {
    /// Connette il cubo risolto, sceglie [orientation] e avvia il tentativo: lo
    /// scramble `R U' F2` è pronto.
    Future<void> startScramble(
      ProviderContainer container,
      Orientation orientation,
    ) async {
      final presenter = await container.read(attemptPresenterProvider.future);
      await container.read(connectionManagerProvider).connect(_cube);
      connection.setKnownState(CubeState.solved);
      await settle();
      presenter.chooseOrientation(orientation);
      presenter.start();
      await settle();
      expect(presenter.state.phase, SessionPhase.scramble);
    }

    /// Esegue lo scramble sul cubo, mossa per mossa: il tentativo va in memo.
    Future<void> doScramble(ProviderContainer container) async {
      var state = CubeState.solved;
      var timestamp = 1000;
      for (final move in readMoves("R U' F F")) {
        state = state.apply(move);
        connection.setKnownState(state);
        connection.emitMove(TimedMove(move, timestamp));
        timestamp += 100;
        await settle();
      }
      final presenter = await container.read(attemptPresenterProvider.future);
      expect(presenter.state.phase, SessionPhase.memo);
    }

    /// Lascia finire le mosse e le rotazioni della vista 3D: senza una
    /// schermata che la disegna non avanzano da sole.
    void settleView(ProviderContainer container) {
      final renderer = container.read(liveCubeRendererProvider);
      while (renderer.isAnimating) {
        renderer.advance(const Duration(milliseconds: 100));
      }
    }

    test('senza un tentativo la vista è nello standard', () async {
      final container = newContainer();

      await container.read(attemptPresenterProvider.future);

      expect(
        container.read(liveCubePresenterProvider).hand,
        Orientation.standard,
      );
    });

    test('durante lo scramble la vista resta nello standard', () async {
      final container = newContainer();

      await startScramble(container, _yellowTop());

      expect(
        container.read(liveCubePresenterProvider).hand,
        Orientation.standard,
      );
    });

    test("da memo la vista è nell'orientamento scelto", () async {
      final container = newContainer();
      await startScramble(container, _yellowTop());

      await doScramble(container);

      settleView(container);

      final live = container.read(liveCubePresenterProvider);
      expect(live.hand, _yellowTop());
      final renderer = container.read(liveCubeRendererProvider);
      expect(renderer.orientation, _yellowTop());
    });

    test('il tocco riporta la vista allo standard', () async {
      final container = newContainer();
      await startScramble(container, _yellowTop());
      await doScramble(container);
      final presenter = await container.read(attemptPresenterProvider.future);

      expect(presenter.finish(), isTrue);
      await settle();

      expect(
        container.read(liveCubePresenterProvider).hand,
        Orientation.standard,
      );
      expect(
        container.read(liveCubeRendererProvider).orientation,
        Orientation.standard,
      );
    });

    test("l'uscita dalla schermata riporta la vista allo standard", () async {
      final container = newContainer();
      await startScramble(container, _yellowTop());
      await doScramble(container);
      final presenter = await container.read(attemptPresenterProvider.future);

      presenter.leave();
      await settle();

      expect(
        container.read(liveCubePresenterProvider).hand,
        Orientation.standard,
      );
    });

    test("la rotazione fatta a mano si azzera all'inizio del memo", () async {
      final container = newContainer();
      await startScramble(container, Orientation.standard);
      final live = container.read(liveCubePresenterProvider);
      live.rotateView(RotationAxis.x, Turn.clockwise);
      expect(live.isViewTurned, isTrue);

      await doScramble(container);

      expect(live.isViewTurned, isFalse);
    });

    test('la rotazione fatta a mano si azzera alla fine', () async {
      final container = newContainer();
      await startScramble(container, _yellowTop());
      await doScramble(container);
      final live = container.read(liveCubePresenterProvider);
      live.rotateView(RotationAxis.y, Turn.clockwise);
      expect(live.isViewTurned, isTrue);
      final presenter = await container.read(attemptPresenterProvider.future);

      presenter.leave();
      await settle();

      expect(live.isViewTurned, isFalse);
    });
  });

  group('attemptPresenterProvider: salvataggio della scelta', () {
    test("la scelta dell'orientamento salva le preferenze", () async {
      final container = newContainer();
      final presenter = await container.read(attemptPresenterProvider.future);

      presenter.chooseOrientation(_yellowTop());
      await settle();

      expect(repository.preferencesSaveCalls, 1);
      expect(repository.preferences!.orientation, _yellowTop());
    });

    test("ogni scelta salva, e vale l'ultima", () async {
      final container = newContainer();
      final presenter = await container.read(attemptPresenterProvider.future);

      presenter.chooseOrientation(_yellowTop());
      presenter.chooseOrientation(Orientation.standard);
      await settle();

      expect(repository.preferencesSaveCalls, 2);
      expect(repository.preferences!.orientation, Orientation.standard);
    });

    test('non salva finché non si sceglie', () async {
      final container = newContainer();

      await container.read(attemptPresenterProvider.future);
      await settle();

      expect(repository.preferencesSaveCalls, 0);
      expect(repository.preferences, isNull);
    });

    test('non salva le setup moves', () async {
      final container = newContainer();
      final presenter = await container.read(attemptPresenterProvider.future);

      presenter.chooseOrientation(_yellowTop());
      await settle();

      expect(repository.setupMovesSaveCalls, 0);
    });

    test('se il salvataggio fallisce la scelta vale lo stesso', () async {
      repository.preferencesFailure = StateError('scrittura fallita');
      final container = newContainer();
      final presenter = await container.read(attemptPresenterProvider.future);

      presenter.chooseOrientation(_yellowTop());
      await settle();

      expect(repository.preferencesSaveCalls, 1);
      expect(repository.preferences, isNull);
      expect(presenter.state.orientation, _yellowTop());
      expect(
        container.read(orientationPreferenceProvider).current,
        _yellowTop(),
      );
    });
  });
}
