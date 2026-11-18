import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

void main() {
  group('AppStrings: parti dei blocchi', () {
    test('ogni parte ha il suo nome', () {
      expect(AppStrings.reviewPart(BlockPart.setup), 'Setup');
      expect(AppStrings.reviewPart(BlockPart.algorithm), 'Algoritmo');
      expect(AppStrings.reviewPart(BlockPart.undo), 'Undo setup');
    });

    test('i nomi delle parti sono tutti diversi', () {
      final names = [
        for (final part in BlockPart.values) AppStrings.reviewPart(part),
      ];

      expect(names.toSet(), hasLength(BlockPart.values.length));
    });
  });

  group('AppStrings: copia negli appunti', () {
    test('le descrizioni delle icone e dei pulsanti ci sono tutte', () {
      const texts = [
        AppStrings.reviewScrambleTitle,
        AppStrings.reviewCopyScramble,
        AppStrings.reviewCopyMoves,
        AppStrings.reviewCopySection,
        AppStrings.reviewCopyAll,
        AppStrings.reviewCopied,
      ];

      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test('il pulsante della solve intera ha il testo chiesto', () {
      expect(AppStrings.reviewCopyAll, 'Copia intera solve');
    });

    test('una riga del testo copiato ha etichetta e valore', () {
      expect(
        AppStrings.reviewShareLine(AppStrings.reviewScrambleTitle, "R U' F2"),
        "Scramble: R U' F2",
      );
    });

    test('le etichette del testo copiato ci sono tutte', () {
      const labels = [
        AppStrings.reviewShareOrientation,
        AppStrings.reviewShareOutcome,
        AppStrings.reviewShareTimes,
        AppStrings.reviewShareMoves,
      ];

      expect(labels, everyElement(isNotEmpty));
      expect(labels.toSet(), hasLength(labels.length));
    });
  });

  group('AppStrings: eliminazione', () {
    test("i testi della conferma e dell'esito ci sono tutti", () {
      const texts = [
        AppStrings.deleteAttempt,
        AppStrings.deleteAttemptButton,
        AppStrings.deleteConfirmTitle,
        AppStrings.deleteConfirmBody,
        AppStrings.deleteConfirm,
        AppStrings.deleteCancel,
        AppStrings.deleteDone,
        AppStrings.deleteFailed,
      ];

      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test('conferma e annulla sono due scelte diverse', () {
      expect(AppStrings.deleteConfirm, isNot(AppStrings.deleteCancel));
    });
  });
}
