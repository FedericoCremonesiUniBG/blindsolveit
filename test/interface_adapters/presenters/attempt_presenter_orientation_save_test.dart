import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_presenter.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/session_orchestrator.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_screen_wake_lock.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/stream_helpers.dart';

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  late ConnectionManager manager;
  late SessionOrchestrator orchestrator;
  late OrientationPreference orientationPreference;

  // Le scelte che la richiamata ha ricevuto, e l'orientamento che la
  // preferenza in memoria aveva in quel momento.
  late List<Orientation> received;
  late List<Orientation> heldAtCall;

  setUp(() {
    manager = ConnectionManager(FakeCubeConnection());
    orientationPreference = OrientationPreference();
    received = [];
    heldAtCall = [];
    orchestrator = SessionOrchestrator(
      manager,
      MethodConfigService(),
      generateScramble: () async => readMoves("R U' F2"),
      now: () => 0,
      screenWakeLock: FakeScreenWakeLock(),
      repository: FakeUserDataRepository(),
      readOrientation: () => orientationPreference.current,
    );
    addTearDown(manager.dispose);
    addTearDown(orchestrator.dispose);
  });

  /// Un presenter che dà le scelte a [onChosen].
  AttemptPresenter newPresenter([void Function(Orientation)? onChosen]) {
    final presenter = AttemptPresenter(
      orchestrator,
      now: () => 0,
      orientation: orientationPreference,
      onOrientationChosen: onChosen,
    );
    addTearDown(presenter.dispose);
    return presenter;
  }

  /// Un presenter che registra le scelte.
  AttemptPresenter recordingPresenter() {
    return newPresenter((orientation) {
      received.add(orientation);
      heldAtCall.add(orientationPreference.current);
    });
  }

  group('AttemptPresenter: salvataggio della scelta', () {
    test("la scelta chiama la richiamata con l'orientamento", () {
      final presenter = recordingPresenter();

      presenter.chooseOrientation(_yellowTop());

      expect(received, [_yellowTop()]);
    });

    test('la chiama quando la scelta è già in memoria', () {
      final presenter = recordingPresenter();

      presenter.chooseOrientation(_yellowTop());

      expect(heldAtCall, [_yellowTop()]);
    });

    test("ogni scelta la chiama, nell'ordine", () {
      final presenter = recordingPresenter();

      presenter.chooseOrientation(_yellowTop());
      presenter.chooseOrientation(Orientation.standard);

      expect(received, [_yellowTop(), Orientation.standard]);
    });

    test('creare il presenter non la chiama', () {
      recordingPresenter();

      expect(received, isEmpty);
    });

    test('avviare il tentativo non la chiama', () async {
      final presenter = recordingPresenter();

      presenter.start();
      await settle();

      expect(received, isEmpty);
    });

    test('senza richiamata la scelta vale lo stesso', () async {
      final presenter = newPresenter();

      presenter.chooseOrientation(_yellowTop());
      await settle();

      expect(presenter.state.orientation, _yellowTop());
      expect(orientationPreference.current, _yellowTop());
    });

    test('la scelta si comunica anche con la richiamata', () async {
      final presenter = recordingPresenter();
      final states = collect(presenter.changes);

      presenter.chooseOrientation(_yellowTop());
      await settle();

      expect(states.single.orientation, _yellowTop());
    });
  });
}
