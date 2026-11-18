import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_section_selector.dart';

void main() {
  const all = ReviewSection.values;

  Finder chip(ReviewSection section) =>
      find.byKey(ValueKey('review-section-${section.name}'));

  bool isSelected(WidgetTester tester, ReviewSection section) =>
      tester.widget<ChoiceChip>(chip(section)).selected;

  Future<void> show(
    WidgetTester tester, {
    List<ReviewSection> sections = all,
    ReviewSection selected = ReviewSection.moves,
    ValueChanged<ReviewSection>? onSelected,
    double width = 400,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReviewSectionSelector(
            sections: sections,
            selected: selected,
            onSelected: onSelected ?? (_) {},
          ),
        ),
      ),
    );
  }

  group('ReviewSection', () {
    test("ha le tre sezioni, nell'ordine della schermata", () {
      expect(all, [
        ReviewSection.moves,
        ReviewSection.letters,
        ReviewSection.outcome,
      ]);
    });

    test('ogni sezione ha il titolo della sua vista', () {
      expect(ReviewSection.moves.label, AppStrings.reviewMovesTitle);
      expect(ReviewSection.letters.label, AppStrings.reviewLettersTitle);
      expect(ReviewSection.outcome.label, AppStrings.reviewDiagnosisTitle);
    });

    test('i titoli sono Mosse, Lettere e parità, Esito e cause', () {
      expect(all.map((section) => section.label), [
        'Mosse',
        'Lettere e parità',
        'Esito e cause',
      ]);
    });
  });

  group('ReviewSectionSelector', () {
    testWidgets('ha un pulsante per ogni sezione, con il suo nome', (
      tester,
    ) async {
      await show(tester);

      for (final section in all) {
        expect(chip(section), findsOneWidget, reason: '$section');
        expect(
          find.descendant(
            of: chip(section),
            matching: find.text(section.label),
          ),
          findsOneWidget,
          reason: '$section',
        );
      }
    });

    testWidgets('evidenzia solo la sezione scelta', (tester) async {
      await show(tester, selected: ReviewSection.letters);

      expect(isSelected(tester, ReviewSection.moves), isFalse);
      expect(isSelected(tester, ReviewSection.letters), isTrue);
      expect(isSelected(tester, ReviewSection.outcome), isFalse);
    });

    testWidgets('toccare un pulsante dà la sua sezione', (tester) async {
      final chosen = <ReviewSection>[];
      await show(tester, onSelected: chosen.add);

      await tester.tap(chip(ReviewSection.outcome));
      await tester.pump();
      await tester.tap(chip(ReviewSection.letters));
      await tester.pump();

      expect(chosen, [ReviewSection.outcome, ReviewSection.letters]);
    });

    testWidgets('toccare la sezione già scelta la dà ancora', (tester) async {
      final chosen = <ReviewSection>[];
      await show(tester, onSelected: chosen.add);

      await tester.tap(chip(ReviewSection.moves));
      await tester.pump();

      expect(chosen, [ReviewSection.moves]);
    });

    testWidgets('mostra solo le sezioni date', (tester) async {
      await show(
        tester,
        sections: const [ReviewSection.moves, ReviewSection.outcome],
      );

      expect(chip(ReviewSection.moves), findsOneWidget);
      expect(chip(ReviewSection.letters), findsNothing);
      expect(chip(ReviewSection.outcome), findsOneWidget);
    });

    testWidgets("i pulsanti stanno su una riga se c'è posto", (tester) async {
      await show(tester, width: 800);

      final tops = [
        for (final section in all) tester.getTopLeft(chip(section)).dy,
      ];

      expect(tops.toSet(), hasLength(1));
    });

    testWidgets('con poco posto vanno a capo, senza uscire dallo schermo', (
      tester,
    ) async {
      await show(tester, width: 300);

      expect(tester.takeException(), isNull);
      for (final section in all) {
        final box = tester.getRect(chip(section));
        expect(box.left, greaterThanOrEqualTo(0), reason: '$section');
        expect(box.right, lessThanOrEqualTo(300), reason: '$section');
      }
      final tops = {
        for (final section in all) tester.getTopLeft(chip(section)).dy,
      };
      expect(tops.length, greaterThan(1));
    });

    testWidgets("cambiando la sezione scelta cambia l'evidenza", (
      tester,
    ) async {
      await show(tester);
      await show(tester, selected: ReviewSection.outcome);

      expect(isSelected(tester, ReviewSection.moves), isFalse);
      expect(isSelected(tester, ReviewSection.outcome), isTrue);
    });
  });
}
