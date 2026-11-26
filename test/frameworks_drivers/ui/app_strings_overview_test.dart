import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

/// Il trattino lungo, scritto con il suo codice per non averlo nel file.
final _dash = String.fromCharCode(0x2014);

void main() {
  group('AppStrings: guida, testi fissi', () {
    const texts = [
      AppStrings.guideOverviewHeading,
      AppStrings.guideOverviewIntro,
      AppStrings.guideTutorialHeading,
      AppStrings.guideTutorialSummary,
      AppStrings.overviewPreviousZone,
      AppStrings.overviewNextZone,
      AppStrings.overviewReplicaNote,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test('i testi non hanno il trattino lungo né la barra verticale', () {
      for (final text in texts) {
        expect(text, isNot(contains(_dash)));
        expect(text, isNot(contains('|')));
      }
    });

    test('la nota e la presentazione parlano della replica e del cubo', () {
      expect(AppStrings.overviewReplicaNote, contains('dati di esempio'));
      expect(AppStrings.overviewReplicaNote, contains('cubo in 3D'));
      expect(AppStrings.guideOverviewIntro, contains('replica'));
      expect(AppStrings.guideOverviewIntro, contains('dati di esempio'));
    });

    test('il numero della zona', () {
      expect(AppStrings.overviewZoneOf(1, 3), 'Zona 1 di 3');
      expect(AppStrings.overviewZoneOf(5, 5), 'Zona 5 di 5');
    });

    test('la guida ha il titolo di una sezione', () {
      expect(AppStrings.sectionGuide, 'Guida');
      expect(AppStrings.guideOverviewHeading, 'Panoramica');
      expect(AppStrings.guideTutorialHeading, 'Tutorial');
    });
  });

  group('AppStrings: guida, schermate', () {
    test('ogni schermata ha un titolo, e sono tutti diversi', () {
      final titles = [
        for (final page in OverviewPage.values)
          AppStrings.overviewPageTitle(page),
      ];

      expect(titles, hasLength(10));
      expect(titles, everyElement(isNotEmpty));
      expect(titles.toSet(), hasLength(10));
    });

    test("i titoli sono quelli che l'app mostra nella barra", () {
      String title(OverviewPage page) => AppStrings.overviewPageTitle(page);

      expect(title(OverviewPage.connection), AppStrings.connectionTitle);
      expect(title(OverviewPage.cube), AppStrings.sectionCube);
      expect(title(OverviewPage.attempt), AppStrings.sectionAttempt);
      expect(title(OverviewPage.history), AppStrings.sectionReview);
      expect(title(OverviewPage.review), AppStrings.reviewTitle);
      expect(
        title(OverviewPage.transcription),
        AppStrings.sectionTranscription,
      );
      expect(title(OverviewPage.algorithms), AppStrings.sectionAlgorithms);
      expect(title(OverviewPage.associations), AppStrings.sectionAssociations);
      expect(title(OverviewPage.data), AppStrings.sectionData);
    });

    test('la schermata iniziale ha un titolo suo', () {
      final title = AppStrings.overviewPageTitle(OverviewPage.home);

      expect(title, 'Schermata iniziale');
    });

    test('ogni schermata ha una riga che dice a che cosa serve', () {
      final summaries = [
        for (final page in OverviewPage.values)
          AppStrings.overviewPageSummary(page),
      ];

      expect(summaries, everyElement(isNotEmpty));
      expect(summaries.toSet(), hasLength(10));
    });

    test('titoli e righe non hanno il trattino lungo né la barra', () {
      for (final page in OverviewPage.values) {
        for (final text in [
          AppStrings.overviewPageTitle(page),
          AppStrings.overviewPageSummary(page),
        ]) {
          expect(text, isNot(contains(_dash)));
          expect(text, isNot(contains('|')));
        }
      }
    });
  });

  group('AppStrings: guida, zone', () {
    test("ogni zona ha un'etichetta breve", () {
      for (final zone in OverviewZone.values) {
        final label = AppStrings.overviewZoneLabel(zone);

        expect(label, isNotEmpty, reason: zone.name);
        expect(label.length, lessThanOrEqualTo(24), reason: zone.name);
      }
    });

    test('le etichette di una schermata sono tutte diverse', () {
      for (final page in OverviewPage.values) {
        final labels = [
          for (final zone in page.zones) AppStrings.overviewZoneLabel(zone),
        ];

        expect(labels.toSet(), hasLength(labels.length), reason: '$page');
      }
    });

    test('ogni zona ha un testo, e sono tutti diversi', () {
      final texts = [
        for (final zone in OverviewZone.values)
          AppStrings.overviewZoneText(zone),
      ];

      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(OverviewZone.values.length));
    });

    test("i testi finiscono con il punto e sono più lunghi dell'etichetta", () {
      for (final zone in OverviewZone.values) {
        final text = AppStrings.overviewZoneText(zone);

        expect(text, endsWith('.'), reason: zone.name);
        expect(
          text.length,
          greaterThan(AppStrings.overviewZoneLabel(zone).length),
          reason: zone.name,
        );
      }
    });

    test('etichette e testi non hanno il trattino lungo né la barra', () {
      for (final zone in OverviewZone.values) {
        for (final text in [
          AppStrings.overviewZoneLabel(zone),
          AppStrings.overviewZoneText(zone),
        ]) {
          expect(text, isNot(contains(_dash)), reason: zone.name);
          expect(text, isNot(contains('|')), reason: zone.name);
        }
      }
    });

    test('i testi non nominano il cubo con il suo indirizzo', () {
      for (final zone in OverviewZone.values) {
        expect(
          AppStrings.overviewZoneText(zone),
          isNot(matches(RegExp(r'[0-9A-F]{2}(:[0-9A-F]{2}){5}'))),
          reason: zone.name,
        );
      }
    });

    test("i pulsanti nominati sono quelli che l'app mostra", () {
      expect(
        AppStrings.overviewZoneText(OverviewZone.algorithmsExercise),
        contains(AppStrings.setupExerciseOpen),
      );
      final result = AppStrings.overviewZoneText(OverviewZone.attemptResult);
      expect(result, contains(AppStrings.attemptResultDnf));
      expect(result, contains(AppStrings.attemptResultPlusTwo));
      expect(
        result.toLowerCase(),
        contains(AppStrings.attemptTimeOfficial.toLowerCase()),
      );
    });

    test('il testo della revisione nomina le scelte delle setup moves', () {
      final text = AppStrings.overviewZoneText(OverviewZone.reviewSections);

      expect(text, contains(AppStrings.reviewSetupMovesAttempt));
      expect(text, contains(AppStrings.reviewSetupMovesCurrent));
      expect(text, contains('la solve salvata non cambia'));
    });

    test('il testo della vista del cubo dice come si gira con le dita', () {
      final text = AppStrings.overviewZoneText(OverviewZone.cubeView);

      expect(text, contains('orizzontale'));
      expect(text, contains('verticale'));
      expect(text, contains('due dita'));
      expect(text, contains('quarto di giro'));
      expect(text, contains('al centro del cubo'));
      expect(text, contains('la pagina non scorre'));
    });

    test('i testi dei comandi della vista dicono dove stanno e che fanno', () {
      final rotation = AppStrings.overviewZoneText(OverviewZone.cubeRotation);
      final memo = AppStrings.overviewZoneText(
        OverviewZone.attemptMemoExecution,
      );
      final replay = AppStrings.overviewZoneText(OverviewZone.reviewReplay);

      expect(rotation, contains('freccia'));
      expect(memo, contains('girarne la vista'));
      expect(memo, contains('anche sul cubo'));
      expect(replay, contains('girare la vista'));
      expect(replay, contains('con le dita'));
    });

    test("il testo dell'esercizio nomina i comandi della domanda", () {
      final text = AppStrings.overviewZoneText(OverviewZone.algorithmsExercise);

      expect(text, contains(AppStrings.setupExerciseCheck));
      expect(text, contains(AppStrings.setupExerciseRetry));
      expect(text, contains('soluzione'));
      expect(text, contains('sbagliata'));
    });

    test('la nota della replica dice che il cubo non si gira', () {
      expect(AppStrings.overviewReplicaNote, contains('non si gira'));
    });

    test("il testo dell'orientamento descrive le due rotelle", () {
      final text = AppStrings.overviewZoneText(OverviewZone.attemptOrientation);

      expect(text, contains('rotelle'));
      expect(text, contains('in alto'));
      expect(text, contains('davanti'));
    });

    test('i testi delle associazioni dicono quello che la replica mostra', () {
      final letters = AppStrings.overviewZoneText(
        OverviewZone.associationsLetters,
      );
      final word = AppStrings.overviewZoneText(OverviewZone.associationsWord);

      expect(letters, contains('conto'));
      expect(letters, contains('A-D'));
      expect(word, contains('si scrive la parola'));
      expect(word, contains('campo vuoto'));
    });

    test("i testi delle istruzioni sono all'infinito", () {
      expect(
        AppStrings.overviewZoneText(OverviewZone.homeConnection),
        contains('Toccarla'),
      );
      expect(
        AppStrings.overviewZoneText(OverviewZone.homeSections),
        contains('Toccarne'),
      );
      expect(
        AppStrings.overviewZoneText(OverviewZone.connectionSearch),
        contains('Toccare'),
      );
      expect(
        AppStrings.overviewZoneText(OverviewZone.historyOpen),
        startsWith('Toccare'),
      );
    });
  });
}
