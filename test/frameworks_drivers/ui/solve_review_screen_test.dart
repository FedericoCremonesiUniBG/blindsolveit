import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_review_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_presenter.dart';

import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/review_attempts.dart';

const _positionKey = ValueKey('review-position');
const _playKey = ValueKey('review-play');
const _forwardKey = ValueKey('review-forward');
const _noteFieldKey = ValueKey('review-note-field');
const _noteCauseKey = ValueKey('review-note-cause');
const _noteSaveKey = ValueKey('review-note-save');

/// Una schermata da cui si apre la revisione della solve 1, per provare
/// l'apertura e il ritorno.
class _Opener extends StatelessWidget {
  const _Opener();

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: TextButton(
          onPressed: () => SolveReviewScreen.open(context, 1),
          child: const Text('Apri'),
        ),
      ),
    );
  }
}

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
  });

  /// La schermata (o [home]) con il deposito finto, su uno schermo molto alto
  /// perché ci stiano tutte le sezioni.
  Future<void> showScreen(
    WidgetTester tester, {
    Widget home = const SolveReviewScreen(attemptId: 1),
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

  String positionText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(_positionKey)).data!;

  group('SolveReviewScreen: lettura', () {
    testWidgets("mostra l'attesa finché legge", (tester) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester, settle: false);

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.text(AppStrings.reviewTitle), findsOneWidget);
    });

    testWidgets('legge la solve dal deposito, una volta sola', (tester) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(repository.loadCalls, 1);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(find.byKey(const ValueKey('review-outcome')), findsOneWidget);
    });

    testWidgets("dice che la solve non c'è", (tester) async {
      repository.saved.add(reviewSaved(id: 2));

      await showScreen(tester);

      expect(find.text(AppStrings.reviewNotFound), findsOneWidget);
      expect(find.byKey(const ValueKey('review-outcome')), findsNothing);
    });

    testWidgets('dice che il database non si legge', (tester) async {
      repository.saved.add(reviewSaved());
      repository.loadFailure = StateError('database non leggibile');

      await showScreen(tester);

      expect(find.text(AppStrings.reviewUnavailable), findsOneWidget);
      expect(find.byKey(const ValueKey('review-outcome')), findsNothing);
    });
  });

  group('SolveReviewScreen: esito e tempi', () {
    testWidgets("un DNF ha l'esito e non ha il tempo ufficiale", (
      tester,
    ) async {
      repository.saved.add(reviewSaved(outcome: Outcome.dnf));

      await showScreen(tester);

      final outcome = tester.widget<Text>(
        find.byKey(const ValueKey('review-outcome')),
      );
      expect(outcome.data, AppStrings.attemptResultDnf);
      expect(find.text(AppStrings.attemptTimeOfficial), findsNothing);
    });

    testWidgets('un successo ha il tempo ufficiale uguale al totale', (
      tester,
    ) async {
      final saved = reviewSaved(outcome: Outcome.success);
      repository.saved.add(saved);

      await showScreen(tester);

      final outcome = tester.widget<Text>(
        find.byKey(const ValueKey('review-outcome')),
      );
      expect(outcome.data, AppStrings.attemptResultSuccess);
      expect(find.text(AppStrings.attemptTimeOfficial), findsOneWidget);
      // Il totale e il tempo ufficiale sono uguali: due righe con lo stesso
      // tempo.
      expect(
        find.text(formatAttemptTime(saved.result.totalTime)),
        findsNWidgets(2),
      );
    });

    testWidgets('un +2 ha il tempo ufficiale con la penalità', (tester) async {
      final saved = reviewSaved(outcome: Outcome.plusTwo);
      repository.saved.add(saved);

      await showScreen(tester);

      final outcome = tester.widget<Text>(
        find.byKey(const ValueKey('review-outcome')),
      );
      expect(outcome.data, AppStrings.attemptResultPlusTwo);
      expect(
        find.text(formatAttemptTime(saved.result.officialTime!)),
        findsOneWidget,
      );
    });

    testWidgets('mostra memo, esecuzione e totale', (tester) async {
      final saved = reviewSaved();
      repository.saved.add(saved);

      await showScreen(tester);

      expect(find.text(AppStrings.attemptTimeMemo), findsOneWidget);
      expect(find.text(AppStrings.attemptTimeExecution), findsOneWidget);
      expect(find.text(AppStrings.attemptTimeTotal), findsOneWidget);
      expect(
        find.text(formatAttemptTime(saved.result.memoTime)),
        findsOneWidget,
      );
      expect(
        find.text(formatAttemptTime(saved.result.executionTime)),
        findsOneWidget,
      );
      expect(
        find.text(formatAttemptTime(saved.result.totalTime)),
        findsOneWidget,
      );
    });

    testWidgets("mostra quando è stata salvata, nell'ora locale", (
      tester,
    ) async {
      final saved = reviewSaved(savedAt: DateTime.utc(2026, 11, 12, 10, 30));
      repository.saved.add(saved);

      await showScreen(tester);

      expect(
        find.text(AppStrings.reviewSavedAt(formatSavedAt(saved.savedAt))),
        findsOneWidget,
      );
    });
  });

  group('SolveReviewScreen: riproduzione e mosse', () {
    testWidgets('mostra la riproduzione ferma prima della prima mossa', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(find.text(AppStrings.reviewReplayTitle), findsOneWidget);
      expect(positionText(tester), AppStrings.reviewPosition(0, 4));
    });

    testWidgets('la mossa successiva avanza la riproduzione', (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);

      await tester.tap(find.byKey(_forwardKey));
      await tester.pumpAndSettle();

      expect(positionText(tester), AppStrings.reviewPosition(1, 4));
    });

    testWidgets("elenca le mosse dell'esecuzione", (tester) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(find.text(AppStrings.reviewMovesTitle), findsOneWidget);
      for (var index = 0; index < 4; index++) {
        expect(
          find.byKey(ValueKey('review-move-$index')),
          findsOneWidget,
          reason: 'mossa $index',
        );
      }
    });

    testWidgets('toccare una mossa porta la riproduzione dopo di lei', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);

      await tester.tap(find.byKey(const ValueKey('review-move-2')));
      await tester.pumpAndSettle();

      expect(positionText(tester), AppStrings.reviewPosition(3, 4));
    });

    testWidgets('senza mosse dice che la solve non è cominciata', (
      tester,
    ) async {
      repository.saved.add(reviewSaved(attempt: reviewAttempt(moves: '')));

      await showScreen(tester);

      expect(find.text(AppStrings.reviewNoMoves), findsOneWidget);
      expect(find.text(AppStrings.reviewMovesTitle), findsNothing);
      expect(find.byKey(_playKey), findsNothing);
    });
  });

  group('SolveReviewScreen: lettere e cause', () {
    testWidgets('un tentativo di Old Pochmann ha il confronto delle lettere', (
      tester,
    ) async {
      final saved = reviewSaved();
      repository.saved.add(saved);
      expect(const SolveReviewPresenter().review(saved).hasAnalysis, isTrue);

      await showScreen(tester);

      expect(find.text(AppStrings.reviewLettersTitle), findsOneWidget);
      expect(find.byKey(const ValueKey('review-parity')), findsOneWidget);
    });

    testWidgets('un DNF mostra le cause possibili', (tester) async {
      final saved = reviewSaved(outcome: Outcome.dnf);
      repository.saved.add(saved);
      final review = const SolveReviewPresenter().review(saved);
      expect(review.hypotheses, isNotEmpty);

      await showScreen(tester);

      expect(find.text(AppStrings.reviewDiagnosisTitle), findsOneWidget);
      expect(find.text(AppStrings.reviewHypothesesHint), findsOneWidget);
      expect(find.byKey(const ValueKey('review-hypothesis-0')), findsOneWidget);
    });

    testWidgets('toccare una causa porta la riproduzione al suo punto', (
      tester,
    ) async {
      final saved = reviewSaved(outcome: Outcome.dnf);
      repository.saved.add(saved);
      final review = const SolveReviewPresenter().review(saved);
      final index = review.hypotheses.indexWhere(
        (hypothesis) => hypothesis.point.moveCount > 0,
      );
      expect(index, isNonNegative);
      final firstMove = review.hypotheses[index].point.firstMove;
      await showScreen(tester);

      await tester.tap(find.byKey(ValueKey('review-hypothesis-$index')));
      await tester.pumpAndSettle();

      expect(positionText(tester), AppStrings.reviewPosition(firstMove, 4));
    });

    testWidgets('un successo dice che non ci sono errori', (tester) async {
      repository.saved.add(reviewSaved(outcome: Outcome.success));

      await showScreen(tester);

      expect(find.text(AppStrings.reviewSuccessNoErrors), findsOneWidget);
      expect(find.text(AppStrings.reviewHypothesesHint), findsNothing);
    });
  });

  group('SolveReviewScreen: nota', () {
    String fieldText(WidgetTester tester) =>
        tester.widget<TextField>(find.byKey(_noteFieldKey)).controller!.text;

    testWidgets('in fondo ha la nota, vuota se la solve non ne ha', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(find.text(AppStrings.reviewNoteTitle), findsOneWidget);
      expect(fieldText(tester), isEmpty);
      final cause = tester.widget<DropdownButton<ErrorCause?>>(
        find.byKey(_noteCauseKey),
      );
      expect(cause.value, isNull);
    });

    testWidgets('parte dalla nota e dalla causa salvate', (tester) async {
      repository.saved.add(
        reviewSaved(note: 'Mi sono confuso', userCause: ErrorCause.recall),
      );

      await showScreen(tester);

      expect(fieldText(tester), 'Mi sono confuso');
      final cause = tester.widget<DropdownButton<ErrorCause?>>(
        find.byKey(_noteCauseKey),
      );
      expect(cause.value, ErrorCause.recall);
    });

    testWidgets('ogni esito ha la sua nota', (tester) async {
      for (final outcome in Outcome.values) {
        repository.saved
          ..clear()
          ..add(reviewSaved(outcome: outcome));

        await showScreen(tester);

        expect(find.byKey(_noteFieldKey), findsOneWidget, reason: '$outcome');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('salva la nota della solve aperta', (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);

      await tester.enterText(find.byKey(_noteFieldKey), 'Parità dimenticata');
      await tester.pump();
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pump();
      await tester.pump();

      expect(repository.saved.single.note, 'Parità dimenticata');
      expect(find.text(AppStrings.reviewNoteSaved), findsOneWidget);
    });

    testWidgets('salvare non rilegge la solve né ferma la riproduzione', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);
      await tester.tap(find.byKey(_forwardKey));
      await tester.pumpAndSettle();
      final loadsBefore = repository.loadCalls;

      await tester.enterText(find.byKey(_noteFieldKey), 'Una nota');
      await tester.pump();
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pump();
      await tester.pump();
      await tester.pump();

      expect(repository.loadCalls, loadsBefore);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(positionText(tester), AppStrings.reviewPosition(1, 4));
    });
  });

  group('SolveReviewScreen: chiusura e navigazione', () {
    testWidgets('chiudere la schermata ferma la riproduzione', (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);
      await tester.tap(find.byKey(_playKey));
      await tester.pump();

      await tester.pumpWidget(const SizedBox());
      await tester.pump(const Duration(seconds: 10));

      expect(tester.takeException(), isNull);
    });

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

    testWidgets('open la apre sopra la schermata corrente', (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester, home: const _Opener(), settle: false);

      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();

      expect(find.byType(SolveReviewScreen), findsOneWidget);
      expect(find.byKey(const ValueKey('review-outcome')), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(SolveReviewScreen), findsNothing);
      expect(find.text('Apri'), findsOneWidget);
    });
  });
}
