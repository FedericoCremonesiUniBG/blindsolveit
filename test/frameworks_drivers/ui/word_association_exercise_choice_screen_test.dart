import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_association_exercise_choice_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_association_exercise_screen.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';

import '../../fixtures/fake_user_data_repository.dart';

final _wf = LetterPair('W', 'F');

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
    repository.wordAssociations = WordAssociations({_wf: 'Wi-Fi'});
  });

  /// La scelta del verso con il deposito finto, su uno schermo alto.
  Future<void> showChoice(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 900));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        // Un provider che fallisce non si riprova da solo.
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
        ],
        child: const MaterialApp(home: WordAssociationExerciseChoiceScreen()),
      ),
    );
  }

  Future<void> open(WidgetTester tester, AssociationDirection direction) async {
    await tester.tap(find.byKey(associationExerciseDirectionKey(direction)));
    await tester.pumpAndSettle();
  }

  group('WordAssociationExerciseChoiceScreen: scelta', () {
    testWidgets('mostra il titolo e che cosa fare', (tester) async {
      await showChoice(tester);

      expect(find.text(AppStrings.associationsExerciseTitle), findsOneWidget);
      expect(
        find.text(AppStrings.associationsExerciseChoicePrompt),
        findsOneWidget,
      );
    });

    testWidgets('offre i due versi, con il nome e la spiegazione', (
      tester,
    ) async {
      await showChoice(tester);

      for (final direction in AssociationDirection.values) {
        expect(
          find.byKey(associationExerciseDirectionKey(direction)),
          findsOneWidget,
        );
        expect(
          find.text(AppStrings.associationsExerciseDirection(direction)),
          findsOneWidget,
        );
        expect(
          find.text(AppStrings.associationsExerciseDirectionHint(direction)),
          findsOneWidget,
        );
      }
    });

    testWidgets('non legge le associazioni finché non si sceglie', (
      tester,
    ) async {
      await showChoice(tester);
      await tester.pumpAndSettle();

      expect(repository.wordAssociationsLoadCalls, 0);
    });
  });

  group('WordAssociationExerciseChoiceScreen: apertura', () {
    testWidgets("dalla coppia alla parola apre quell'esercizio", (
      tester,
    ) async {
      await showChoice(tester);

      await open(tester, AssociationDirection.pairToWord);

      final screen = tester.widget<WordAssociationExerciseScreen>(
        find.byType(WordAssociationExerciseScreen),
      );
      expect(screen.direction, AssociationDirection.pairToWord);
      expect(find.text('W F'), findsOneWidget);
    });

    testWidgets("dalla parola alla coppia apre quell'esercizio", (
      tester,
    ) async {
      await showChoice(tester);

      await open(tester, AssociationDirection.wordToPair);

      final screen = tester.widget<WordAssociationExerciseScreen>(
        find.byType(WordAssociationExerciseScreen),
      );
      expect(screen.direction, AssociationDirection.wordToPair);
      expect(find.text('Wi-Fi'), findsOneWidget);
    });

    testWidgets("l'esercizio legge le associazioni salvate", (tester) async {
      await showChoice(tester);

      await open(tester, AssociationDirection.pairToWord);

      expect(repository.wordAssociationsLoadCalls, 1);
    });

    testWidgets('tornando indietro si rivede la scelta', (tester) async {
      await showChoice(tester);
      await open(tester, AssociationDirection.pairToWord);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(WordAssociationExerciseScreen), findsNothing);
      expect(
        find.text(AppStrings.associationsExerciseChoicePrompt),
        findsOneWidget,
      );
    });

    testWidgets("riaprendo l'esercizio il punteggio riparte da zero", (
      tester,
    ) async {
      await showChoice(tester);
      await open(tester, AssociationDirection.pairToWord);
      await tester.tap(find.byKey(associationExerciseRevealKey));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(associationExerciseRightKey));
      await tester.pumpAndSettle();
      expect(find.text('Giuste: 1 su 1'), findsOneWidget);
      await tester.pageBack();
      await tester.pumpAndSettle();

      await open(tester, AssociationDirection.pairToWord);

      expect(
        find.text(AppStrings.associationsExerciseScore(0, 0)),
        findsOneWidget,
      );
    });
  });

  group('WordAssociationExerciseChoiceScreen: una sola attività', () {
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
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets('non offre le sezioni né la connessione', (tester) async {
      await showChoice(tester);

      for (final section in AppSections.all) {
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });
  });
}
