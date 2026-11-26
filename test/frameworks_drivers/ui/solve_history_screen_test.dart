import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/home_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_history_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_review_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/review_attempts.dart';

Finder _item(int id) => find.byKey(ValueKey('history-item-$id'));

Finder _noteIcon(int id) => find.byKey(ValueKey('history-note-$id'));

const _noteFieldKey = ValueKey('review-note-field');
const _noteSaveKey = ValueKey('review-note-save');
const _outcomeSectionKey = ValueKey('review-section-outcome');
const _deleteConfirmKey = ValueKey('delete-confirm');
const _deleteCancelKey = ValueKey('delete-cancel');

Finder _deleteIcon(int id) => find.byKey(ValueKey('history-delete-$id'));

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
  });

  /// Lo storico con il deposito finto, su uno schermo molto alto perché ci
  /// stiano tutte le voci e, aperta una revisione, tutte le sue sezioni.
  Future<void> showScreen(
    WidgetTester tester, {
    Widget home = const SolveHistoryScreen(),
    bool settle = true,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        // Un provider che fallisce non si riprova da solo: la prova guarda lo
        // stato di errore, senza timer in attesa.
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
          cubeConnectionProvider.overrideWithValue(FakeCubeConnection()),
        ],
        child: MaterialApp(home: home),
      ),
    );
    if (settle) {
      await tester.pump();
      await tester.pump();
      await tester.pump();
    }
  }

  group('SolveHistoryScreen: lettura', () {
    testWidgets("mostra l'attesa finché legge", (tester) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester, settle: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(AppStrings.sectionReview), findsOneWidget);
    });

    testWidgets('legge i riepiloghi una volta sola, senza le mosse', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(repository.loadCalls, 1);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(_item(1), findsOneWidget);
    });

    testWidgets('senza solve salvate lo dice', (tester) async {
      await showScreen(tester);

      expect(find.text(AppStrings.historyEmpty), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('dice che il database non si legge', (tester) async {
      repository.saved.add(reviewSaved());
      repository.loadFailure = StateError('database non leggibile');

      await showScreen(tester);

      expect(find.text(AppStrings.historyUnavailable), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
    });
  });

  group('SolveHistoryScreen: elenco', () {
    testWidgets('mostra una voce per solve, dalla più recente', (tester) async {
      repository.saved.addAll([
        reviewSaved(id: 1),
        reviewSaved(id: 2),
        reviewSaved(id: 3),
      ]);

      await showScreen(tester);

      expect(find.byType(ListTile), findsNWidgets(3));
      final top = [
        for (final id in [3, 2, 1]) tester.getTopLeft(_item(id)).dy,
      ];
      expect(top[0], lessThan(top[1]));
      expect(top[1], lessThan(top[2]));
    });

    testWidgets('un successo dice esito, tempo ufficiale, data e tempi', (
      tester,
    ) async {
      final saved = reviewSaved(outcome: Outcome.success);
      repository.saved.add(saved);
      final result = saved.result;

      await showScreen(tester);

      expect(
        find.text(
          AppStrings.historyTitle(
            Outcome.success,
            formatAttemptTime(result.totalTime),
          ),
        ),
        findsOneWidget,
      );
      expect(find.text(formatSavedAt(saved.savedAt)), findsOneWidget);
      expect(
        find.text(
          AppStrings.historyTimes(
            formatAttemptTime(result.memoTime),
            formatAttemptTime(result.executionTime),
            formatAttemptTime(result.totalTime),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('un +2 ha il tempo ufficiale con la penalità', (tester) async {
      final saved = reviewSaved(outcome: Outcome.plusTwo);
      repository.saved.add(saved);

      await showScreen(tester);

      expect(
        find.text(
          AppStrings.historyTitle(
            Outcome.plusTwo,
            formatAttemptTime(saved.result.officialTime!),
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets('un DNF ha solo la scritta DNF, senza tempo ufficiale', (
      tester,
    ) async {
      repository.saved.add(reviewSaved(outcome: Outcome.dnf));

      await showScreen(tester);

      expect(
        find.text(AppStrings.historyTitle(Outcome.dnf, null)),
        findsOneWidget,
      );
      expect(find.textContaining('DNF,'), findsNothing);
    });

    testWidgets('senza nota non ha indicatore né testo di nota', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(_noteIcon(1), findsNothing);
    });

    testWidgets('con una nota mostra indicatore e testo', (tester) async {
      repository.saved.add(reviewSaved(note: 'Lettera scambiata in memo'));

      await showScreen(tester);

      expect(_noteIcon(1), findsOneWidget);
      expect(find.text('Lettera scambiata in memo'), findsOneWidget);
    });

    testWidgets('con la sola causa mostra indicatore e causa', (tester) async {
      repository.saved.add(reviewSaved(userCauses: {ErrorCause.recall}));

      await showScreen(tester);

      expect(_noteIcon(1), findsOneWidget);
      expect(
        find.text(AppStrings.historyCauses({ErrorCause.recall})),
        findsOneWidget,
      );
      expect(find.text('Causa: Richiamo'), findsOneWidget);
    });

    testWidgets('con più cause le mostra tutte in una riga', (tester) async {
      repository.saved.add(
        reviewSaved(userCauses: {ErrorCause.recall, ErrorCause.memo}),
      );

      await showScreen(tester);

      expect(_noteIcon(1), findsOneWidget);
      expect(
        find.text(
          AppStrings.historyCauses({ErrorCause.recall, ErrorCause.memo}),
        ),
        findsOneWidget,
      );
      expect(find.text('Cause: Memorizzazione, Richiamo'), findsOneWidget);
    });

    testWidgets('con nota e cause mostra tutte e due', (tester) async {
      repository.saved.add(
        reviewSaved(
          note: 'Parità dimenticata',
          userCauses: {ErrorCause.parityError, ErrorCause.forgottenPieces},
        ),
      );

      await showScreen(tester);

      expect(find.text('Parità dimenticata'), findsOneWidget);
      expect(
        find.text(
          AppStrings.historyCauses({
            ErrorCause.parityError,
            ErrorCause.forgottenPieces,
          }),
        ),
        findsOneWidget,
      );
    });

    testWidgets('senza cause non c\'è la riga delle cause', (tester) async {
      repository.saved.add(reviewSaved(note: 'Solo una nota'));

      await showScreen(tester);

      expect(find.textContaining('Causa:'), findsNothing);
      expect(find.textContaining('Cause:'), findsNothing);
    });

    testWidgets('una nota lunga si accorcia a due righe', (tester) async {
      final note = List.filled(40, 'parola').join(' ');
      repository.saved.add(reviewSaved(note: note));

      await showScreen(tester);

      final text = tester.widget<Text>(find.text(note));
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
    });
  });

  group('SolveHistoryScreen: eliminazione', () {
    /// Lo storico con le solve 1, 2 e 3 e la conferma aperta per la solve [id].
    Future<void> askToDelete(WidgetTester tester, int id) async {
      repository.saved.addAll([
        reviewSaved(id: 1),
        reviewSaved(id: 2),
        reviewSaved(id: 3),
      ]);
      await showScreen(tester);
      await tester.tap(_deleteIcon(id));
      await tester.pumpAndSettle();
    }

    testWidgets('ogni voce ha il suo cestino con la descrizione', (
      tester,
    ) async {
      repository.saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);

      await showScreen(tester);

      for (final id in [1, 2]) {
        final button = tester.widget<IconButton>(_deleteIcon(id));
        expect(button.tooltip, AppStrings.deleteAttempt);
      }
      expect(find.byIcon(Icons.delete_outline), findsNWidgets(2));
    });

    testWidgets("la voce con una nota ha l'icona della nota e il cestino", (
      tester,
    ) async {
      repository.saved.addAll([
        reviewSaved(id: 1, note: 'Parità dimenticata'),
        reviewSaved(id: 2),
      ]);

      await showScreen(tester);

      expect(_noteIcon(1), findsOneWidget);
      expect(_deleteIcon(1), findsOneWidget);
      expect(_noteIcon(2), findsNothing);
      expect(_deleteIcon(2), findsOneWidget);
    });

    testWidgets('chiede conferma e non apre la revisione', (tester) async {
      await askToDelete(tester, 2);

      expect(find.text(AppStrings.deleteConfirmTitle), findsOneWidget);
      expect(repository.deleteCalls, 0);
      expect(find.byType(SolveReviewScreen), findsNothing);
    });

    testWidgets('annullando tutte le voci restano', (tester) async {
      await askToDelete(tester, 2);

      await tester.tap(find.byKey(_deleteCancelKey));
      await tester.pumpAndSettle();

      expect(repository.deleteCalls, 0);
      expect(_item(1), findsOneWidget);
      expect(_item(2), findsOneWidget);
      expect(_item(3), findsOneWidget);
      expect(find.text(AppStrings.deleteDone), findsNothing);
    });

    testWidgets('confermando la voce sparisce e le altre restano', (
      tester,
    ) async {
      await askToDelete(tester, 2);

      await tester.tap(find.byKey(_deleteConfirmKey));
      await tester.pumpAndSettle();

      expect([for (final item in repository.saved) item.id], [1, 3]);
      expect(_item(2), findsNothing);
      expect(_item(1), findsOneWidget);
      expect(_item(3), findsOneWidget);
      expect(find.text(AppStrings.deleteDone), findsOneWidget);
    });

    testWidgets("dopo l'eliminazione l'elenco si rilegge dal deposito", (
      tester,
    ) async {
      await askToDelete(tester, 1);
      expect(repository.loadCalls, 1);

      await tester.tap(find.byKey(_deleteConfirmKey));
      await tester.pumpAndSettle();

      expect(repository.loadCalls, 2);
    });

    testWidgets("eliminando l'ultima solve l'elenco è vuoto", (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);
      await tester.tap(_deleteIcon(1));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_deleteConfirmKey));
      await tester.pumpAndSettle();

      expect(repository.saved, isEmpty);
      expect(find.text(AppStrings.historyEmpty), findsOneWidget);
      expect(find.byType(ListTile), findsNothing);
    });

    testWidgets('con un errore del database la voce resta e lo dice', (
      tester,
    ) async {
      repository.deleteFailure = StateError('database non scrivibile');
      await askToDelete(tester, 3);

      await tester.tap(find.byKey(_deleteConfirmKey));
      await tester.pumpAndSettle();

      expect(repository.saved, hasLength(3));
      expect(_item(3), findsOneWidget);
      expect(find.text(AppStrings.deleteFailed), findsOneWidget);
    });
  });

  group('SolveHistoryScreen: apertura della revisione', () {
    testWidgets('il tocco su una voce apre la revisione di quella solve', (
      tester,
    ) async {
      repository.saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);
      await showScreen(tester);

      await tester.tap(_item(1));
      await tester.pumpAndSettle();

      final screen = tester.widget<SolveReviewScreen>(
        find.byType(SolveReviewScreen),
      );
      expect(screen.attemptId, 1);
      expect(find.byKey(const ValueKey('review-outcome')), findsOneWidget);
    });

    testWidgets("chiusa la revisione si torna all'elenco", (tester) async {
      repository.saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);
      await showScreen(tester);
      await tester.tap(_item(2));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SolveReviewScreen), findsNothing);
      expect(_item(1), findsOneWidget);
      expect(_item(2), findsOneWidget);
    });

    testWidgets("la nota scritta nella revisione compare nell'elenco", (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);
      expect(_noteIcon(1), findsNothing);
      await tester.tap(_item(1));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_outcomeSectionKey));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(_noteFieldKey), 'Ho dubitato su B');
      await tester.pump();
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(_noteIcon(1), findsOneWidget);
      expect(find.text('Ho dubitato su B'), findsOneWidget);
      expect(repository.saved.single.note, 'Ho dubitato su B');
    });

    testWidgets('riaperta la revisione mostra la nota scritta', (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);
      await tester.tap(_item(1));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_outcomeSectionKey));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(_noteFieldKey), 'Da rivedere');
      await tester.pump();
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pumpAndSettle();
      await tester.pageBack();
      await tester.pumpAndSettle();

      await tester.tap(_item(1));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(_outcomeSectionKey));
      await tester.pumpAndSettle();

      final field = tester.widget<TextField>(find.byKey(_noteFieldKey));
      expect(field.controller!.text, 'Da rivedere');
    });
  });

  group('SolveHistoryScreen: navigazione', () {
    testWidgets('non offre barra in basso, menu laterale né schede', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
      expect(scaffold.bottomNavigationBar, isNull);
      expect(scaffold.drawer, isNull);
      expect(scaffold.endDrawer, isNull);
      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      expect(find.byType(TabBar), findsNothing);
    });

    testWidgets("non porta a nessun'altra sezione", (tester) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      for (final section in AppSections.all) {
        if (section.title == AppStrings.sectionReview) {
          continue;
        }
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
    });

    testWidgets('dalla schermata iniziale la sezione apre lo storico', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester, home: const HomeScreen());

      await tester.tap(find.text(AppStrings.sectionReview));
      await tester.pumpAndSettle();

      expect(find.byType(SolveHistoryScreen), findsOneWidget);
      expect(_item(1), findsOneWidget);
    });
  });
}
