import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_choice_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_exercise_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_screen.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_user_data_repository.dart';

const _scoreKey = ValueKey('setup-exercise-score');
const _revealKey = ValueKey('setup-exercise-reveal');

void main() {
  late FakeUserDataRepository repository;
  late FakeCubeConnection connection;
  late SetupMovesPreference preference;

  setUp(() {
    repository = FakeUserDataRepository();
    connection = FakeCubeConnection();
    preference = SetupMovesPreference();
  });

  /// L'elenco delle setup moves e degli algoritmi, su uno schermo alto.
  Future<void> showList(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
          cubeConnectionProvider.overrideWithValue(connection),
          setupMovesPreferenceProvider.overrideWithValue(preference),
        ],
        child: const MaterialApp(home: SetupMovesScreen()),
      ),
    );
    await tester.pump();
  }

  Future<void> openChoice(WidgetTester tester) async {
    await tester.tap(find.byKey(setupExerciseOpenKey));
    await tester.pumpAndSettle();
  }

  Future<void> openExercise(
    WidgetTester tester, [
    ExerciseCategory category = ExerciseCategory.edges,
  ]) async {
    await openChoice(tester);
    await tester.tap(find.byKey(setupExerciseCategoryKey(category)));
    await tester.pumpAndSettle();
  }

  group("Elenco: pulsante dell'esercizio", () {
    testWidgets("l'elenco ha il pulsante per esercitarsi", (tester) async {
      await showList(tester);

      expect(find.byKey(setupExerciseOpenKey), findsOneWidget);
      expect(find.text(AppStrings.setupExerciseOpen), findsOneWidget);
      expect(find.byType(SetupMovesExerciseChoiceScreen), findsNothing);
      expect(find.byType(SetupMovesExerciseScreen), findsNothing);
    });

    testWidgets("il pulsante apre la scelta dell'esercizio", (tester) async {
      await showList(tester);

      await openChoice(tester);

      expect(find.byType(SetupMovesExerciseChoiceScreen), findsOneWidget);
      expect(find.text(AppStrings.setupExerciseTitle), findsOneWidget);
      expect(find.byType(SetupMovesExerciseScreen), findsNothing);
    });

    testWidgets("dalla scelta non si vede l'elenco", (tester) async {
      await showList(tester);

      await openChoice(tester);

      expect(find.text(AppStrings.setupMovesIntro), findsNothing);
      expect(find.byKey(setupExerciseOpenKey), findsNothing);
    });

    testWidgets("tornando dalla scelta si ritrova l'elenco", (tester) async {
      await showList(tester);
      await openChoice(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SetupMovesExerciseChoiceScreen), findsNothing);
      expect(find.byType(SetupMovesScreen), findsOneWidget);
      expect(find.text(AppStrings.setupMovesIntro), findsOneWidget);
    });

    testWidgets("scegliere un ambito apre l'esercizio", (tester) async {
      await showList(tester);

      await openExercise(tester, ExerciseCategory.corners);

      expect(find.byType(SetupMovesExerciseScreen), findsOneWidget);
      const corners = ExerciseCategory.corners;
      expect(
        find.text(AppStrings.setupExerciseScreenTitle(corners)),
        findsOneWidget,
      );
    });

    testWidgets("dall'esercizio non si vede l'elenco", (tester) async {
      await showList(tester);

      await openExercise(tester);

      expect(find.text(AppStrings.setupMovesIntro), findsNothing);
      expect(find.byKey(setupExerciseOpenKey), findsNothing);
    });

    testWidgets("tornando dall'esercizio si ritrova la scelta", (tester) async {
      await showList(tester);
      await openExercise(tester);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SetupMovesExerciseScreen), findsNothing);
      expect(find.byType(SetupMovesExerciseChoiceScreen), findsOneWidget);
    });

    testWidgets('ogni apertura riparte con il punteggio a zero', (
      tester,
    ) async {
      await showList(tester);
      await openExercise(tester);
      await tester.tap(find.byKey(_revealKey));
      await tester.pumpAndSettle();
      expect(
        tester.widget<Text>(find.byKey(_scoreKey)).data,
        AppStrings.setupExerciseScore(0, 1),
      );
      await tester.pageBack();
      await tester.pumpAndSettle();

      const edges = ExerciseCategory.edges;
      await tester.tap(find.byKey(setupExerciseCategoryKey(edges)));
      await tester.pumpAndSettle();

      expect(
        tester.widget<Text>(find.byKey(_scoreKey)).data,
        AppStrings.setupExerciseScore(0, 0),
      );
    });

    testWidgets("l'esercizio chiede le mosse in uso dell'utente", (
      tester,
    ) async {
      var data = preference.current;
      for (final entry in data.entries) {
        if (!data.algorithmOf(entry)!.isEmpty) {
          data = data.replaced(entry, SetupAlgorithm.parse('R U'));
        }
      }
      preference.replace(data);
      await showList(tester);
      await openExercise(tester);

      await tester.tap(find.byKey(_revealKey));
      await tester.pumpAndSettle();

      final line = tester.widget<Text>(
        find.byKey(setupExerciseSavedLineKey(0, 0)),
      );
      expect(line.data, contains('R U'));
    });
  });
}
