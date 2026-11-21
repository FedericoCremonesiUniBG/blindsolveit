import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_sections.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

void main() {
  group('AppSections', () {
    test("le sezioni sono nell'ordine del piano", () {
      // L'ordine segue le fasi: prima la vista del cubo (F5), poi il
      // tentativo (F6), lo storico e la revisione (F7) e gli strumenti e la
      // guida (F8).
      final titles = [for (final section in AppSections.all) section.title];

      expect(titles, [
        AppStrings.sectionCube,
        AppStrings.sectionAttempt,
        AppStrings.sectionReview,
        AppStrings.sectionTranscription,
        AppStrings.sectionAlgorithms,
        AppStrings.sectionAssociations,
        AppStrings.sectionData,
        AppStrings.sectionGuide,
      ]);
    });

    test('sono disponibili le prime sette sezioni', () {
      // Cubo, tentativo, storico, trascrizione, setup moves con algoritmi,
      // associazioni e dati. Ogni card che realizza una sezione la rende
      // disponibile e aggiorna questo elenco.
      final available = [
        for (final section in AppSections.all)
          if (section.isAvailable) section.title,
      ];

      expect(available, [
        AppStrings.sectionCube,
        AppStrings.sectionAttempt,
        AppStrings.sectionReview,
        AppStrings.sectionTranscription,
        AppStrings.sectionAlgorithms,
        AppStrings.sectionAssociations,
        AppStrings.sectionData,
      ]);
    });

    test('titoli e descrizioni sono tutti diversi', () {
      final titles = {for (final section in AppSections.all) section.title};
      final descriptions = {
        for (final section in AppSections.all) section.description,
      };

      expect(titles, hasLength(AppSections.all.length));
      expect(descriptions, hasLength(AppSections.all.length));
    });
  });
}
