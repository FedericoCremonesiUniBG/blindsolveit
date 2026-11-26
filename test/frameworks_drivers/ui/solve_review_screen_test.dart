import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_analysis_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_moves_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_replay_panel.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_section_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_text.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_review_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_time_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/saved_at_format.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

import '../../fixtures/fake_clipboard.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/review_attempts.dart';

const _positionKey = ValueKey('review-position');
const _playKey = ValueKey('review-play');
const _forwardKey = ValueKey('review-forward');
const _noteFieldKey = ValueKey('review-note-field');
const _noteCauseKey = ValueKey('review-note-cause');

/// La casella di [cause] tra le cause scelte dall'utente.
ValueKey<String> _causeChipKey(ErrorCause cause) =>
    ValueKey('review-note-cause-${cause.name}');

/// Vero se la casella di [cause] è mostrata come scelta.
bool _isChipSelected(WidgetTester tester, ErrorCause cause) =>
    tester.widget<FilterChip>(find.byKey(_causeChipKey(cause))).selected;
const _noteSaveKey = ValueKey('review-note-save');
const _deleteKey = ValueKey('review-delete');
const _deleteConfirmKey = ValueKey('delete-confirm');
const _deleteCancelKey = ValueKey('delete-cancel');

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

  Finder sectionButton(ReviewSection section) =>
      find.byKey(ValueKey('review-section-${section.name}'));

  /// Sceglie la sezione da vedere con il suo pulsante.
  Future<void> chooseSection(WidgetTester tester, ReviewSection section) async {
    await tester.tap(sectionButton(section));
    await tester.pump();
  }

  /// Il testo [text] dentro la vista di tipo [view], per non confonderlo con
  /// quello del pulsante della sezione.
  Finder textIn(Type view, String text) =>
      find.descendant(of: find.byType(view), matching: find.text(text));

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

      expect(
        textIn(ReviewMovesView, AppStrings.reviewMovesTitle),
        findsOneWidget,
      );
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
      await chooseSection(tester, ReviewSection.letters);

      expect(
        textIn(ReviewLettersView, AppStrings.reviewLettersTitle),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('review-parity')), findsOneWidget);
    });

    testWidgets('un DNF mostra le cause possibili', (tester) async {
      final saved = reviewSaved(outcome: Outcome.dnf);
      repository.saved.add(saved);
      final review = const SolveReviewPresenter().review(saved);
      expect(review.hypotheses, isNotEmpty);

      await showScreen(tester);
      await chooseSection(tester, ReviewSection.outcome);

      expect(
        textIn(ReviewDiagnosisView, AppStrings.reviewDiagnosisTitle),
        findsOneWidget,
      );
      expect(find.text(AppStrings.reviewHypothesesHint), findsOneWidget);
      expect(find.byKey(const ValueKey('review-error-0')), findsOneWidget);
      expect(
        find.byKey(const ValueKey('review-error-0-cause-0')),
        findsOneWidget,
      );
      expect(
        find.text(AppStrings.reviewErrorHeading(1, review.errors.first.point)),
        findsOneWidget,
      );
    });

    testWidgets("toccare un errore porta la riproduzione all'inizio", (
      tester,
    ) async {
      final saved = reviewSaved(outcome: Outcome.dnf);
      repository.saved.add(saved);
      final review = const SolveReviewPresenter().review(saved);
      final index = review.errors.indexWhere((error) => error.hasMoves);
      expect(index, isNonNegative);
      final firstMove = review.errors[index].point.firstMove;
      await showScreen(tester);
      await chooseSection(tester, ReviewSection.outcome);

      await tester.tap(find.byKey(ValueKey('review-error-$index')));
      await tester.pumpAndSettle();

      expect(positionText(tester), AppStrings.reviewPosition(firstMove, 4));
    });

    testWidgets('toccare una causa porta la riproduzione al suo errore', (
      tester,
    ) async {
      final saved = reviewSaved(outcome: Outcome.dnf);
      repository.saved.add(saved);
      final review = const SolveReviewPresenter().review(saved);
      final index = review.errors.indexWhere((error) => error.hasMoves);
      expect(index, isNonNegative);
      final firstMove = review.errors[index].point.firstMove;
      await showScreen(tester);
      await chooseSection(tester, ReviewSection.outcome);

      await tester.tap(find.byKey(ValueKey('review-error-$index-cause-0')));
      await tester.pumpAndSettle();

      expect(positionText(tester), AppStrings.reviewPosition(firstMove, 4));
    });

    testWidgets('un successo dice che non ci sono errori', (tester) async {
      repository.saved.add(reviewSaved(outcome: Outcome.success));

      await showScreen(tester);
      await chooseSection(tester, ReviewSection.outcome);

      expect(find.text(AppStrings.reviewSuccessNoErrors), findsOneWidget);
      expect(find.text(AppStrings.reviewHypothesesHint), findsNothing);
    });
  });

  group('SolveReviewScreen: sezioni', () {
    double top(WidgetTester tester, Finder finder) =>
        tester.getTopLeft(finder).dy;

    bool isChosen(WidgetTester tester, ReviewSection section) =>
        tester.widget<ChoiceChip>(sectionButton(section)).selected;

    /// Le viste delle tre sezioni che sono sullo schermo.
    ({bool moves, bool letters, bool outcome}) shown() => (
      moves: find.byType(ReviewMovesView).evaluate().isNotEmpty,
      letters: find.byType(ReviewLettersView).evaluate().isNotEmpty,
      outcome: find.byType(ReviewDiagnosisView).evaluate().isNotEmpty,
    );

    testWidgets('ha un pulsante per ognuna delle tre sezioni', (tester) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      for (final section in ReviewSection.values) {
        expect(
          find.descendant(
            of: sectionButton(section),
            matching: find.text(section.label),
          ),
          findsOneWidget,
          reason: '$section',
        );
      }
      expect(find.byType(ChoiceChip), findsNWidgets(3));
    });

    testWidgets('si parte dalle mosse e le altre sezioni non si vedono', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(shown(), (moves: true, letters: false, outcome: false));
      expect(find.byKey(_noteFieldKey), findsNothing);
      expect(isChosen(tester, ReviewSection.moves), isTrue);
      expect(isChosen(tester, ReviewSection.letters), isFalse);
      expect(isChosen(tester, ReviewSection.outcome), isFalse);
    });

    testWidgets('i pulsanti stanno dopo lo scramble e prima della sezione', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      final scramble = find.byKey(const ValueKey('review-scramble'));
      final moves = find.byType(ReviewMovesView);
      for (final section in ReviewSection.values) {
        final button = sectionButton(section);
        expect(
          tester.getBottomLeft(scramble).dy,
          lessThanOrEqualTo(top(tester, button)),
          reason: '$section dopo lo scramble',
        );
        expect(
          tester.getBottomLeft(button).dy,
          lessThanOrEqualTo(top(tester, moves)),
          reason: '$section prima della sezione',
        );
      }
    });

    testWidgets('scegliere le lettere mostra solo le lettere', (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);

      await chooseSection(tester, ReviewSection.letters);

      expect(shown(), (moves: false, letters: true, outcome: false));
      expect(find.byKey(_noteFieldKey), findsNothing);
      expect(isChosen(tester, ReviewSection.letters), isTrue);
      expect(isChosen(tester, ReviewSection.moves), isFalse);
    });

    testWidgets('scegliere esito e cause mostra la diagnosi e la nota', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);

      await chooseSection(tester, ReviewSection.outcome);

      expect(shown(), (moves: false, letters: false, outcome: true));
      expect(find.byKey(_noteFieldKey), findsOneWidget);
      expect(isChosen(tester, ReviewSection.outcome), isTrue);
    });

    testWidgets('si può tornare a una sezione già vista', (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);

      await chooseSection(tester, ReviewSection.letters);
      await chooseSection(tester, ReviewSection.outcome);
      await chooseSection(tester, ReviewSection.moves);

      expect(shown(), (moves: true, letters: false, outcome: false));
    });

    testWidgets('scegliere la sezione già scelta non cambia niente', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);

      await chooseSection(tester, ReviewSection.moves);

      expect(shown(), (moves: true, letters: false, outcome: false));
    });

    testWidgets('esito, tempi, riproduzione e scramble restano sempre', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);

      for (final section in ReviewSection.values) {
        await chooseSection(tester, section);

        expect(find.byKey(const ValueKey('review-outcome')), findsOneWidget);
        expect(find.byType(ReviewReplayPanel), findsOneWidget);
        expect(find.byKey(const ValueKey('review-scramble')), findsOneWidget);
        expect(find.byKey(const ValueKey('review-copy-all')), findsOneWidget);
      }
    });

    testWidgets('cambiare sezione non rilegge la solve né ferma il lettore', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);
      await tester.tap(find.byKey(_forwardKey));
      await tester.pumpAndSettle();
      final loadsBefore = repository.loadCalls;

      await chooseSection(tester, ReviewSection.letters);
      await chooseSection(tester, ReviewSection.outcome);
      await chooseSection(tester, ReviewSection.moves);

      expect(repository.loadCalls, loadsBefore);
      expect(find.byType(CircularProgressIndicator), findsNothing);
      expect(positionText(tester), AppStrings.reviewPosition(1, 4));
    });

    testWidgets("la riproduzione si sposta anche da un'altra sezione", (
      tester,
    ) async {
      final saved = reviewSaved(outcome: Outcome.dnf);
      repository.saved.add(saved);
      final review = const SolveReviewPresenter().review(saved);
      final index = review.errors.indexWhere((error) => error.hasMoves);
      expect(index, isNonNegative);
      await showScreen(tester);
      await chooseSection(tester, ReviewSection.outcome);

      await tester.tap(find.byKey(ValueKey('review-error-$index')));
      await tester.pumpAndSettle();
      await chooseSection(tester, ReviewSection.moves);

      final firstMove = review.errors[index].point.firstMove;
      expect(positionText(tester), AppStrings.reviewPosition(firstMove, 4));
    });

    testWidgets('senza mosse manca il pulsante delle mosse', (tester) async {
      final saved = reviewSaved(attempt: reviewAttempt(moves: ''));
      repository.saved.add(saved);
      final review = const SolveReviewPresenter().review(saved);
      expect(review.moves, isEmpty);
      expect(review.letters, isNotNull);

      await showScreen(tester);

      expect(sectionButton(ReviewSection.moves), findsNothing);
      expect(sectionButton(ReviewSection.letters), findsOneWidget);
      expect(sectionButton(ReviewSection.outcome), findsOneWidget);
    });

    testWidgets('senza mosse si parte dalle lettere', (tester) async {
      repository.saved.add(reviewSaved(attempt: reviewAttempt(moves: '')));

      await showScreen(tester);

      expect(shown(), (moves: false, letters: true, outcome: false));
      expect(isChosen(tester, ReviewSection.letters), isTrue);

      await chooseSection(tester, ReviewSection.outcome);

      expect(shown(), (moves: false, letters: false, outcome: true));
      expect(find.byKey(_noteFieldKey), findsOneWidget);
    });
  });

  group('SolveReviewScreen: esito, cause e nota', () {
    double top(WidgetTester tester, Finder finder) =>
        tester.getTopLeft(finder).dy;

    /// Tocca la casella di [cause], come farebbe l'utente: la sceglie se non
    /// lo è, altrimenti la toglie.
    Future<void> toggleCause(WidgetTester tester, ErrorCause cause) async {
      await tester.tap(find.byKey(_causeChipKey(cause)));
      await tester.pump();
    }

    /// Le cause che le caselle mostrano come scelte.
    Set<ErrorCause> chosenCauses(WidgetTester tester) => {
      for (final cause in ErrorCause.values)
        if (_isChipSelected(tester, cause)) cause,
    };

    Future<void> showOutcome(WidgetTester tester) async {
      await showScreen(tester);
      await chooseSection(tester, ReviewSection.outcome);
    }

    testWidgets('le cause stanno subito sotto il titolo e la nota in fondo', (
      tester,
    ) async {
      final saved = reviewSaved(outcome: Outcome.dnf);
      repository.saved.add(saved);
      expect(const SolveReviewPresenter().review(saved).hypotheses, isNotEmpty);

      await showOutcome(tester);

      final title = textIn(
        ReviewDiagnosisView,
        AppStrings.reviewDiagnosisTitle,
      );
      final cause = find.byKey(_noteCauseKey);
      final hint = find.text(AppStrings.reviewHypothesesHint);
      final card = find.byKey(const ValueKey('review-error-0-cause-0'));
      final note = find.byKey(_noteFieldKey);
      final save = find.byKey(_noteSaveKey);
      expect(top(tester, title), lessThan(top(tester, cause)));
      expect(top(tester, cause), lessThan(top(tester, hint)));
      expect(top(tester, hint), lessThan(top(tester, card)));
      expect(top(tester, card), lessThan(top(tester, note)));
      expect(top(tester, note), lessThan(top(tester, save)));
    });

    testWidgets('un +2 ha la scelta delle cause', (tester) async {
      repository.saved.add(reviewSaved(outcome: Outcome.plusTwo));

      await showOutcome(tester);

      expect(find.byKey(_noteCauseKey), findsOneWidget);
      expect(find.byKey(_noteFieldKey), findsOneWidget);
    });

    testWidgets('un successo non ha la scelta delle cause, ma ha la nota', (
      tester,
    ) async {
      repository.saved.add(reviewSaved(outcome: Outcome.success));

      await showOutcome(tester);

      expect(find.byKey(_noteCauseKey), findsNothing);
      expect(find.byType(FilterChip), findsNothing);
      expect(find.text(AppStrings.reviewNoteCauseLabel), findsNothing);
      expect(find.text(AppStrings.reviewSuccessNoErrors), findsOneWidget);
      expect(find.byKey(_noteFieldKey), findsOneWidget);
      expect(find.byKey(_noteSaveKey), findsOneWidget);
    });

    testWidgets('la nota di un successo si salva, senza cause', (tester) async {
      repository.saved.add(reviewSaved(outcome: Outcome.success));
      await showOutcome(tester);

      await tester.enterText(find.byKey(_noteFieldKey), 'Tutto liscio');
      await tester.pump();
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pump();
      await tester.pump();

      final saved = repository.saved.single;
      expect(saved.note, 'Tutto liscio');
      expect(saved.userCauses, isEmpty);
    });

    testWidgets('le cause vecchie su un successo non si vedono e si tolgono', (
      tester,
    ) async {
      repository.saved.add(
        reviewSaved(
          outcome: Outcome.success,
          note: 'Vecchia',
          userCauses: {ErrorCause.recall, ErrorCause.memo},
        ),
      );
      await showOutcome(tester);
      expect(find.byKey(_noteCauseKey), findsNothing);
      expect(
        tester.widget<FilledButton>(find.byKey(_noteSaveKey)).onPressed,
        isNull,
      );

      await tester.enterText(find.byKey(_noteFieldKey), 'Nuova');
      await tester.pump();
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pump();
      await tester.pump();

      final saved = repository.saved.single;
      expect(saved.note, 'Nuova');
      expect(saved.userCauses, isEmpty);
    });

    testWidgets('le cause scelte si salvano con la nota', (tester) async {
      repository.saved.add(reviewSaved());
      await showOutcome(tester);

      await toggleCause(tester, ErrorCause.parityError);
      await toggleCause(tester, ErrorCause.forgottenPieces);
      await tester.enterText(find.byKey(_noteFieldKey), 'Parità dimenticata');
      await tester.pump();
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pump();
      await tester.pump();

      final saved = repository.saved.single;
      expect(saved.note, 'Parità dimenticata');
      expect(saved.userCauses, {
        ErrorCause.parityError,
        ErrorCause.forgottenPieces,
      });
      expect(repository.noteCalls, 1);
    });

    testWidgets('si può togliere una causa scelta prima di salvare', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showOutcome(tester);
      await toggleCause(tester, ErrorCause.memo);
      await toggleCause(tester, ErrorCause.recall);

      await toggleCause(tester, ErrorCause.memo);
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pump();
      await tester.pump();

      expect(repository.saved.single.userCauses, {ErrorCause.recall});
    });

    testWidgets('scegliere solo le cause accende il salvataggio', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showOutcome(tester);
      FilledButton save() =>
          tester.widget<FilledButton>(find.byKey(_noteSaveKey));
      expect(save().onPressed, isNull);

      await toggleCause(tester, ErrorCause.memo);

      expect(save().onPressed, isNotNull);
    });

    testWidgets('la nota scritta e non salvata resta cambiando sezione', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showOutcome(tester);
      await tester.enterText(find.byKey(_noteFieldKey), 'Non ancora salvata');
      await tester.pump();

      await chooseSection(tester, ReviewSection.moves);
      expect(find.byKey(_noteFieldKey), findsNothing);
      await chooseSection(tester, ReviewSection.outcome);

      expect(
        tester.widget<TextField>(find.byKey(_noteFieldKey)).controller!.text,
        'Non ancora salvata',
      );
      expect(
        tester.widget<FilledButton>(find.byKey(_noteSaveKey)).onPressed,
        isNotNull,
      );
      expect(repository.noteCalls, 0);
    });

    testWidgets('le cause scelte e non salvate restano cambiando sezione', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showOutcome(tester);
      await toggleCause(tester, ErrorCause.wrongSetup);
      await toggleCause(tester, ErrorCause.recall);

      await chooseSection(tester, ReviewSection.letters);
      await chooseSection(tester, ReviewSection.outcome);

      expect(chosenCauses(tester), {ErrorCause.wrongSetup, ErrorCause.recall});
    });

    testWidgets('dopo il salvataggio la riga resta cambiando sezione', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());
      await showOutcome(tester);
      await tester.enterText(find.byKey(_noteFieldKey), 'Salvata');
      await tester.pump();
      await tester.tap(find.byKey(_noteSaveKey));
      await tester.pump();
      await tester.pump();

      await chooseSection(tester, ReviewSection.moves);
      await chooseSection(tester, ReviewSection.outcome);

      expect(find.text(AppStrings.reviewNoteSaved), findsOneWidget);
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
      await chooseSection(tester, ReviewSection.outcome);

      expect(find.text(AppStrings.reviewNoteTitle), findsOneWidget);
      expect(fieldText(tester), isEmpty);
      for (final cause in ErrorCause.values) {
        expect(_isChipSelected(tester, cause), isFalse, reason: cause.name);
      }
    });

    testWidgets('parte dalla nota e dalle cause salvate', (tester) async {
      repository.saved.add(
        reviewSaved(
          note: 'Mi sono confuso',
          userCauses: {ErrorCause.recall, ErrorCause.memo},
        ),
      );

      await showScreen(tester);
      await chooseSection(tester, ReviewSection.outcome);

      expect(fieldText(tester), 'Mi sono confuso');
      for (final cause in ErrorCause.values) {
        expect(
          _isChipSelected(tester, cause),
          cause == ErrorCause.recall || cause == ErrorCause.memo,
          reason: cause.name,
        );
      }
    });

    testWidgets('ogni esito ha la sua nota', (tester) async {
      for (final outcome in Outcome.values) {
        repository.saved
          ..clear()
          ..add(reviewSaved(outcome: outcome));

        await showScreen(tester);
        await chooseSection(tester, ReviewSection.outcome);

        expect(find.byKey(_noteFieldKey), findsOneWidget, reason: '$outcome');
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('salva la nota della solve aperta', (tester) async {
      repository.saved.add(reviewSaved());
      await showScreen(tester);
      await chooseSection(tester, ReviewSection.outcome);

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
      await chooseSection(tester, ReviewSection.outcome);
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

  group('SolveReviewScreen: scramble', () {
    testWidgets('lo mostra sotto la vista e prima delle mosse', (tester) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(find.text(AppStrings.reviewScrambleTitle), findsOneWidget);
      expect(find.text(reviewScramble), findsOneWidget);
      double top(Finder finder) => tester.getTopLeft(finder).dy;
      final panelBottom = tester.getBottomLeft(find.byType(ReviewReplayPanel));
      final scrambleTitle = find.text(AppStrings.reviewScrambleTitle);
      expect(panelBottom.dy, lessThanOrEqualTo(top(scrambleTitle)));
      expect(
        top(find.text(reviewScramble)),
        lessThan(top(find.byType(ReviewMovesView))),
      );
    });

    testWidgets('senza scramble la sezione manca', (tester) async {
      repository.saved.add(reviewSaved(attempt: reviewAttempt(scramble: '')));

      await showScreen(tester);

      expect(find.text(AppStrings.reviewScrambleTitle), findsNothing);
      expect(find.byKey(const ValueKey('review-scramble')), findsNothing);
      expect(find.byType(ReviewMovesView), findsOneWidget);
    });
  });

  group('SolveReviewScreen: copia', () {
    late FakeClipboard clipboard;

    setUp(() {
      clipboard = FakeClipboard();
    });

    Future<void> openAndCopy(
      WidgetTester tester,
      String key, {
      ReviewSection? section,
    }) async {
      final saved = reviewSaved();
      repository.saved.add(saved);
      clipboard.install(tester);
      await showScreen(tester);
      if (section != null) {
        await chooseSection(tester, section);
      }
      await tester.tap(find.byKey(ValueKey(key)));
      await tester.pump();
    }

    SolveReviewState review() =>
        const SolveReviewPresenter().review(reviewSaved());

    testWidgets('copia lo scramble', (tester) async {
      await openAndCopy(tester, 'review-copy-scramble');

      expect(clipboard.copied, [reviewScramble]);
    });

    testWidgets('copia le mosse eseguite', (tester) async {
      await openAndCopy(tester, 'review-copy-moves');

      expect(clipboard.copied, [reviewMovesText(review())]);
      expect(clipboard.copied.single, reviewMoves);
    });

    testWidgets('copia ogni blocco di mosse', (tester) async {
      await openAndCopy(tester, 'review-copy-block-0');

      final state = review();
      expect(clipboard.copied, [reviewBlockText(state, state.blocks.first)]);
    });

    testWidgets('copia ogni sezione delle lettere', (tester) async {
      final letters = review().letters!;
      await openAndCopy(
        tester,
        'review-edge-copy',
        section: ReviewSection.letters,
      );
      await tester.tap(find.byKey(const ValueKey('review-copy-parity')));
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('review-corner-copy')));
      await tester.pump();

      expect(clipboard.copied, [
        reviewLetterSectionText(AppStrings.reviewLettersEdges, letters.edges),
        reviewParityText(letters),
        reviewLetterSectionText(
          AppStrings.reviewLettersCorners,
          letters.corners,
        ),
      ]);
    });

    testWidgets('copia la solve intera', (tester) async {
      await openAndCopy(tester, 'review-copy-all');

      final text = clipboard.copied.single;
      expect(text, reviewSolveText(review()));
      expect(text, startsWith('Scramble: $reviewScramble\n'));
      expect(text, contains('Mosse eseguite: $reviewMoves'));
      expect(text, contains('Lettere e parità'));
      expect(find.text(AppStrings.reviewCopied), findsOneWidget);
    });

    testWidgets('il pulsante della solve intera sta sotto i tempi', (
      tester,
    ) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      final button = find.byKey(const ValueKey('review-copy-all'));
      expect(find.text(AppStrings.reviewCopyAll), findsOneWidget);
      expect(
        tester.getTopLeft(button).dy,
        greaterThan(
          tester.getBottomLeft(find.text(AppStrings.attemptTimeTotal)).dy,
        ),
      );
      expect(
        tester.getBottomLeft(button).dy,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(ReviewReplayPanel)).dy),
      );
    });
  });

  group('SolveReviewScreen: eliminazione', () {
    Future<void> openFromOpener(WidgetTester tester) async {
      repository.saved.addAll([reviewSaved(id: 1), reviewSaved(id: 2)]);
      await showScreen(tester, home: const _Opener(), settle: false);
      await tester.tap(find.text('Apri'));
      await tester.pumpAndSettle();
    }

    testWidgets('ha il pulsante per eliminare la solve', (tester) async {
      repository.saved.add(reviewSaved());

      await showScreen(tester);

      expect(find.byKey(_deleteKey), findsOneWidget);
      expect(find.text(AppStrings.deleteAttemptButton), findsOneWidget);
    });

    testWidgets('chiede conferma prima di eliminare', (tester) async {
      await openFromOpener(tester);

      await tester.tap(find.byKey(_deleteKey));
      await tester.pumpAndSettle();

      expect(find.text(AppStrings.deleteConfirmTitle), findsOneWidget);
      expect(repository.deleteCalls, 0);
      expect(find.byType(SolveReviewScreen), findsOneWidget);
    });

    testWidgets('annullando la solve resta e la schermata anche', (
      tester,
    ) async {
      await openFromOpener(tester);
      await tester.tap(find.byKey(_deleteKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_deleteCancelKey));
      await tester.pumpAndSettle();

      expect(repository.saved, hasLength(2));
      expect(repository.deleteCalls, 0);
      expect(find.byType(SolveReviewScreen), findsOneWidget);
      expect(find.text(AppStrings.deleteDone), findsNothing);
    });

    testWidgets('confermando elimina la solve e chiude la schermata', (
      tester,
    ) async {
      await openFromOpener(tester);
      await tester.tap(find.byKey(_deleteKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_deleteConfirmKey));
      await tester.pumpAndSettle();

      expect([for (final item in repository.saved) item.id], [2]);
      expect(find.byType(SolveReviewScreen), findsNothing);
      expect(find.text('Apri'), findsOneWidget);
      expect(find.text(AppStrings.deleteDone), findsOneWidget);
    });

    testWidgets('con un errore del database la schermata resta aperta', (
      tester,
    ) async {
      repository.deleteFailure = StateError('database non scrivibile');
      await openFromOpener(tester);
      await tester.tap(find.byKey(_deleteKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_deleteConfirmKey));
      await tester.pumpAndSettle();

      expect(repository.saved, hasLength(2));
      expect(find.byType(SolveReviewScreen), findsOneWidget);
      expect(find.text(AppStrings.deleteFailed), findsOneWidget);
    });
  });
}
