import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

void main() {
  final dash = String.fromCharCode(0x2014);

  group('AppStrings: storico', () {
    test('il titolo di una voce ha esito e tempo ufficiale', () {
      expect(
        AppStrings.historyTitle(Outcome.success, '1:02.345'),
        'Successo, 1:02.345',
      );
      expect(AppStrings.historyTitle(Outcome.plusTwo, '45.100'), '+2, 45.100');
    });

    test('un DNF non ha il tempo ufficiale', () {
      expect(AppStrings.historyTitle(Outcome.dnf, null), 'DNF');
    });

    test('i tempi sono memo, esecuzione e totale', () {
      expect(
        AppStrings.historyTimes('12.300', '34.500', '46.800'),
        'Memo 12.300, esecuzione 34.500, totale 46.800',
      );
    });

    test("una causa scelta dall'utente ha il nome della causa", () {
      for (final cause in ErrorCause.values) {
        expect(
          AppStrings.historyCauses({cause}),
          'Causa: ${AppStrings.reviewCause(cause)}',
        );
      }
      expect(AppStrings.historyCauses({ErrorCause.recall}), 'Causa: Richiamo');
    });

    test('più cause hanno i nomi separati da una virgola', () {
      expect(
        AppStrings.historyCauses({ErrorCause.recall, ErrorCause.memo}),
        'Cause: ${AppStrings.reviewCause(ErrorCause.memo)}, '
        '${AppStrings.reviewCause(ErrorCause.recall)}',
      );
      expect(
        AppStrings.historyCauses(ErrorCause.values.toSet()),
        startsWith('Cause: '),
      );
    });

    test("i nomi seguono l'ordine delle cause, non quello di scelta", () {
      expect(
        AppStrings.historyCauses({
          ErrorCause.wrongSetup,
          ErrorCause.memo,
          ErrorCause.recall,
        }),
        AppStrings.historyCauses({
          ErrorCause.memo,
          ErrorCause.recall,
          ErrorCause.wrongSetup,
        }),
      );
    });

    test('le cause di tutte le voci con una causa sola sono diverse', () {
      final texts = {
        for (final cause in ErrorCause.values)
          AppStrings.historyCauses({cause}),
      };

      expect(texts, hasLength(ErrorCause.values.length));
    });
  });

  group('AppStrings: nota e pulsante', () {
    test('il pulsante del risultato dice rivedi la solve', () {
      expect(AppStrings.attemptReview, 'Rivedi la solve');
    });

    test('i testi della nota sono tutti scritti e diversi', () {
      final texts = [
        AppStrings.reviewNoteTitle,
        AppStrings.reviewNoteLabel,
        AppStrings.reviewNoteHint,
        AppStrings.reviewNoteCauseLabel,
        AppStrings.reviewNoteCausesHint,
        AppStrings.reviewNoteSave,
        AppStrings.reviewNoteSaved,
        AppStrings.reviewNoteNotSaved,
      ];

      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test('salvata e non salvata si distinguono', () {
      expect(AppStrings.reviewNoteSaved, 'Nota salvata.');
      expect(AppStrings.reviewNoteNotSaved, contains('non salvata'));
    });
  });

  group('AppStrings: testi dello storico', () {
    test('nessun testo ha il trattino lungo', () {
      final texts = <String>[
        AppStrings.attemptReview,
        AppStrings.historyEmpty,
        AppStrings.historyUnavailable,
        AppStrings.historyHasNote,
        AppStrings.historyTimes('1', '2', '3'),
        for (final outcome in Outcome.values)
          AppStrings.historyTitle(outcome, '1.000'),
        for (final cause in ErrorCause.values)
          AppStrings.historyCauses({cause}),
        AppStrings.historyCauses(ErrorCause.values.toSet()),
        AppStrings.reviewNoteTitle,
        AppStrings.reviewNoteLabel,
        AppStrings.reviewNoteHint,
        AppStrings.reviewNoteCauseLabel,
        AppStrings.reviewNoteCausesHint,
        AppStrings.reviewNoteSave,
        AppStrings.reviewNoteSaved,
        AppStrings.reviewNoteNotSaved,
      ];

      for (final text in texts) {
        expect(text, isNot(contains(dash)), reason: text);
      }
    });

    test('lo storico vuoto e non leggibile dicono cose diverse', () {
      expect(AppStrings.historyEmpty, isNot(AppStrings.historyUnavailable));
      expect(AppStrings.historyEmpty, contains('Nessuna solve'));
    });
  });
}
