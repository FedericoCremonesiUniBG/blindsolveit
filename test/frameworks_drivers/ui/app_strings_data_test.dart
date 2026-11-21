import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_view_state.dart';
import 'package:blindsolveit/use_cases/data_transfer_service.dart';

import '../../fixtures/review_attempts.dart';
import '../../fixtures/setup_moves_data_of.dart';

/// Un riepilogo di importazione di [category] con [count] elementi e
/// [duplicates] doppioni.
ImportSummary _summary(
  DataCategory category,
  int count, [
  int duplicates = 0,
]) => ImportSummary(category: category, count: count, duplicates: duplicates);

/// Un esito di tipo [kind] sulla categoria delle solve.
DataTransferNotice _notice(
  DataTransferNoticeKind kind, {
  ImportSummary? summary,
  String? detail,
}) => DataTransferNotice(
  kind,
  DataCategory.solves,
  summary: summary,
  detail: detail,
);

/// Tutti i testi che dipendono da una categoria o da un esito, per le prove
/// che valgono per ogni testo.
List<String> _dynamicTexts() {
  final package = <DataPackage>[
    SolvesPackage([reviewSaved()]),
    PreferencesPackage(
      UserPreferences(
        method: Method.oldPochmann,
        scheme: LetterScheme.speffz,
        orientation: Orientation.standard,
      ),
    ),
    SetupMovesPackage(setupMovesDataOf()),
    AssociationsPackage(WordAssociations({LetterPair('W', 'F'): 'Wi-Fi'})),
  ];
  return [
    for (final category in DataCategory.values) ...[
      AppStrings.dataCategoryName(category),
      AppStrings.dataCategoryHint(category),
      AppStrings.dataConfirmTitle(category),
      AppStrings.dataNothingToExport(category),
      AppStrings.dataImported(_summary(category, 2, 1)),
    ],
    for (final item in package) AppStrings.dataConfirmBody(item),
    for (final kind in DataTransferNoticeKind.values)
      AppStrings.dataNotice(
        _notice(
          kind,
          summary: _summary(DataCategory.solves, 3),
          detail: 'blindsolveit_solves_20261121.json',
        ),
      ),
  ];
}

void main() {
  group('AppStrings: dati', () {
    const texts = [
      AppStrings.dataIntro,
      AppStrings.dataExport,
      AppStrings.dataImport,
      AppStrings.dataUnavailable,
      AppStrings.dataRetry,
      AppStrings.dataConfirmCancel,
      AppStrings.dataConfirmReplace,
      AppStrings.dataExportFailed,
      AppStrings.dataUnreadableFile,
      AppStrings.dataImportFailed,
      AppStrings.dataImportedGeneric,
      AppStrings.dataPreferencesImported,
      AppStrings.dataSetupMovesImported,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i pulsanti sono all'infinito", () {
      expect(AppStrings.dataExport, 'Esportare');
      expect(AppStrings.dataImport, 'Importare');
      expect(AppStrings.dataRetry, 'Riprovare');
      expect(AppStrings.dataConfirmCancel, 'Annullare');
      expect(AppStrings.dataConfirmReplace, 'Sostituire');
    });

    test('il titolo della sezione è quello del piano', () {
      expect(AppStrings.sectionData, 'Dati');
    });

    test('i testi fissi non hanno il trattino lungo né la barra verticale', () {
      final dash = String.fromCharCode(0x2014);

      for (final text in texts) {
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });

    test('i testi per categoria e per esito non hanno trattino né barra', () {
      final dash = String.fromCharCode(0x2014);

      for (final text in _dynamicTexts()) {
        expect(text, isNotEmpty);
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });

    test('i testi per categoria e per esito non dicono null', () {
      for (final text in _dynamicTexts()) {
        expect(text, isNot(contains('null')));
      }
    });
  });

  group('AppStrings: nomi e spiegazioni delle categorie', () {
    test('i nomi sono quattro, non vuoti e diversi', () {
      final names = [
        for (final category in DataCategory.values)
          AppStrings.dataCategoryName(category),
      ];

      expect(names, hasLength(4));
      expect(names, everyElement(isNotEmpty));
      expect(names.toSet(), hasLength(4));
    });

    test('nessun nome è il titolo di una sezione', () {
      // Un nome uguale a un titolo di sezione farebbe credere che la scheda
      // porti a quella sezione.
      final sections = {
        AppStrings.sectionCube,
        AppStrings.sectionAttempt,
        AppStrings.sectionReview,
        AppStrings.sectionTranscription,
        AppStrings.sectionAlgorithms,
        AppStrings.sectionAssociations,
        AppStrings.sectionData,
        AppStrings.sectionGuide,
      };

      for (final category in DataCategory.values) {
        final name = AppStrings.dataCategoryName(category);

        expect(sections, isNot(contains(name)));
      }
    });

    test('i nomi sono quelli della schermata', () {
      expect(AppStrings.dataCategoryName(DataCategory.solves), 'Solve salvate');
      expect(
        AppStrings.dataCategoryName(DataCategory.preferences),
        'Preferenze',
      );
      expect(
        AppStrings.dataCategoryName(DataCategory.setupMoves),
        'Setup moves e algoritmi in uso',
      );
      expect(
        AppStrings.dataCategoryName(DataCategory.associations),
        'Associazioni tra lettere e parole',
      );
    });

    test('le spiegazioni sono quattro, non vuote e diverse', () {
      final hints = [
        for (final category in DataCategory.values)
          AppStrings.dataCategoryHint(category),
      ];

      expect(hints, everyElement(isNotEmpty));
      expect(hints.toSet(), hasLength(4));
    });

    test('le solve si aggiungono, il resto si sostituisce', () {
      expect(
        AppStrings.dataCategoryHint(DataCategory.solves),
        contains('aggiunge'),
      );
      for (final category in DataCategory.values) {
        if (category.replacesData) {
          final hint = AppStrings.dataCategoryHint(category);

          expect(hint, contains('sostituisce'));
        }
      }
    });
  });

  group('AppStrings: conferma prima di importare', () {
    test('i titoli sono domande, uno per categoria', () {
      final titles = [
        for (final category in DataCategory.values)
          AppStrings.dataConfirmTitle(category),
      ];

      expect(titles, everyElement(endsWith('?')));
      expect(titles.toSet(), hasLength(4));
    });

    test('il titolo delle solve dice che si aggiungono', () {
      expect(
        AppStrings.dataConfirmTitle(DataCategory.solves),
        'Aggiungere le solve?',
      );
    });

    test('gli altri titoli dicono che si sostituisce', () {
      for (final category in DataCategory.values) {
        if (category.replacesData) {
          expect(
            AppStrings.dataConfirmTitle(category),
            startsWith('Sostituire'),
          );
        }
      }
    });

    test('il testo per le solve dice quante sono, senza avvisi di perdita', () {
      final text = AppStrings.dataConfirmBody(
        SolvesPackage([reviewSaved(), reviewSaved(id: 2)]),
      );

      expect(text, contains('(2)'));
      expect(text, contains('senza duplicati'));
      expect(text, isNot(contains('ripristinare')));
    });

    test('il testo per le associazioni dice quante sono', () {
      final text = AppStrings.dataConfirmBody(
        AssociationsPackage(
          WordAssociations({
            LetterPair('W', 'F'): 'Wi-Fi',
            LetterPair('E', 'F'): 'Elefante',
          }),
        ),
      );

      expect(text, contains('(2)'));
      expect(text, contains('non si potranno ripristinare'));
    });

    test('il testo per le preferenze avvisa che non si ripristinano', () {
      final text = AppStrings.dataConfirmBody(
        PreferencesPackage(
          UserPreferences(
            method: Method.oldPochmann,
            scheme: LetterScheme.speffz,
            orientation: Orientation.standard,
          ),
        ),
      );

      expect(text, contains('Le preferenze'));
      expect(text, contains('non si potranno ripristinare'));
    });

    test('il testo per le setup moves avvisa che non si ripristinano', () {
      final text = AppStrings.dataConfirmBody(
        SetupMovesPackage(setupMovesDataOf()),
      );

      expect(text, contains('Le setup moves'));
      expect(text, contains('non si potranno ripristinare'));
    });
  });

  group('AppStrings: niente da esportare', () {
    test('per le solve nomina le solve', () {
      expect(
        AppStrings.dataNothingToExport(DataCategory.solves),
        'Nessuna solve salvata da esportare.',
      );
    });

    test('per le associazioni nomina le associazioni', () {
      expect(
        AppStrings.dataNothingToExport(DataCategory.associations),
        'Nessuna associazione compilata da esportare.',
      );
    });

    test('per le preferenze e le setup moves è generico', () {
      expect(
        AppStrings.dataNothingToExport(DataCategory.preferences),
        'Niente da esportare.',
      );
      expect(
        AppStrings.dataNothingToExport(DataCategory.setupMoves),
        'Niente da esportare.',
      );
    });
  });

  group('AppStrings: importazione riuscita', () {
    final cases = <(ImportSummary, String)>[
      (_summary(DataCategory.solves, 0), 'Nessuna solve importata.'),
      (_summary(DataCategory.solves, 1), '1 solve importata.'),
      (_summary(DataCategory.solves, 5), '5 solve importate.'),
      (
        _summary(DataCategory.solves, 3, 1),
        '3 solve importate (1 già presente).',
      ),
      (
        _summary(DataCategory.solves, 1, 2),
        '1 solve importata (2 già presenti).',
      ),
      (
        _summary(DataCategory.solves, 0, 4),
        'Nessuna solve importata (4 già presenti).',
      ),
      (_summary(DataCategory.associations, 0), '0 associazioni importate.'),
      (_summary(DataCategory.associations, 1), '1 associazione importata.'),
      (_summary(DataCategory.associations, 24), '24 associazioni importate.'),
      (_summary(DataCategory.preferences, 1), 'Preferenze importate.'),
      (
        _summary(DataCategory.setupMoves, 1),
        'Setup moves e algoritmi importati.',
      ),
    ];

    for (final (summary, expected) in cases) {
      final name = '${summary.category.key} ${summary.count}';
      test('$name (${summary.duplicates} doppioni)', () {
        expect(AppStrings.dataImported(summary), expected);
      });
    }
  });

  group('AppStrings: esito di esportazione e importazione', () {
    test('file salvato', () {
      expect(
        AppStrings.dataNotice(_notice(DataTransferNoticeKind.exported)),
        'File salvato.',
      );
    });

    test('niente da esportare dice cosa manca', () {
      expect(
        AppStrings.dataNotice(_notice(DataTransferNoticeKind.nothingToExport)),
        AppStrings.dataNothingToExport(DataCategory.solves),
      );
    });

    test('esportazione non riuscita', () {
      expect(
        AppStrings.dataNotice(_notice(DataTransferNoticeKind.exportFailed)),
        AppStrings.dataExportFailed,
      );
    });

    test('importazione riuscita dice il riepilogo', () {
      expect(
        AppStrings.dataNotice(
          _notice(
            DataTransferNoticeKind.imported,
            summary: _summary(DataCategory.solves, 2),
          ),
        ),
        '2 solve importate.',
      );
    });

    test('importazione riuscita senza riepilogo è generica', () {
      expect(
        AppStrings.dataNotice(_notice(DataTransferNoticeKind.imported)),
        AppStrings.dataImportedGeneric,
      );
    });

    test('file non valido con il motivo', () {
      expect(
        AppStrings.dataNotice(
          _notice(
            DataTransferNoticeKind.invalidFile,
            detail: 'Versione del file non supportata: 2',
          ),
        ),
        'File non valido: Versione del file non supportata: 2',
      );
    });

    test('file non valido senza motivo', () {
      expect(
        AppStrings.dataNotice(_notice(DataTransferNoticeKind.invalidFile)),
        'File non valido.',
      );
    });

    test('file non valido con motivo vuoto', () {
      expect(
        AppStrings.dataNotice(
          _notice(DataTransferNoticeKind.invalidFile, detail: ''),
        ),
        'File non valido.',
      );
    });

    test('file non leggibile', () {
      expect(
        AppStrings.dataNotice(_notice(DataTransferNoticeKind.unreadableFile)),
        AppStrings.dataUnreadableFile,
      );
    });

    test('importazione non riuscita dice che i dati non sono cambiati', () {
      final text = AppStrings.dataNotice(
        _notice(DataTransferNoticeKind.importFailed),
      );

      expect(text, AppStrings.dataImportFailed);
      expect(text, contains('non sono cambiati'));
    });
  });
}
