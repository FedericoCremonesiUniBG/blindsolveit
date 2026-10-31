import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';

import '../../fixtures/fake_cube_connection.dart';

void main() {
  testWidgets('il pulsante apre la schermata di connessione', (tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cubeConnectionProvider.overrideWithValue(FakeCubeConnection()),
        ],
        child: const MaterialApp(home: HomeScreen()),
      ),
    );

    await tester.tap(find.text(AppStrings.connectionOpen));
    await tester.pumpAndSettle();

    expect(find.text(AppStrings.connectionTitle), findsOneWidget);
    expect(find.text(AppStrings.connectionStart), findsOneWidget);
  });
}
