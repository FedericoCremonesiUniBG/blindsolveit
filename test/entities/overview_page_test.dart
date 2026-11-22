import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/overview_page.dart';

// Le schermate e le zone della panoramica della guida (card #77).

void main() {
  group('OverviewPage', () {
    test("ci sono dieci schermate, nell'ordine della guida", () {
      expect(OverviewPage.values, [
        OverviewPage.home,
        OverviewPage.connection,
        OverviewPage.cube,
        OverviewPage.attempt,
        OverviewPage.history,
        OverviewPage.review,
        OverviewPage.transcription,
        OverviewPage.algorithms,
        OverviewPage.associations,
        OverviewPage.data,
      ]);
    });

    test('ogni schermata ha almeno due zone', () {
      for (final page in OverviewPage.values) {
        expect(page.zones.length, greaterThanOrEqualTo(2), reason: '$page');
      }
    });

    test('le zone di ogni schermata sono quelle che la nominano', () {
      for (final page in OverviewPage.values) {
        for (final zone in page.zones) {
          expect(zone.page, page);
        }
      }
    });

    test('il numero di zone di ogni schermata', () {
      final sizes = [for (final p in OverviewPage.values) p.zones.length];

      expect(sizes, [2, 3, 3, 5, 3, 4, 4, 3, 4, 3]);
    });

    test('le zone di tutte le schermate sono tutte, una volta sola', () {
      final all = [for (final page in OverviewPage.values) ...page.zones];

      expect(all, OverviewZone.values);
      expect(all.toSet(), hasLength(OverviewZone.values.length));
    });

    test("le zone di una schermata stanno una dopo l'altra", () {
      // Se non fosse così, l'ordine delle zone di una schermata (che è
      // quello in cui la guida le spiega) non sarebbe quello dell'elenco.
      final pages = [for (final zone in OverviewZone.values) zone.page];
      for (final page in OverviewPage.values) {
        final first = pages.indexOf(page);
        final last = pages.lastIndexOf(page);

        expect(last - first + 1, page.zones.length, reason: '$page');
      }
    });
  });

  group('OverviewZone', () {
    test('ci sono trentaquattro zone', () {
      expect(OverviewZone.values, hasLength(34));
    });

    test('il nome di ogni zona comincia con quello della sua schermata', () {
      for (final zone in OverviewZone.values) {
        expect(zone.name, startsWith(zone.page.name), reason: zone.name);
      }
    });

    test('alcune zone', () {
      expect(OverviewZone.homeConnection.page, OverviewPage.home);
      expect(OverviewZone.cubeView.page, OverviewPage.cube);
      expect(OverviewZone.dataImport.page, OverviewPage.data);
    });
  });
}
