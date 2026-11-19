import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/transcription_providers.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  late FakeCubeConnection connection;

  setUp(() {
    connection = FakeCubeConnection();
  });

  /// Un contenitore con il cubo finto e, se c'è, la preferenza data.
  ProviderContainer newContainer({OrientationPreference? preference}) {
    return ProviderContainer.test(
      overrides: [
        cubeConnectionProvider.overrideWithValue(connection),
        if (preference != null)
          orientationPreferenceProvider.overrideWithValue(preference),
      ],
    );
  }

  group('transcriptionServiceProvider', () {
    test("senza scelta dell'utente parte dall'orientamento standard", () {
      final container = newContainer();
      container.listen(transcriptionServiceProvider, (previous, next) {});

      final service = container.read(transcriptionServiceProvider);

      expect(service.orientation, Orientation.standard);
      expect(service.phase, TranscriptionPhase.idle);
    });

    test("parte dall'orientamento scelto nelle preferenze", () {
      final container = newContainer(
        preference: OrientationPreference(_yellowTop()),
      );
      container.listen(transcriptionServiceProvider, (previous, next) {});

      final service = container.read(transcriptionServiceProvider);

      expect(service.orientation, _yellowTop());
    });

    test('la scelta fatta nella trascrizione non cambia le preferenze', () {
      final preference = OrientationPreference();
      final container = newContainer(preference: preference);
      container.listen(transcriptionServiceProvider, (previous, next) {});
      final service = container.read(transcriptionServiceProvider);

      service.chooseOrientation(_yellowTop());

      expect(service.orientation, _yellowTop());
      expect(preference.current, Orientation.standard);
    });

    test('ascolta le mosse del cubo del contenitore', () async {
      final container = newContainer();
      container.listen(transcriptionServiceProvider, (previous, next) {});
      final service = container.read(transcriptionServiceProvider);
      await container.read(connectionManagerProvider).connect(_cube);
      await settle();
      service.start();

      connection.emitMove(
        const TimedMove(Move(Face.right, Turn.clockwise), 1000),
      );
      await settle();

      expect(service.text, 'R');
    });

    test('finché qualcuno la ascolta è sempre la stessa trascrizione', () {
      final container = newContainer();
      container.listen(transcriptionServiceProvider, (previous, next) {});

      expect(
        container.read(transcriptionServiceProvider),
        same(container.read(transcriptionServiceProvider)),
      );
    });

    test('quando nessuno la ascolta riparte dalla scelta di allora', () async {
      final preference = OrientationPreference();
      final container = newContainer(preference: preference);
      final first = container.listen(
        transcriptionServiceProvider,
        (previous, next) {},
      );
      final firstService = first.read();
      expect(firstService.orientation, Orientation.standard);
      preference.choose(_yellowTop());

      first.close();
      await settle();
      final second = container.listen(
        transcriptionServiceProvider,
        (previous, next) {},
      );

      expect(second.read(), isNot(same(firstService)));
      expect(second.read().orientation, _yellowTop());
    });

    test('quando si scarta chiude i suoi flussi', () async {
      final container = newContainer();
      final subscription = container.listen(
        transcriptionServiceProvider,
        (previous, next) {},
      );
      final service = subscription.read();
      final closed = expectLater(service.changes, emitsDone);

      subscription.close();
      await settle();

      await closed;
    });
  });

  group('transcriptionPresenterProvider', () {
    test('sta sopra la trascrizione del contenitore', () async {
      final container = newContainer();
      container.listen(transcriptionPresenterProvider, (previous, next) {});
      final presenter = container.read(transcriptionPresenterProvider);
      await container.read(connectionManagerProvider).connect(_cube);
      await settle();

      presenter.start();

      expect(
        container.read(transcriptionServiceProvider).phase,
        TranscriptionPhase.recording,
      );
    });

    test('chiudere il contenitore chiude i flussi del presenter', () async {
      final container = newContainer();
      final presenter = container.read(transcriptionPresenterProvider);
      final service = container.read(transcriptionServiceProvider);
      final closed = Future.wait([
        expectLater(presenter.changes, emitsDone),
        expectLater(service.changes, emitsDone),
      ]);

      container.dispose();

      await closed;
    });
  });
}
