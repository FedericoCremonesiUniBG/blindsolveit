import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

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
