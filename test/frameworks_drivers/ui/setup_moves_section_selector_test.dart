import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/setup_moves_section_selector.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';

void main() {
  const all = ExerciseCategory.values;

  Finder chip(ExerciseCategory category) =>
      find.byKey(setupMovesSectionKey(category));

  Finder labelOf(ExerciseCategory category) =>
      find.descendant(of: chip(category), matching: find.byType(Text));

  bool isSelected(WidgetTester tester, ExerciseCategory category) =>
      tester.widget<ChoiceChip>(chip(category)).selected;

  Future<void> show(
    WidgetTester tester, {
    List<ExerciseCategory> sections = all,
    ExerciseCategory selected = ExerciseCategory.edges,
    ValueChanged<ExerciseCategory>? onSelected,
    double width = 400,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SetupMovesSectionSelector(
            sections: sections,
            selected: selected,
            onSelected: onSelected ?? (_) {},
          ),
        ),
      ),
    );
  }

  group('setupMovesSectionKey', () {
    test('ha una chiave diversa per ogni sezione', () {
      final keys = {for (final category in all) setupMovesSectionKey(category)};

      expect(keys, hasLength(3));
    });
  });

  group('SetupMovesSectionSelector', () {
    testWidgets('ha un pulsante per ogni sezione, con il suo nome', (
      tester,
    ) async {
      await show(tester);

      for (final category in all) {
        expect(chip(category), findsOneWidget, reason: '$category');
        expect(
          find.descendant(
            of: chip(category),
            matching: find.text(AppStrings.setupMovesSection(category)),
          ),
          findsOneWidget,
          reason: '$category',
        );
      }
    });

    testWidgets('i nomi sono Spigoli, Angoli, Soli algoritmi, in ordine', (
      tester,
    ) async {
      await show(tester, width: 800);

      final lefts = [
        for (final category in all) tester.getTopLeft(chip(category)).dx,
      ];

      expect(lefts, [...lefts]..sort());
      expect(
        [
          for (final category in all)
            tester.widget<Text>(labelOf(category)).data,
        ],
        ['Spigoli', 'Angoli', 'Soli algoritmi'],
      );
    });

    testWidgets('evidenzia solo la sezione scelta', (tester) async {
      await show(tester, selected: ExerciseCategory.corners);

      expect(isSelected(tester, ExerciseCategory.edges), isFalse);
      expect(isSelected(tester, ExerciseCategory.corners), isTrue);
      expect(isSelected(tester, ExerciseCategory.algorithms), isFalse);
    });

    testWidgets('toccare un pulsante dà la sua sezione', (tester) async {
      final chosen = <ExerciseCategory>[];
      await show(tester, onSelected: chosen.add);

      await tester.tap(chip(ExerciseCategory.algorithms));
      await tester.pump();
      await tester.tap(chip(ExerciseCategory.corners));
      await tester.pump();

      expect(chosen, [ExerciseCategory.algorithms, ExerciseCategory.corners]);
    });

    testWidgets('toccare la sezione già scelta la dà ancora', (tester) async {
      final chosen = <ExerciseCategory>[];
      await show(tester, onSelected: chosen.add);

      await tester.tap(chip(ExerciseCategory.edges));
      await tester.pump();

      expect(chosen, [ExerciseCategory.edges]);
    });

    testWidgets('mostra solo le sezioni date', (tester) async {
      await show(
        tester,
        sections: const [ExerciseCategory.edges, ExerciseCategory.algorithms],
      );

      expect(chip(ExerciseCategory.edges), findsOneWidget);
      expect(chip(ExerciseCategory.corners), findsNothing);
      expect(chip(ExerciseCategory.algorithms), findsOneWidget);
    });

    testWidgets("i pulsanti stanno su una riga se c'è posto", (tester) async {
      await show(tester, width: 800);

      final tops = [
        for (final category in all) tester.getTopLeft(chip(category)).dy,
      ];

      expect(tops.toSet(), hasLength(1));
    });

    testWidgets('con poco posto vanno a capo, senza uscire dallo schermo', (
      tester,
    ) async {
      await show(tester, width: 300);

      expect(tester.takeException(), isNull);
      for (final category in all) {
        final box = tester.getRect(chip(category));
        expect(box.left, greaterThanOrEqualTo(0), reason: '$category');
        expect(box.right, lessThanOrEqualTo(300), reason: '$category');
      }
      final tops = {
        for (final category in all) tester.getTopLeft(chip(category)).dy,
      };
      expect(tops.length, greaterThan(1));
    });

    testWidgets("cambiando la sezione scelta cambia l'evidenza", (
      tester,
    ) async {
      await show(tester);
      await show(tester, selected: ExerciseCategory.algorithms);

      expect(isSelected(tester, ExerciseCategory.edges), isFalse);
      expect(isSelected(tester, ExerciseCategory.algorithms), isTrue);
    });
  });
}
