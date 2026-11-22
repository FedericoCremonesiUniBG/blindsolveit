import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/attempt_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/connection_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/dashed_outline.dart';
import 'package:blindsolveit/frameworks_drivers/ui/guide_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_page_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/tutorial_screen.dart';

// La sezione Guida (card #77): la panoramica delle schermate e il tutorial.
// Non ha bisogno di nessun provider: non usa il cubo, il database né le
// preferenze.

void main() {
  /// Apre la Guida su uno schermo molto alto, perché tutte le voci stiano nello
  /// schermo di prova.
  Future<void> showGuide(WidgetTester tester) async {
    await tester.binding.setSurfaceSize(const Size(400, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: GuideScreen()));
  }

  group('GuideScreen: contenuto', () {
    testWidgets('ha il titolo della sezione e le due parti', (tester) async {
      await showGuide(tester);

      expect(find.text(AppStrings.sectionGuide), findsOneWidget);
      expect(find.text(AppStrings.guideOverviewHeading), findsOneWidget);
      expect(find.text(AppStrings.guideOverviewIntro), findsOneWidget);
      expect(find.text(AppStrings.guideTutorialHeading), findsOneWidget);
    });

    testWidgets('elenca le dieci schermate, con titolo e riga', (tester) async {
      await showGuide(tester);

      for (final page in OverviewPage.values) {
        final tile = find.byKey(guidePageKey(page));

        expect(tile, findsOneWidget, reason: '$page');
        expect(
          find.descendant(
            of: tile,
            matching: find.text(AppStrings.overviewPageTitle(page)),
          ),
          findsOneWidget,
          reason: '$page',
        );
        expect(
          find.descendant(
            of: tile,
            matching: find.text(AppStrings.overviewPageSummary(page)),
          ),
          findsOneWidget,
          reason: '$page',
        );
      }
    });

    testWidgets("le schermate sono nell'ordine della guida", (tester) async {
      await showGuide(tester);

      final tops = [
        for (final page in OverviewPage.values)
          tester.getTopLeft(find.byKey(guidePageKey(page))).dy,
      ];

      expect(tops, orderedEquals([...tops]..sort()));
      expect(tops.toSet(), hasLength(10));
    });

    testWidgets('ha la voce del tutorial dopo la panoramica', (tester) async {
      await showGuide(tester);

      final tutorial = find.byKey(guideTutorialKey);

      expect(tutorial, findsOneWidget);
      expect(
        find.descendant(
          of: tutorial,
          matching: find.text(AppStrings.tutorialTitle),
        ),
        findsOneWidget,
      );
      expect(find.text(AppStrings.guideTutorialSummary), findsOneWidget);
      expect(
        tester.getTopLeft(tutorial).dy,
        greaterThan(
          tester.getTopLeft(find.byKey(guidePageKey(OverviewPage.data))).dy,
        ),
      );
    });

    testWidgets('non ha barra in basso', (tester) async {
      await showGuide(tester);

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
    });
  });

  group('GuideScreen: voci delle schermate', () {
    /// La grandezza con cui si scrive il [text] dentro la voce [tile].
    double textSizeIn(WidgetTester tester, Finder tile, String text) {
      final label = find.descendant(of: tile, matching: find.text(text));
      return DefaultTextStyle.of(tester.element(label)).style.fontSize!;
    }

    /// La grandezza della prima icona della voce [tile]: quella a sinistra.
    double? iconSizeIn(WidgetTester tester, Finder tile) {
      final icon = find.descendant(of: tile, matching: find.byType(Icon));
      return tester.widget<Icon>(icon.first).size;
    }

    testWidgets('hanno il contorno tratteggiato', (tester) async {
      await showGuide(tester);

      for (final page in OverviewPage.values) {
        expect(
          find.ancestor(
            of: find.byKey(guidePageKey(page)),
            matching: find.byType(DashedOutline),
          ),
          findsOneWidget,
          reason: '$page',
        );
      }
    });

    testWidgets('il tutorial non ha il contorno tratteggiato', (tester) async {
      await showGuide(tester);

      expect(
        find.ancestor(
          of: find.byKey(guideTutorialKey),
          matching: find.byType(DashedOutline),
        ),
        findsNothing,
      );
    });

    testWidgets('hanno scritte e icone più piccole del tutorial', (
      tester,
    ) async {
      await showGuide(tester);

      final tutorial = find.byKey(guideTutorialKey);
      final tutorialTitle = textSizeIn(
        tester,
        tutorial,
        AppStrings.tutorialTitle,
      );
      final tutorialSummary = textSizeIn(
        tester,
        tutorial,
        AppStrings.guideTutorialSummary,
      );

      for (final page in OverviewPage.values) {
        final tile = find.byKey(guidePageKey(page));
        final title = AppStrings.overviewPageTitle(page);
        final summary = AppStrings.overviewPageSummary(page);

        expect(
          textSizeIn(tester, tile, title),
          lessThan(tutorialTitle),
          reason: '$page',
        );
        expect(
          textSizeIn(tester, tile, summary),
          lessThan(tutorialSummary),
          reason: '$page',
        );
        expect(iconSizeIn(tester, tile), lessThan(24), reason: '$page');
      }
    });
  });

  group('GuideScreen: voci', () {
    testWidgets('ogni schermata apre la sua panoramica', (tester) async {
      await showGuide(tester);

      for (final page in OverviewPage.values) {
        await tester.tap(find.byKey(guidePageKey(page)));
        await tester.pumpAndSettle();

        final screen = tester.widget<OverviewPageScreen>(
          find.byType(OverviewPageScreen),
        );
        expect(screen.page, page);
        expect(find.byType(GuideScreen), findsNothing, reason: '$page');

        await tester.pageBack();
        await tester.pumpAndSettle();
      }
    });

    testWidgets("non apre le schermate vere dell'app", (tester) async {
      await showGuide(tester);

      await tester.tap(find.byKey(guidePageKey(OverviewPage.cube)));
      await tester.pumpAndSettle();

      expect(find.byType(OverviewPageScreen), findsOneWidget);
      expect(find.byType(CubeScreen), findsNothing);
      expect(find.byType(AttemptScreen), findsNothing);
      expect(find.byType(ConnectionScreen), findsNothing);
    });

    testWidgets('la voce del tutorial apre il tutorial', (tester) async {
      await showGuide(tester);

      await tester.tap(find.byKey(guideTutorialKey));
      await tester.pumpAndSettle();

      expect(find.byType(TutorialScreen), findsOneWidget);
      expect(find.text(AppStrings.tutorialTitle), findsOneWidget);
    });

    testWidgets('dalla panoramica si torna alla Guida', (tester) async {
      await showGuide(tester);
      await tester.tap(find.byKey(guidePageKey(OverviewPage.data)));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(GuideScreen), findsOneWidget);
      expect(find.byType(OverviewPageScreen), findsNothing);
    });

    testWidgets('dal tutorial si torna alla Guida', (tester) async {
      await showGuide(tester);
      await tester.tap(find.byKey(guideTutorialKey));
      await tester.pumpAndSettle();

      await tester.pageBack();
      await tester.pumpAndSettle();

      expect(find.byType(GuideScreen), findsOneWidget);
      expect(find.byType(TutorialScreen), findsNothing);
    });
  });

  group('La sezione Guida', () {
    testWidgets("è l'ultima della schermata iniziale e apre la Guida", (
      tester,
    ) async {
      final section = AppSections.all.last;

      expect(section.title, AppStrings.sectionGuide);
      expect(section.isAvailable, isTrue);

      await tester.pumpWidget(
        MaterialApp(home: Builder(builder: section.builder!)),
      );

      expect(find.byType(GuideScreen), findsOneWidget);
    });
  });
}
