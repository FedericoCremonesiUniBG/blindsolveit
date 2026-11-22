import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_page_screen.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replica.dart';

// La panoramica di una schermata (card #77): il testo della zona in evidenza
// in alto e, sotto, la replica della schermata con le sue zone. Non ha
// bisogno di nessun provider: non usa il cubo, il database né le preferenze.

void main() {
  /// Apre la panoramica della schermata [page] su uno schermo alto [height],
  /// perché il pannello e buona parte della replica stiano nello schermo di
  /// prova.
  Future<void> showPage(
    WidgetTester tester,
    OverviewPage page, {
    double height = 1600,
  }) async {
    await tester.binding.setSurfaceSize(Size(400, height));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: OverviewPageScreen(page: page)));
  }

  /// Lo scorrimento della lista sotto il pannello, quella con la replica.
  final listScrollable = find.descendant(
    of: find.byType(ListView),
    matching: find.byType(Scrollable),
  );

  /// Il testo con la chiave [key].
  String textOf(WidgetTester tester, Key key) =>
      tester.widget<Text>(find.byKey(key)).data!;

  /// Se il pulsante con la chiave [key] si può premere.
  bool isEnabled(WidgetTester tester, Key key) {
    final widget = tester.widget(find.byKey(key));
    return switch (widget) {
      OutlinedButton(:final onPressed) => onPressed != null,
      FilledButton(:final onPressed) => onPressed != null,
      _ => throw StateError('Non è un pulsante: $widget'),
    };
  }

  /// Il colore del bordo della zona [index] della replica: quello primario
  /// per la zona in evidenza, trasparente per le altre.
  Color borderColorOf(WidgetTester tester, int index) {
    final box = tester.widget<DecoratedBox>(
      find
          .descendant(
            of: find.byKey(overviewZoneKey(index)),
            matching: find.byType(DecoratedBox),
          )
          .first,
    );
    return ((box.decoration as BoxDecoration).border! as Border).top.color;
  }

  /// I numeri delle zone in evidenza nella replica (da 0), tra le prime
  /// [zones].
  List<int> highlighted(WidgetTester tester, int zones) {
    final context = tester.element(find.byType(OverviewPageScreen));
    final primary = Theme.of(context).colorScheme.primary;
    return [
      for (var i = 0; i < zones; i++)
        if (borderColorOf(tester, i) == primary) i,
    ];
  }

  /// Porta in vista la zona [index] della replica e la tocca.
  Future<void> tapZone(WidgetTester tester, int index) async {
    final zone = find.byKey(overviewZoneKey(index));

    await tester.ensureVisible(zone);
    await tester.tap(zone);
    await tester.pump();
  }

  /// Controlla il numero, il nome e il testo della zona [index] (da 0) di
  /// [page], e che sia l'unica in evidenza nella replica.
  void expectZone(WidgetTester tester, OverviewPage page, int index) {
    final zones = page.zones;
    final zone = zones[index];

    expect(
      textOf(tester, overviewCounterKey),
      AppStrings.overviewZoneOf(index + 1, zones.length),
    );
    expect(
      textOf(tester, overviewLabelKey),
      AppStrings.overviewZoneLabel(zone),
    );
    expect(textOf(tester, overviewTextKey), AppStrings.overviewZoneText(zone));
    expect(highlighted(tester, zones.length), [index]);
  }

  group('OverviewPageScreen: contenuto', () {
    testWidgets('mostra il titolo della schermata e a che cosa serve', (
      tester,
    ) async {
      await showPage(tester, OverviewPage.attempt);

      // Il titolo sta nella barra della schermata e nella barra della replica.
      expect(find.text(AppStrings.sectionAttempt), findsNWidgets(2));
      expect(
        find.text(AppStrings.overviewPageSummary(OverviewPage.attempt)),
        findsOneWidget,
      );
    });

    testWidgets('mostra la replica con una zona per ogni zona', (tester) async {
      await showPage(tester, OverviewPage.attempt);

      expect(find.byType(OverviewReplica), findsOneWidget);
      for (var i = 0; i < OverviewPage.attempt.zones.length; i++) {
        expect(find.byKey(overviewZoneKey(i)), findsOneWidget);
      }
      expect(
        find.byKey(overviewZoneKey(OverviewPage.attempt.zones.length)),
        findsNothing,
      );
    });

    testWidgets('parte dalla prima zona', (tester) async {
      await showPage(tester, OverviewPage.attempt);

      expectZone(tester, OverviewPage.attempt, 0);
    });

    testWidgets('dice che la replica usa dati di esempio', (tester) async {
      await showPage(tester, OverviewPage.attempt);
      final note = find.text(AppStrings.overviewReplicaNote);

      // La nota sta in fondo alla lista, sotto la replica, e la lista
      // costruisce solo quello che sta vicino allo schermo.
      await tester.scrollUntilVisible(note, 300, scrollable: listScrollable);

      expect(note, findsOneWidget);
    });

    testWidgets('il pannello sta sopra la replica', (tester) async {
      await showPage(tester, OverviewPage.attempt);

      final panel = tester.getTopLeft(find.byKey(overviewTextKey));
      final replica = tester.getTopLeft(find.byType(OverviewReplica));

      expect(panel.dy, lessThan(replica.dy));
    });

    testWidgets('il pannello resta fermo mentre la replica scorre', (
      tester,
    ) async {
      await showPage(tester, OverviewPage.attempt);
      final before = tester.getTopLeft(find.byKey(overviewCounterKey));
      final replicaBefore = tester.getTopLeft(find.byType(OverviewReplica));

      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pump();

      expect(tester.getTopLeft(find.byKey(overviewCounterKey)), before);
      expect(
        tester.getTopLeft(find.byType(OverviewReplica)).dy,
        lessThan(replicaBefore.dy),
      );
    });

    testWidgets('non ha barra in basso né collegamenti ad altre sezioni', (
      tester,
    ) async {
      await showPage(tester, OverviewPage.attempt);

      expect(find.byType(NavigationBar), findsNothing);
      expect(find.byType(BottomNavigationBar), findsNothing);
      for (final section in AppSections.all) {
        if (section.title == AppStrings.sectionAttempt) {
          continue;
        }
        expect(find.text(section.title), findsNothing, reason: section.title);
      }
      expect(find.text(AppStrings.connectionOpen), findsNothing);
    });
  });

  group('OverviewPageScreen: zone', () {
    testWidgets('il pulsante successivo porta alla zona dopo', (tester) async {
      await showPage(tester, OverviewPage.attempt);

      await tester.tap(find.byKey(overviewNextKey));
      await tester.pump();

      expectZone(tester, OverviewPage.attempt, 1);
    });

    testWidgets('il pulsante precedente torna alla zona prima', (tester) async {
      await showPage(tester, OverviewPage.attempt);
      await tester.tap(find.byKey(overviewNextKey));
      await tester.pump();
      await tester.tap(find.byKey(overviewNextKey));
      await tester.pump();

      await tester.tap(find.byKey(overviewPreviousKey));
      await tester.pump();

      expectZone(tester, OverviewPage.attempt, 1);
    });

    testWidgets('alla prima zona il precedente non si può premere', (
      tester,
    ) async {
      await showPage(tester, OverviewPage.attempt);

      expect(isEnabled(tester, overviewPreviousKey), isFalse);
      expect(isEnabled(tester, overviewNextKey), isTrue);
    });

    testWidgets("all'ultima zona il successivo non si può premere", (
      tester,
    ) async {
      await showPage(tester, OverviewPage.attempt);

      for (var i = 1; i < OverviewPage.attempt.zones.length; i++) {
        await tester.tap(find.byKey(overviewNextKey));
        await tester.pump();
      }

      expectZone(tester, OverviewPage.attempt, 4);
      expect(isEnabled(tester, overviewNextKey), isFalse);
      expect(isEnabled(tester, overviewPreviousKey), isTrue);
    });

    testWidgets('toccare una zona della replica porta a quella zona', (
      tester,
    ) async {
      await showPage(tester, OverviewPage.attempt);

      await tapZone(tester, 3);

      expectZone(tester, OverviewPage.attempt, 3);

      await tapZone(tester, 0);

      expectZone(tester, OverviewPage.attempt, 0);
    });

    testWidgets('dopo aver toccato una zona si prosegue da lì', (tester) async {
      await showPage(tester, OverviewPage.attempt);

      await tapZone(tester, 2);
      await tester.tap(find.byKey(overviewNextKey));
      await tester.pump();

      expectZone(tester, OverviewPage.attempt, 3);
    });

    testWidgets('la replica porta da sola in vista la zona scelta', (
      tester,
    ) async {
      const height = 700.0;
      await showPage(tester, OverviewPage.attempt, height: height);

      expect(tester.state<ScrollableState>(listScrollable).position.pixels, 0);

      for (var i = 1; i < OverviewPage.attempt.zones.length; i++) {
        await tester.tap(find.byKey(overviewNextKey));
        await tester.pump();
      }
      // Lo scorrimento parte dopo il fotogramma del tocco e comincia a
      // muoversi in quello dopo: servono altri due fotogrammi, l'ultimo
      // lungo quanto lo scorrimento.
      await tester.pump();
      await tester.pump(OverviewReplica.scrollDuration);

      final lastIndex = OverviewPage.attempt.zones.length - 1;
      final last = find.byKey(overviewZoneKey(lastIndex));
      final scrolled = tester
          .state<ScrollableState>(listScrollable)
          .position
          .pixels;

      expect(scrolled, greaterThan(0));
      expect(tester.getTopLeft(last).dy, lessThan(height));
    });

    testWidgets('con le zone di una schermata corta i due pulsanti bastano', (
      tester,
    ) async {
      await showPage(tester, OverviewPage.home);

      expectZone(tester, OverviewPage.home, 0);
      await tester.tap(find.byKey(overviewNextKey));
      await tester.pump();

      expectZone(tester, OverviewPage.home, 1);
      expect(isEnabled(tester, overviewNextKey), isFalse);
    });
  });

  group('OverviewPageScreen: tutte le schermate', () {
    for (final page in OverviewPage.values) {
      testWidgets('${page.name}: si scorrono tutte le zone, una per una', (
        tester,
      ) async {
        await showPage(tester, page);

        for (var i = 0; i < page.zones.length; i++) {
          expectZone(tester, page, i);
          if (i < page.zones.length - 1) {
            await tester.tap(find.byKey(overviewNextKey));
            await tester.pump();
          }
        }

        expect(isEnabled(tester, overviewNextKey), isFalse);
        expect(tester.takeException(), isNull);
      });
    }
  });
}
