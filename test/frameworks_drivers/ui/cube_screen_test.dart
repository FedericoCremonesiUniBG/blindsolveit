import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/connection_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/live_cube_view.dart';

import '../../fixtures/fake_cube_connection.dart';

void main() {
  /// La schermata del cubo con la connessione finta, su uno schermo largo
  /// [width] e alto 800.
  Future<void> showScreen(WidgetTester tester, {double width = 400}) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cubeConnectionProvider.overrideWithValue(FakeCubeConnection()),
        ],
        child: const MaterialApp(home: CubeScreen()),
      ),
    );
  }

  group('CubeScreen', () {
    testWidgets('mostra il titolo e la vista del cubo', (tester) async {
      await showScreen(tester);

      expect(find.text(AppStrings.sectionCube), findsOneWidget);
      expect(find.byType(LiveCubeView), findsOneWidget);
    });

    testWidgets('il pulsante del Bluetooth apre la schermata di connessione', (
      tester,
    ) async {
      await showScreen(tester);

      await tester.tap(find.byTooltip(AppStrings.connectionOpen));
      await tester.pumpAndSettle();

      expect(find.byType(ConnectionScreen), findsOneWidget);
    });

    testWidgets('il cubo riempie la larghezza meno i margini', (tester) async {
      await showScreen(tester, width: 360);

      // 360 meno due margini da 16.
      expect(tester.getSize(find.byType(LiveCubeView)).width, 328);
      expect(tester.getSize(find.byType(Cube3DView)), const Size(328, 328));
    });
  });
}
