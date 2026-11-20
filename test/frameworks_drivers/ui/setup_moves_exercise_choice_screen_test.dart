import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_choice_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_screen.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/fake_cube_connection.dart';

const _questionKey = ValueKey('setup-exercise-question');

void main() {
  late FakeCubeConnection connection;
  late SetupMovesPreference preference;

  setUp(() {
    connection = FakeCubeConnection();
    preference = SetupMovesPreference();
  });

  /// La scelta dell'esercizio, su uno schermo alto.
  Future<void> showChoice(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          cubeConnectionProvider.overrideWithValue(connection),
          setupMovesPreferenceProvider.overrideWithValue(preference),
        ],
        child: const MaterialApp(home: SetupMovesExerciseChoiceScreen()),
      ),
    );
    await tester.pump();
  }

  Future<void> choose(WidgetTester tester, ExerciseCategory category) async {
    await tester.tap(find.byKey(setupExerciseCategoryKey(category)));
    await tester.pumpAndSettle();
  }

  group('SetupMovesExerciseChoiceScreen', () {
    testWidgets('mostra il titolo e che cosa fare', (tester) async {
      await showChoice(tester);

      expect(find.text(AppStrings.setupExerciseTitle), findsOneWidget);
      expect(find.text(AppStrings.setupExerciseChoicePrompt), findsOneWidget);
    });

    testWidgets('offre spigoli, angoli e soli algoritmi con la spiegazione', (
      tester,
    ) async {
      await showChoice(tester);

      for (final category in ExerciseCategory.values) {
        expect(find.byKey(setupExerciseCategoryKey(category)), findsOneWidget);
        expect(
          find.text(AppStrings.setupExerciseCategory(category)),
          findsOneWidget,
        );
        expect(
          find.text(AppStrings.setupExerciseCategoryHint(category)),
          findsOneWidget,
        );
      }
    });

    testWidgets('le scelte sono in ordine: spigoli, angoli, algoritmi', (
      tester,
    ) async {
      await showChoice(tester);

      final tops = [
        for (final category in ExerciseCategory.values)
          tester.getTopLeft(find.byKey(setupExerciseCategoryKey(category))).dy,
      ];

      expect(ExerciseCategory.values, [
        ExerciseCategory.edges,
        ExerciseCategory.corners,
        ExerciseCategory.algorithms,
      ]);
      expect(tops[0], lessThan(tops[1]));
      expect(tops[1], lessThan(tops[2]));
    });

    testWidgets("non apre l'esercizio finché non si sceglie", (tester) async {
      await showChoice(tester);

      expect(find.byType(SetupMovesExerciseScreen), findsNothing);
    });

    for (final category in ExerciseCategory.values) {
      testWidgets('scegliere ${category.name} apre il suo esercizio', (
        tester,
      ) async {
        await showChoice(tester);

        await choose(tester, category);

        final screen = tester.widget<SetupMovesExerciseScreen>(
          find.byType(SetupMovesExerciseScreen),
        );
        expect(screen.category, category);
        expect(
          find.text(AppStrings.setupExerciseScreenTitle(category)),
          findsOneWidget,
        );
      });
    }

    testWidgets("dall'esercizio si torna alla scelta", (tester) async {
      await showChoice(tester);
      await choose(tester, ExerciseCategory.corners);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SetupMovesExerciseScreen), findsNothing);
      expect(find.byType(SetupMovesExerciseChoiceScreen), findsOneWidget);
    });

    testWidgets('gli spigoli chiedono una lettera degli spigoli', (
      tester,
    ) async {
      await showChoice(tester);

      await choose(tester, ExerciseCategory.edges);

      final label = tester.widget<Text>(find.byKey(_questionKey)).data!;
      expect(label, startsWith('Spigoli, lettera'));
    });

    testWidgets('gli angoli chiedono una lettera degli angoli', (tester) async {
      await showChoice(tester);

      await choose(tester, ExerciseCategory.corners);

      final label = tester.widget<Text>(find.byKey(_questionKey)).data!;
      expect(label, startsWith('Angoli, lettera'));
    });

    testWidgets('i soli algoritmi chiedono un algoritmo o la parità', (
      tester,
    ) async {
      await showChoice(tester);

      await choose(tester, ExerciseCategory.algorithms);

      final label = tester.widget<Text>(find.byKey(_questionKey)).data!;
      expect(
        label,
        anyOf('Algoritmo degli spigoli', 'Algoritmo degli angoli', 'Parità'),
      );
    });

    testWidgets('non ha barra in basso, menu laterale né schede', (
      tester,
    ) async {
      await showChoice(tester);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(scaffold.endDrawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(NavigationRail), findsNothing);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('non offre le altre sezioni né la connessione', (tester) async {
      await showChoice(tester);

      for (final section in AppSections.all) {
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });
  });
}
