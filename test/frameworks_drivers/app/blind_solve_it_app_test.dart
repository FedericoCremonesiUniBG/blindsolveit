import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/blind_solve_it_app.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';

import '../../fixtures/fake_cube_connection.dart';

void main() {
  /// L'app come la avvia `main`, ma con la connessione al cubo finta.
  Widget app() {
    return ProviderScope(
      overrides: [
        cubeConnectionProvider.overrideWithValue(FakeCubeConnection()),
      ],
      child: const BlindSolveItApp(),
    );
  }

  /// La luminosità del tema che le schermate vedono.
  Brightness themeBrightness(WidgetTester tester) {
    return Theme.of(tester.element(find.byType(HomeScreen))).brightness;
  }

  testWidgets('parte dalla schermata iniziale, con il titolo', (tester) async {
    await tester.pumpWidget(app());

    expect(find.byType(HomeScreen), findsOneWidget);
    expect(find.text(AppStrings.appTitle), findsOneWidget);
  });

  testWidgets('con il sistema in tema chiaro usa il tema chiaro', (
    tester,
  ) async {
    await tester.pumpWidget(app());

    expect(themeBrightness(tester), Brightness.light);
  });

  testWidgets('con il sistema in tema scuro usa il tema scuro', (tester) async {
    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);

    await tester.pumpWidget(app());

    expect(themeBrightness(tester), Brightness.dark);
  });

  testWidgets('cambia tema quando lo cambia il sistema', (tester) async {
    await tester.pumpWidget(app());
    expect(themeBrightness(tester), Brightness.light);

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpAndSettle();

    expect(themeBrightness(tester), Brightness.dark);
  });
}
