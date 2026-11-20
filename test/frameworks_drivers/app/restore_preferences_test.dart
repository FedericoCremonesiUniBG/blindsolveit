import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/restore_preferences.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/use_cases/interfaces/i_user_data_repository.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_screen_wake_lock.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/move_text.dart';

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// Le preferenze salvate con l'orientazione [orientation].
UserPreferences _savedWith(Orientation orientation) => UserPreferences(
  method: Method.oldPochmann,
  scheme: LetterScheme.speffz,
  orientation: orientation,
);

/// I dati di default con la setup move degli spigoli della lettera L uguale a
/// quella della lettera R.
SetupMovesData _changed() {
  return defaultSetupMovesData.replaced(
    const SetupMovesEntry.edgeSetup('L'),
    defaultSetupMovesData.algorithmOf(const SetupMovesEntry.edgeSetup('R'))!,
  );
}

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
  });

  /// Un contenitore con il cubo finto. Il deposito è quello finto di prova;
  /// se c'è [open], il deposito si apre con quella funzione.
  ProviderContainer newContainer([
    Future<IUserDataRepository> Function()? open,
  ]) {
    return ProviderContainer.test(
      overrides: [
        cubeConnectionProvider.overrideWithValue(FakeCubeConnection()),
        userDataRepositoryProvider.overrideWith((ref) async {
          return open == null ? repository : await open();
        }),
        screenWakeLockProvider.overrideWithValue(FakeScreenWakeLock()),
        scrambleGeneratorProvider.overrideWithValue(
          () async => readMoves("R U' F2"),
        ),
        cubeClockProvider.overrideWithValue(() => 0),
      ],
    );
  }

  group('restoreUserPreferences', () {
    test('senza dati salvati lascia i valori di default', () async {
      final container = newContainer();

      final complete = await restoreUserPreferences(container);

      expect(complete, isTrue);
      expect(
        container.read(orientationPreferenceProvider).current,
        Orientation.standard,
      );
      expect(
        container.read(setupMovesPreferenceProvider).current,
        defaultSetupMovesData,
      );
    });

    test("rimette l'orientazione salvata", () async {
      repository.preferences = _savedWith(_yellowTop());
      final container = newContainer();

      await restoreUserPreferences(container);

      expect(
        container.read(orientationPreferenceProvider).current,
        _yellowTop(),
      );
    });

    test('rimette le setup moves salvate', () async {
      repository.setupMoves = _changed();
      final container = newContainer();

      await restoreUserPreferences(container);

      expect(container.read(setupMovesPreferenceProvider).current, _changed());
    });

    test('non scrive nulla nel deposito', () async {
      repository.preferences = _savedWith(_yellowTop());
      repository.setupMoves = _changed();
      final container = newContainer();

      await restoreUserPreferences(container);

      expect(repository.preferencesSaveCalls, 0);
      expect(repository.setupMovesSaveCalls, 0);
    });

    test("una categoria illeggibile non blocca l'altra", () async {
      repository.preferencesFailure = StateError('lettura fallita');
      repository.setupMoves = _changed();
      final container = newContainer();

      final complete = await restoreUserPreferences(container);

      expect(complete, isFalse);
      expect(
        container.read(orientationPreferenceProvider).current,
        Orientation.standard,
      );
      expect(container.read(setupMovesPreferenceProvider).current, _changed());
    });

    test("se il database non si apre l'app parte lo stesso", () async {
      final container = newContainer(
        () async => throw StateError('database non disponibile'),
      );

      final complete = await restoreUserPreferences(
        container,
        timeout: const Duration(milliseconds: 200),
      );

      expect(complete, isFalse);
      expect(
        container.read(orientationPreferenceProvider).current,
        Orientation.standard,
      );
      expect(
        container.read(setupMovesPreferenceProvider).current,
        defaultSetupMovesData,
      );
    });

    test('se il database non risponde non aspetta oltre', () async {
      final never = Completer<IUserDataRepository>();
      final container = newContainer(() => never.future);

      final complete = await restoreUserPreferences(
        container,
        timeout: const Duration(milliseconds: 100),
      );

      expect(complete, isFalse);
    });

    test("il tentativo parte dall'orientazione salvata", () async {
      repository.preferences = _savedWith(_yellowTop());
      final container = newContainer();
      await restoreUserPreferences(container);

      final presenter = await container.read(attemptPresenterProvider.future);

      expect(presenter.state.orientation, _yellowTop());
    });
  });
}
