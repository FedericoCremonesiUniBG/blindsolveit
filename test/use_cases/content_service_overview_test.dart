import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

// La panoramica delle schermate dentro ContentService (card #77).

void main() {
  late ContentService service;

  setUp(() => service = ContentService());

  group('ContentService: schermate della panoramica', () {
    test("sono tutte, nell'ordine della guida", () {
      expect(service.overviewPages, OverviewPage.values);
      expect(service.overviewPages, hasLength(10));
    });

    test('la lista non si può modificare', () {
      expect(
        () => service.overviewPages.add(OverviewPage.home),
        throwsUnsupportedError,
      );
      expect(() => service.overviewPages.clear(), throwsUnsupportedError);
    });
  });

  group('ContentService: zone della panoramica', () {
    test("le zone di una schermata sono le sue, dall'alto in basso", () {
      for (final page in OverviewPage.values) {
        expect(service.overviewZones(page), page.zones, reason: '$page');
      }
    });

    test('alcune schermate', () {
      expect(service.overviewZones(OverviewPage.home), [
        OverviewZone.homeConnection,
        OverviewZone.homeSections,
      ]);
      expect(service.overviewZones(OverviewPage.data), [
        OverviewZone.dataCategories,
        OverviewZone.dataExport,
        OverviewZone.dataImport,
      ]);
    });

    test('in tutto sono trentaquattro', () {
      final total = [
        for (final page in service.overviewPages)
          ...service.overviewZones(page),
      ];

      expect(total, OverviewZone.values);
    });

    test('la lista di una schermata non si può modificare', () {
      final zones = service.overviewZones(OverviewPage.cube);

      expect(() => zones.add(OverviewZone.dataExport), throwsUnsupportedError);
      expect(zones.clear, throwsUnsupportedError);
    });

    test('due servizi danno le stesse zone', () {
      expect(
        ContentService().overviewZones(OverviewPage.review),
        service.overviewZones(OverviewPage.review),
      );
    });
  });
}
