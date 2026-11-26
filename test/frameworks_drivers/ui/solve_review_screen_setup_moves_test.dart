import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/user_data_providers.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_analysis_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_moves_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_section_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_setup_moves_selector.dart';
import 'package:blindsolveit/frameworks_drivers/ui/solve_review_screen.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

import '../../fixtures/fake_clipboard.dart';
import '../../fixtures/fake_user_data_repository.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';
import '../../fixtures/review_attempts.dart';

const _selectorKey = ValueKey('review-setup-moves');
const _hintKey = ValueKey('review-setup-moves-hint');
const _positionKey = ValueKey('review-position');
const _forwardKey = ValueKey('review-forward');
const _noteFieldKey = ValueKey('review-note-field');

/// I dati di default con un altro setup per la lettera F degli spigoli. Non è
/// un setup giusto per il cubo, e non serve: qui conta solo che il blocco
/// della lettera F, con questo setup, sia riconosciuto o no.
final SetupMovesData _custom = defaultSetupMovesData.replaced(
  const SetupMovesEntry.edgeSetup('F'),
  SetupAlgorithm.parse('D2 L D2'),
);

/// Un tentativo che esegue il blocco della lettera F con il setup di
/// [_custom], senza setup moves salvate: con quelle di default il blocco non
/// si riconosce.
Attempt _attemptOfF({Method? method}) {
  final planner = SolutionPlanner(
    scheme: LetterScheme.speffz,
    orientation: Orientation.standard,
    setupMoves: SetupMovesManager(data: _custom),
  );
  final moves = quarterTurns(planner.edgeSequence('F').cubeMoves);
  return Attempt(
    scramble: readMoves(reviewScramble),
    preferences: AttemptPreferences(
      method: method ?? Method.oldPochmann,
      scheme: LetterScheme.speffz,
      orientation: Orientation.standard,
    ),
    moves: [
      for (var index = 0; index < moves.length; index++)
        TimedMove(moves[index], 2000 + 100 * index),
    ],
    memoStartedAt: 1300,
    executionStartedAt: 2000,
    endedAt: 2000 + 100 * moves.length + 500,
  );
}

void main() {
  late FakeUserDataRepository repository;

  setUp(() {
    repository = FakeUserDataRepository();
    repository.saved.add(reviewSaved(attempt: _attemptOfF()));
  });

  /// La schermata di revisione della solve 1, con [current] come setup moves
  /// in uso adesso, su uno schermo molto alto perché ci stiano tutte le
  /// sezioni.
  Future<void> showScreen(
    WidgetTester tester, {
    SetupMovesData? current,
  }) async {
    await tester.binding.setSurfaceSize(const Size(400, 6000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      ProviderScope(
        retry: (_, _) => null,
        overrides: [
          userDataRepositoryProvider.overrideWith((ref) => repository),
          setupMovesPreferenceProvider.overrideWithValue(
            SetupMovesPreference(current ?? _custom),
          ),
        ],
        child: const MaterialApp(home: SolveReviewScreen(attemptId: 1)),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.pump();
  }

  /// Sceglie le setup moves dell'analisi con il pulsante che ha [label].
  Future<void> choose(WidgetTester tester, String label) async {
    await tester.tap(
      find.descendant(
        of: find.byType(ReviewSetupMovesSelector),
        matching: find.text(label),
      ),
    );
    await tester.pump();
  }

  ReviewSetupMoves chosen(WidgetTester tester) => tester
      .widget<SegmentedButton<ReviewSetupMoves>>(find.byKey(_selectorKey))
      .selected
      .single;

  /// Il titolo del blocco degli spigoli con la lettera F, dentro la vista
  /// delle mosse.
  Finder blockOfF() => find.descendant(
    of: find.byType(ReviewMovesView),
    matching: find.text(AppStrings.reviewBlockEdge('F')),
  );

  String positionText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(_positionKey)).data!;

  group("SolveReviewScreen: setup moves dell'analisi", () {
    testWidgets('la scelta sta tra lo scramble e i pulsanti delle sezioni', (
      tester,
    ) async {
      await showScreen(tester);

      final scramble = find.byKey(const ValueKey('review-scramble'));
      final selector = find.byType(ReviewSetupMovesSelector);
      final firstSection = find.byKey(
        ValueKey('review-section-${ReviewSection.moves.name}'),
      );
      expect(selector, findsOneWidget);
      expect(
        tester.getBottomLeft(scramble).dy,
        lessThanOrEqualTo(tester.getTopLeft(selector).dy),
      );
      expect(
        tester.getBottomLeft(selector).dy,
        lessThanOrEqualTo(tester.getTopLeft(firstSection).dy),
      );
    });

    testWidgets("all'apertura usa le setup moves del tentativo", (
      tester,
    ) async {
      await showScreen(tester);

      expect(chosen(tester), ReviewSetupMoves.attempt);
      expect(
        tester.widget<Text>(find.byKey(_hintKey)).data,
        AppStrings.reviewSetupMovesAttemptHint,
      );
      expect(blockOfF(), findsNothing);
      expect(
        find.descendant(
          of: find.byType(ReviewMovesView),
          matching: find.text(AppStrings.reviewBlockUnrecognized),
        ),
        findsWidgets,
      );
    });

    testWidgets('scegliendo quelle attuali il blocco viene riconosciuto', (
      tester,
    ) async {
      await showScreen(tester);

      await choose(tester, AppStrings.reviewSetupMovesCurrent);

      expect(chosen(tester), ReviewSetupMoves.current);
      expect(
        tester.widget<Text>(find.byKey(_hintKey)).data,
        AppStrings.reviewSetupMovesCurrentHint,
      );
      expect(blockOfF(), findsOneWidget);
      expect(
        find.descendant(
          of: find.byType(ReviewMovesView),
          matching: find.text(AppStrings.reviewBlockUnrecognized),
        ),
        findsNothing,
      );
    });

    testWidgets('si può tornare alle setup moves del tentativo', (
      tester,
    ) async {
      await showScreen(tester);

      await choose(tester, AppStrings.reviewSetupMovesCurrent);
      await choose(tester, AppStrings.reviewSetupMovesAttempt);

      expect(chosen(tester), ReviewSetupMoves.attempt);
      expect(blockOfF(), findsNothing);
    });

    testWidgets('se quelle attuali non fanno riconoscere il blocco, non '
        'cambia niente', (tester) async {
      await showScreen(tester, current: defaultSetupMovesData);

      await choose(tester, AppStrings.reviewSetupMovesCurrent);

      expect(chosen(tester), ReviewSetupMoves.current);
      expect(blockOfF(), findsNothing);
    });

    testWidgets("la riproduzione resta dov'è", (tester) async {
      await showScreen(tester);
      await tester.tap(find.byKey(_forwardKey));
      await tester.pump();
      final before = positionText(tester);

      await choose(tester, AppStrings.reviewSetupMovesCurrent);

      expect(positionText(tester), before);
    });

    testWidgets('la sezione scelta resta', (tester) async {
      await showScreen(tester);
      await tester.tap(
        find.byKey(ValueKey('review-section-${ReviewSection.letters.name}')),
      );
      await tester.pump();

      await choose(tester, AppStrings.reviewSetupMovesCurrent);

      expect(find.byType(ReviewLettersView), findsOneWidget);
      expect(find.byType(ReviewMovesView), findsNothing);
    });

    testWidgets('la nota scritta resta', (tester) async {
      await showScreen(tester);
      await tester.tap(
        find.byKey(ValueKey('review-section-${ReviewSection.outcome.name}')),
      );
      await tester.pump();
      await tester.enterText(find.byKey(_noteFieldKey), 'prova nota');
      await tester.pump();

      await choose(tester, AppStrings.reviewSetupMovesCurrent);

      expect(find.text('prova nota'), findsOneWidget);
    });

    testWidgets('«Copia intera solve» non nomina le setup moves del '
        'tentativo', (tester) async {
      final clipboard = FakeClipboard()..install(tester);
      await showScreen(tester);

      await tester.tap(find.byKey(const ValueKey('review-copy-all')));
      await tester.pump();

      expect(
        clipboard.copied.single,
        isNot(contains(AppStrings.reviewShareSetupMoves)),
      );
    });

    testWidgets('«Copia intera solve» dice che le setup moves sono attuali', (
      tester,
    ) async {
      final clipboard = FakeClipboard()..install(tester);
      await showScreen(tester);
      await choose(tester, AppStrings.reviewSetupMovesCurrent);

      await tester.tap(find.byKey(const ValueKey('review-copy-all')));
      await tester.pump();

      final text = clipboard.copied.single;
      expect(
        text.split('\n'),
        contains(
          AppStrings.reviewShareLine(
            AppStrings.reviewShareSetupMoves,
            AppStrings.reviewShareSetupMovesCurrent,
          ),
        ),
      );
      expect(text, contains(AppStrings.reviewBlockEdge('F')));
    });

    testWidgets("senza analisi la scelta non c'è", (tester) async {
      final method = Method(
        name: 'Altro metodo',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      repository.saved
        ..clear()
        ..add(reviewSaved(attempt: _attemptOfF(method: method)));

      await showScreen(tester);

      expect(find.byType(ReviewSetupMovesSelector), findsNothing);
    });
  });
}
