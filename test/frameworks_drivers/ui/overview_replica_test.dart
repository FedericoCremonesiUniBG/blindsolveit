import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/overview_replica.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';

// La replica di una schermata della panoramica (card #77): la barra, le zone
// una sotto l'altra e una sola in evidenza alla volta. I contenuti delle zone
// sono in `overview_replicas_test.dart`.

final _zones = OverviewPage.attempt.zones;

void main() {
  /// Mostra la replica della schermata del tentativo, con la zona [selected]
  /// in evidenza, su uno schermo largo [width] e molto alto; [inset] è il
  /// margine ai lati, come nella schermata della panoramica.
  Future<void> show(
    WidgetTester tester, {
    int selected = 0,
    ValueChanged<int>? onSelected,
    double width = 400,
    double inset = 0,
    List<OverviewZone>? zones,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 4000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: EdgeInsets.symmetric(horizontal: inset),
            child: OverviewReplica(
              title: AppStrings.sectionAttempt,
              zones: zones ?? _zones,
              selected: selected,
              onSelected: onSelected ?? (_) {},
            ),
          ),
        ),
      ),
    );
  }

  /// Un discendente della zona [index] che sta sopra a tutti gli altri
  /// dello stesso tipo: quello della replica, non quelli dei suoi contenuti.
  Finder firstIn(int index, Type type) {
    final zone = find.byKey(overviewZoneKey(index));
    return find.descendant(of: zone, matching: find.byType(type)).first;
  }

  BoxDecoration decorationOf(WidgetTester tester, int index) =>
      tester.widget<DecoratedBox>(firstIn(index, DecoratedBox)).decoration
          as BoxDecoration;

  BorderSide borderOf(WidgetTester tester, int index) =>
      (decorationOf(tester, index).border! as Border).top;

  double opacityOf(WidgetTester tester, int index) =>
      tester.widget<Opacity>(firstIn(index, Opacity)).opacity;

  ColorScheme schemeOf(WidgetTester tester) {
    return Theme.of(tester.element(find.byType(OverviewReplica))).colorScheme;
  }

  /// Il widget `Semantics` che dà alla zona [index] il suo nome e il suo
  /// stato.
  Semantics semanticsOf(WidgetTester tester, int index) {
    bool isButtonSemantics(Widget widget) =>
        widget is Semantics && widget.properties.button == true;

    return tester.widget<Semantics>(
      find.ancestor(
        of: find.byKey(overviewZoneKey(index)),
        matching: find.byWidgetPredicate(isButtonSemantics),
      ),
    );
  }

  group('overviewZoneIsBar', () {
    test('solo la zona del Bluetooth della vista del cubo è la barra', () {
      final bars = [
        for (final zone in OverviewZone.values)
          if (overviewZoneIsBar(zone)) zone,
      ];

      expect(bars, [OverviewZone.cubeBluetooth]);
    });
  });

  group('OverviewReplica: contenuto', () {
    testWidgets('ha la barra con il titolo della schermata', (tester) async {
      await show(tester);

      final bar = find.byKey(overviewBarKey);
      final title = find.text(AppStrings.sectionAttempt);

      expect(bar, findsOneWidget);
      expect(find.descendant(of: bar, matching: title), findsOneWidget);
      expect(tester.getSize(bar).height, kToolbarHeight);
    });

    testWidgets('la barra ha la freccia, tranne nella schermata iniziale', (
      tester,
    ) async {
      await show(tester);

      expect(find.byIcon(Icons.arrow_back), findsOneWidget);

      await show(tester, zones: OverviewPage.home.zones);

      expect(find.byKey(overviewBarKey), findsOneWidget);
      expect(find.byIcon(Icons.arrow_back), findsNothing);
    });

    testWidgets('nella vista del cubo la barra è la prima zona', (
      tester,
    ) async {
      await show(tester, zones: OverviewPage.cube.zones);

      expect(find.byKey(overviewBarKey), findsNothing);
      expect(find.byIcon(Icons.arrow_back), findsOneWidget);
      expect(find.byIcon(Icons.bluetooth), findsOneWidget);
      expect(
        find.descendant(
          of: find.byKey(overviewZoneKey(0)),
          matching: find.byIcon(Icons.bluetooth),
        ),
        findsOneWidget,
      );
    });

    testWidgets('ha una zona per ogni zona, con il suo nome', (tester) async {
      await show(tester);

      for (var i = 0; i < _zones.length; i++) {
        expect(find.byKey(overviewZoneKey(i)), findsOneWidget);
        expect(
          semanticsOf(tester, i).properties.label,
          AppStrings.overviewZoneLabel(_zones[i]),
          reason: _zones[i].name,
        );
      }
      expect(find.byKey(overviewZoneKey(_zones.length)), findsNothing);
    });

    testWidgets("le zone stanno una sotto l'altra, nell'ordine", (
      tester,
    ) async {
      await show(tester);

      for (var i = 1; i < _zones.length; i++) {
        final above = tester.getBottomLeft(find.byKey(overviewZoneKey(i - 1)));
        final below = tester.getTopLeft(find.byKey(overviewZoneKey(i)));

        expect(below.dy, greaterThan(above.dy), reason: _zones[i].name);
        expect(below.dx, above.dx);
      }
    });

    testWidgets("con le zone di un'altra schermata cambiano le zone", (
      tester,
    ) async {
      await show(tester, zones: OverviewPage.home.zones);

      expect(find.byKey(overviewZoneKey(1)), findsOneWidget);
      expect(find.byKey(overviewZoneKey(2)), findsNothing);
    });
  });

  group('OverviewReplica: zona in evidenza', () {
    testWidgets('la zona scelta ha il bordo spesso del colore primario', (
      tester,
    ) async {
      await show(tester, selected: 2);

      final border = borderOf(tester, 2);

      expect(border.width, OverviewReplica.selectedBorderWidth);
      expect(border.color, schemeOf(tester).primary);
    });

    testWidgets('le altre zone hanno lo stesso bordo, ma trasparente', (
      tester,
    ) async {
      await show(tester, selected: 2);

      for (final i in [0, 1, 3, 4]) {
        final border = borderOf(tester, i);

        expect(border.width, OverviewReplica.selectedBorderWidth);
        expect(border.color, Colors.transparent);
      }
    });

    testWidgets('la zona scelta è in piena luce, le altre sono attenuate', (
      tester,
    ) async {
      await show(tester, selected: 2);

      expect(opacityOf(tester, 2), 1);
      for (final i in [0, 1, 3, 4]) {
        expect(opacityOf(tester, i), OverviewReplica.dimmedOpacity);
      }
    });

    testWidgets('la zona in evidenza è una sola, qualunque sia', (
      tester,
    ) async {
      for (var selected = 0; selected < _zones.length; selected++) {
        await show(tester, selected: selected);

        final primary = schemeOf(tester).primary;
        final lit = [
          for (var i = 0; i < _zones.length; i++)
            if (borderOf(tester, i).color == primary) i,
        ];

        expect(lit, [selected]);
      }
    });

    testWidgets('la zona in evidenza si segnala anche ai lettori di schermo', (
      tester,
    ) async {
      await show(tester, selected: 3);

      expect(semanticsOf(tester, 3).properties.selected, isTrue);
      expect(semanticsOf(tester, 0).properties.selected, isFalse);
      expect(semanticsOf(tester, 4).properties.selected, isFalse);
    });

    testWidgets('ogni zona si presenta come un pulsante', (tester) async {
      await show(tester);

      for (var i = 0; i < _zones.length; i++) {
        expect(semanticsOf(tester, i).properties.button, isTrue);
      }
    });
  });

  group('OverviewReplica: tocco', () {
    testWidgets('toccare una zona dà il suo numero', (tester) async {
      final touched = <int>[];
      await show(tester, onSelected: touched.add);

      await tester.tap(find.byKey(overviewZoneKey(3)));
      await tester.tap(find.byKey(overviewZoneKey(0)));

      expect(touched, [3, 0]);
    });

    testWidgets('toccare la zona già in evidenza la dà lo stesso', (
      tester,
    ) async {
      final touched = <int>[];
      await show(tester, selected: 2, onSelected: touched.add);

      await tester.tap(find.byKey(overviewZoneKey(2)));

      expect(touched, [2]);
    });

    testWidgets('toccare un pulsante della replica dà il numero della zona', (
      tester,
    ) async {
      final touched = <int>[];
      await show(tester, selected: 1, onSelected: touched.add);

      await tester.tap(find.text(AppStrings.attemptStart), warnIfMissed: false);

      expect(touched, [1]);
    });

    testWidgets('toccare la barra non dà niente', (tester) async {
      final touched = <int>[];
      await show(tester, onSelected: touched.add);

      await tester.tap(find.byKey(overviewBarKey));

      expect(touched, isEmpty);
    });
  });

  group('OverviewReplica: scorrimento', () {
    testWidgets('cambiando la zona in evidenza la porta in vista', (
      tester,
    ) async {
      const height = 500.0;
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.binding.setSurfaceSize(const Size(400, height));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<void> showSelected(int selected) => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              controller: controller,
              child: OverviewReplica(
                title: AppStrings.sectionAttempt,
                zones: _zones,
                selected: selected,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );

      final last = _zones.length - 1;
      await showSelected(0);

      expect(controller.offset, 0);
      expect(
        tester.getTopLeft(find.byKey(overviewZoneKey(last))).dy,
        greaterThan(height),
      );

      await showSelected(last);
      await tester.pump();
      await tester.pump(OverviewReplica.scrollDuration);

      expect(controller.offset, greaterThan(0));
      expect(
        tester.getTopLeft(find.byKey(overviewZoneKey(last))).dy,
        lessThan(height),
      );
    });

    testWidgets('lasciando la stessa zona la replica non si sposta', (
      tester,
    ) async {
      final controller = ScrollController();
      addTearDown(controller.dispose);
      await tester.binding.setSurfaceSize(const Size(400, 500));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      Future<void> showSelected() => tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              controller: controller,
              child: OverviewReplica(
                title: AppStrings.sectionAttempt,
                zones: _zones,
                selected: 3,
                onSelected: (_) {},
              ),
            ),
          ),
        ),
      );

      await showSelected();
      await showSelected();
      await tester.pump(OverviewReplica.scrollDuration);

      expect(controller.offset, 0);
    });
  });

  group('OverviewReplica: larghezza', () {
    /// La larghezza a cui la replica appare sullo schermo: quella della barra,
    /// che la attraversa tutta, misurata dopo la riduzione.
    double shownWidth(WidgetTester tester) {
      final bar = find.byKey(overviewBarKey);
      return tester.getBottomRight(bar).dx - tester.getTopLeft(bar).dx;
    }

    testWidgets('è disegnata alla larghezza di uno schermo vero', (
      tester,
    ) async {
      await show(tester, width: 800);

      expect(
        tester.getSize(find.byKey(overviewBarKey)).width,
        OverviewReplica.screenWidth,
      );
    });

    testWidgets('su uno schermo largo appare rimpicciolita della scala', (
      tester,
    ) async {
      await show(tester, width: 800);

      expect(
        shownWidth(tester),
        closeTo(OverviewReplica.screenWidth * OverviewReplica.scale, 0.01),
      );
    });

    testWidgets('su uno schermo stretto si rimpicciolisce ancora', (
      tester,
    ) async {
      await show(tester, width: 300, inset: 16);

      expect(shownWidth(tester), closeTo(300 - 32, 0.01));
      expect(
        tester.getSize(find.byKey(overviewBarKey)).width,
        OverviewReplica.screenWidth,
      );
      expect(tester.takeException(), isNull);
    });

    testWidgets('il contenuto di una zona è largo come in una schermata', (
      tester,
    ) async {
      await show(tester, width: 800);

      expect(
        tester.getSize(firstIn(0, Opacity)).width,
        OverviewReplica.contentWidth,
      );
    });

    testWidgets('il bordo della replica sta sopra al contenuto', (
      tester,
    ) async {
      await show(tester, width: 800);

      final frames = tester
          .widgetList<DecoratedBox>(
            find.ancestor(
              of: find.byKey(overviewBarKey),
              matching: find.byType(DecoratedBox),
            ),
          )
          .where((box) => box.position == DecorationPosition.foreground);

      expect(frames, hasLength(1));
    });

    for (final page in OverviewPage.values) {
      testWidgets('${page.name}: sta in uno schermo da 360', (tester) async {
        await show(tester, zones: page.zones, width: 360, inset: 16);

        expect(tester.takeException(), isNull);
      });
    }
  });

  group('OverviewReplica: fedeltà alla schermata vera', () {
    testWidgets('i pulsanti della rotazione della vista stanno su una riga', (
      tester,
    ) async {
      final page = OverviewZone.cubeRotation.page;
      await show(tester, zones: page.zones, width: 800);

      final buttons = find.descendant(
        of: find.byType(ViewRotationControls),
        matching: find.byType(OutlinedButton),
      );
      final tops = {
        for (var i = 0; i < 6; i++) tester.getTopLeft(buttons.at(i)).dy,
      };

      expect(buttons, findsNWidgets(6));
      expect(tops, hasLength(1));
    });

    for (final page in OverviewPage.values) {
      testWidgets('${page.name}: le zone sono alte come a larghezza vera', (
        tester,
      ) async {
        final zones = page.zones.where((zone) => !overviewZoneIsBar(zone));
        await show(tester, zones: page.zones, width: 800);
        final inReplica = [
          for (final zone in zones)
            tester.getSize(firstIn(page.zones.indexOf(zone), Opacity)).height,
        ];

        // Le stesse zone da sole, larghe quanto il contenuto di una
        // schermata vera.
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    for (final zone in zones)
                      SizedBox(
                        key: ValueKey(zone),
                        width: OverviewReplica.contentWidth,
                        child: overviewZoneReplica(zone),
                      ),
                  ],
                ),
              ),
            ),
          ),
        );
        final alone = [
          for (final zone in zones)
            tester.getSize(find.byKey(ValueKey(zone))).height,
        ];

        expect(inReplica, alone);
      });
    }
  });
}
