import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_setup_moves_selector.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

const _selectorKey = ValueKey('review-setup-moves');
const _hintKey = ValueKey('review-setup-moves-hint');

void main() {
  /// Il pulsante di scelta, con [selected] scelto, e le scelte che arrivano in
  /// [chosen].
  Future<void> show(
    WidgetTester tester, {
    required ReviewSetupMoves selected,
    List<ReviewSetupMoves>? chosen,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReviewSetupMovesSelector(
            selected: selected,
            onSelected: (source) => chosen?.add(source),
          ),
        ),
      ),
    );
  }

  Set<ReviewSetupMoves> highlighted(WidgetTester tester) => tester
      .widget<SegmentedButton<ReviewSetupMoves>>(find.byKey(_selectorKey))
      .selected;

  String hint(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(_hintKey)).data!;

  group('ReviewSetupMovesSelector', () {
    testWidgets('mostra il titolo e i due pulsanti', (tester) async {
      await show(tester, selected: ReviewSetupMoves.attempt);

      expect(find.text(AppStrings.reviewSetupMovesTitle), findsOneWidget);
      expect(find.text(AppStrings.reviewSetupMovesAttempt), findsOneWidget);
      expect(find.text(AppStrings.reviewSetupMovesCurrent), findsOneWidget);
    });

    testWidgets('evidenzia le setup moves del tentativo', (tester) async {
      await show(tester, selected: ReviewSetupMoves.attempt);

      expect(highlighted(tester), {ReviewSetupMoves.attempt});
    });

    testWidgets('evidenzia le setup moves attuali', (tester) async {
      await show(tester, selected: ReviewSetupMoves.current);

      expect(highlighted(tester), {ReviewSetupMoves.current});
    });

    testWidgets('spiega la scelta del tentativo', (tester) async {
      await show(tester, selected: ReviewSetupMoves.attempt);

      expect(hint(tester), AppStrings.reviewSetupMovesAttemptHint);
    });

    testWidgets('spiega la scelta delle setup moves attuali', (tester) async {
      await show(tester, selected: ReviewSetupMoves.current);

      expect(hint(tester), AppStrings.reviewSetupMovesCurrentHint);
    });

    testWidgets('toccare «Attuali» sceglie le setup moves attuali', (
      tester,
    ) async {
      final chosen = <ReviewSetupMoves>[];
      await show(tester, selected: ReviewSetupMoves.attempt, chosen: chosen);

      await tester.tap(find.text(AppStrings.reviewSetupMovesCurrent));
      await tester.pump();

      expect(chosen, [ReviewSetupMoves.current]);
    });

    testWidgets('toccare «Del tentativo» sceglie quelle del tentativo', (
      tester,
    ) async {
      final chosen = <ReviewSetupMoves>[];
      await show(tester, selected: ReviewSetupMoves.current, chosen: chosen);

      await tester.tap(find.text(AppStrings.reviewSetupMovesAttempt));
      await tester.pump();

      expect(chosen, [ReviewSetupMoves.attempt]);
    });
  });
}
