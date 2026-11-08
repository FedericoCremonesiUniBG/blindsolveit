import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/live_cube_view.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

void main() {
  late FakeCubeConnection connection;

  setUp(() {
    connection = FakeCubeConnection();
  });

  /// La vista dal vivo con la connessione finta. Sta dentro uno scorrimento,
  /// perché il cubo è un quadrato largo quanto lo schermo e può essere più
  /// alto dello spazio che resta.
  Future<void> showView(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [cubeConnectionProvider.overrideWithValue(connection)],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: LiveCubeView())),
        ),
      ),
    );
  }

  /// Il contenitore dei provider della vista mostrata.
  ProviderContainer containerOf(WidgetTester tester) {
    return ProviderScope.containerOf(tester.element(find.byType(LiveCubeView)));
  }

  /// Lascia arrivare gli eventi dei flussi e ridisegna la vista.
  Future<void> refresh(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  /// Connette il cubo e lascia arrivare gli eventi.
  Future<void> connectCube(WidgetTester tester) async {
    final manager = containerOf(tester).read(connectionManagerProvider);
    await tester.runAsync(() => manager.connect(_cube));
    await refresh(tester);
  }

  /// Connette il cubo e gli fa conoscere lo stato [state].
  Future<void> connectAndKnow(WidgetTester tester, CubeState state) async {
    await connectCube(tester);
    connection.setKnownState(state);
    await refresh(tester);
  }

  /// Quanto è visibile il cubo: 1 in piena luce, meno se non è il cubo reale.
  double cubeOpacity(WidgetTester tester) {
    final opacity = find.descendant(
      of: find.byType(LiveCubeView),
      matching: find.byType(Opacity),
    );
    return tester.widget<Opacity>(opacity).opacity;
  }

  group('che cosa dice la vista', () {
    testWidgets('a cubo non connesso dice che non segue nessun cubo', (
      tester,
    ) async {
      await showView(tester);

      expect(find.text(AppStrings.liveCubeDisconnected), findsOneWidget);
      expect(find.text(AppStrings.liveCubeUnknownState), findsNothing);
      expect(cubeOpacity(tester), 0.35);
    });

    testWidgets('a cubo connesso senza stato noto dice che è sconosciuto', (
      tester,
    ) async {
      await showView(tester);

      await connectCube(tester);

      expect(find.text(AppStrings.liveCubeUnknownState), findsOneWidget);
      expect(find.text(AppStrings.liveCubeDisconnected), findsNothing);
      expect(cubeOpacity(tester), 0.35);
    });

    testWidgets('con lo stato noto non ha messaggi e il cubo è pieno', (
      tester,
    ) async {
      await showView(tester);

      await connectAndKnow(tester, CubeState.solved);

      expect(find.text(AppStrings.liveCubeDisconnected), findsNothing);
      expect(find.text(AppStrings.liveCubeUnknownState), findsNothing);
      expect(cubeOpacity(tester), 1.0);
    });

    testWidgets('una disconnessione riporta il messaggio', (tester) async {
      await showView(tester);
      await connectAndKnow(tester, CubeState.solved);

      connection.dropConnection();
      await refresh(tester);

      expect(find.text(AppStrings.liveCubeDisconnected), findsOneWidget);
      expect(cubeOpacity(tester), 0.35);
    });

    testWidgets('uno stato che torna sconosciuto riporta il messaggio', (
      tester,
    ) async {
      await showView(tester);
      await connectAndKnow(tester, CubeState.solved);

      connection.setStateUnknown();
      await refresh(tester);

      expect(find.text(AppStrings.liveCubeUnknownState), findsOneWidget);
      expect(cubeOpacity(tester), 0.35);
    });
  });

  group('il cubo disegnato', () {
    testWidgets("è la scena condivisa dell'app", (tester) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);

      final view = tester.widget<Cube3DRendererView>(
        find.byType(Cube3DRendererView),
      );

      expect(view.renderer, same(renderer));
    });

    testWidgets('una mossa del cubo gira sulla scena e poi finisce', (
      tester,
    ) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);
      await connectAndKnow(tester, CubeState.solved);

      connection.setKnownState(
        CubeState.solved.apply(const Move(Face.right, Turn.clockwise)),
      );
      await refresh(tester);

      expect(renderer.isAnimating, isTrue);
      await tester.pump(const Duration(milliseconds: 300));
      expect(renderer.isAnimating, isFalse);
      // R porta la colonna destra della faccia davanti in alto.
      expect(renderer.stickerColor(Face.up, 2), cubeFaceColors[Face.front]);
      expect(renderer.stickerColor(Face.up, 0), cubeFaceColors[Face.up]);
    });
  });
}
