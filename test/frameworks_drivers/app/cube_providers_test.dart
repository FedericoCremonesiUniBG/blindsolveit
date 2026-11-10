import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/device/wakelock_plus_screen_wake_lock.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_cube_driver.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/i_gan_transport.dart';
import 'package:blindsolveit/frameworks_drivers/gan_driver/universal_ble_gan_transport.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/interface_adapters/presenters/live_cube_presenter.dart';
import 'package:blindsolveit/interface_adapters/smart_cube_connector.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_cube_driver.dart';
import '../../fixtures/fake_gan_transport.dart';
import '../../fixtures/fake_screen_wake_lock.dart';
import '../../fixtures/stream_helpers.dart';

const _device = ScannedDevice(id: 'cube-1', name: 'GANi4_prova');
const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

void main() {
  group('catena delle dipendenze', () {
    test('senza sostituzioni si costruiscono gli oggetti veri', () {
      final container = ProviderContainer.test();

      final manager = container.read(connectionManagerProvider);

      expect(
        container.read(ganTransportProvider),
        isA<UniversalBleGanTransport>(),
      );
      expect(container.read(cubeDriverProvider), isA<GanCubeDriver>());
      expect(container.read(cubeConnectionProvider), isA<SmartCubeConnector>());
      expect(manager.status, const Disconnected());
    });

    test('ogni provider restituisce sempre lo stesso oggetto', () {
      final container = ProviderContainer.test();

      expect(
        container.read(connectionManagerProvider),
        same(container.read(connectionManagerProvider)),
      );
    });

    test('una ricerca arriva dal trasporto fino al manager', () async {
      final transport = FakeGanTransport();
      final container = ProviderContainer.test(
        overrides: [ganTransportProvider.overrideWithValue(transport)],
      );
      final manager = container.read(connectionManagerProvider);

      final found = collect(manager.findCubes());
      transport.findDevice(_device);
      await settle();

      expect(transport.scanPrefixes, ['GAN']);
      expect(found, [_cube]);
    });

    test('il connector usa il driver', () async {
      final driver = FakeCubeDriver();
      final container = ProviderContainer.test(
        overrides: [cubeDriverProvider.overrideWithValue(driver)],
      );
      final connection = container.read(cubeConnectionProvider);

      final found = collect(connection.findCubes());
      driver.findCube(_cube);
      await settle();

      expect(driver.calls, ['scan']);
      expect(found, [_cube]);
    });

    test('il manager usa la connessione', () async {
      final connection = FakeCubeConnection();
      final container = ProviderContainer.test(
        overrides: [cubeConnectionProvider.overrideWithValue(connection)],
      );
      final manager = container.read(connectionManagerProvider);

      await manager.connect(_cube);

      expect(manager.status, const Connected(_cube));
      expect(connection.calls, ['connect GANi4_prova']);
    });

    test('il presenter usa il manager', () {
      final connection = FakeCubeConnection();
      final container = ProviderContainer.test(
        overrides: [cubeConnectionProvider.overrideWithValue(connection)],
      );
      final presenter = container.read(connectionPresenterProvider);

      presenter.startSearch();

      expect(connection.calls, ['findCubes']);
    });

    test('il presenter è sempre lo stesso oggetto', () {
      final container = ProviderContainer.test();

      expect(
        container.read(connectionPresenterProvider),
        same(container.read(connectionPresenterProvider)),
      );
    });

    test('scena e presenter della vista dal vivo restano gli stessi', () {
      final container = ProviderContainer.test();

      expect(container.read(liveCubeRendererProvider), isA<Cube3DRenderer>());
      expect(
        container.read(liveCubeRendererProvider),
        same(container.read(liveCubeRendererProvider)),
      );
      expect(
        container.read(liveCubePresenterProvider),
        same(container.read(liveCubePresenterProvider)),
      );
    });

    test('la vista dal vivo segue lo stato del cubo fino alla scena', () async {
      final connection = FakeCubeConnection();
      final container = ProviderContainer.test(
        overrides: [cubeConnectionProvider.overrideWithValue(connection)],
      );
      final renderer = container.read(liveCubeRendererProvider);
      final presenter = container.read(liveCubePresenterProvider);
      await container.read(connectionManagerProvider).connect(_cube);

      connection.setKnownState(CubeState.solved);
      await settle();
      connection.setKnownState(
        CubeState.solved.apply(const Move(Face.right, Turn.clockwise)),
      );
      await settle();

      expect(presenter.status, LiveCubeStatus.following);
      expect(renderer.isAnimating, isTrue);
      renderer.advance(const Duration(seconds: 1));
      expect(renderer.isAnimating, isFalse);
      // R porta la colonna destra della faccia davanti in alto.
      expect(renderer.stickerColor(Face.up, 2), cubeFaceColors[Face.front]);
      expect(renderer.stickerColor(Face.up, 0), cubeFaceColors[Face.up]);
    });
  });

  group('schermo acceso', () {
    test('senza sostituzioni lo schermo si blocca con wakelock_plus', () {
      final container = ProviderContainer.test();

      expect(
        container.read(screenWakeLockProvider),
        isA<WakelockPlusScreenWakeLock>(),
      );
    });

    test('il blocco dello schermo si può sostituire', () {
      final fake = FakeScreenWakeLock();
      final container = ProviderContainer.test(
        overrides: [screenWakeLockProvider.overrideWithValue(fake)],
      );

      expect(container.read(screenWakeLockProvider), same(fake));
    });
  });

  group('chiusura', () {
    test('chiudere il container chiude i flussi di tutta la catena', () async {
      final container = ProviderContainer.test();
      final manager = container.read(connectionManagerProvider);
      final connection = container.read(cubeConnectionProvider);
      final driver = container.read(cubeDriverProvider);
      final transport = container.read(ganTransportProvider);
      final closed = Future.wait([
        expectLater(manager.statusChanges, emitsDone),
        expectLater(connection.moves, emitsDone),
        expectLater(driver.events, emitsDone),
        expectLater(transport.notifications, emitsDone),
      ]);

      container.dispose();

      await closed;
    });

    test('chiudere il container chiude il flusso del presenter', () async {
      final container = ProviderContainer.test();
      final presenter = container.read(connectionPresenterProvider);
      final closed = expectLater(presenter.changes, emitsDone);

      container.dispose();

      await closed;
    });

    test('chiudere il container chiude il flusso della vista', () async {
      final container = ProviderContainer.test();
      final presenter = container.read(liveCubePresenterProvider);
      final closed = expectLater(presenter.changes, emitsDone);

      container.dispose();

      await closed;
    });
  });

  group('uso in un widget', () {
    testWidgets('un widget legge i provider sostituiti', (tester) async {
      final connection = FakeCubeConnection();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [cubeConnectionProvider.overrideWithValue(connection)],
          child: MaterialApp(
            home: Consumer(
              builder: (context, ref, child) {
                final manager = ref.watch(connectionManagerProvider);
                return Text(manager.status.toString());
              },
            ),
          ),
        ),
      );

      expect(find.text('Disconnected()'), findsOneWidget);
    });
  });
}
