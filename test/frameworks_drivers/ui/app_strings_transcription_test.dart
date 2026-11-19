import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';

void main() {
  group('AppStrings: trascrizione delle mosse', () {
    const texts = [
      AppStrings.transcriptionIdleHint,
      AppStrings.transcriptionOrientationLabel,
      AppStrings.transcriptionStart,
      AppStrings.transcriptionCubeNotConnected,
      AppStrings.transcriptionRecording,
      AppStrings.transcriptionWaiting,
      AppStrings.transcriptionFinish,
      AppStrings.transcriptionFinished,
      AppStrings.transcriptionEmpty,
      AppStrings.transcriptionCopy,
      AppStrings.transcriptionStopped,
      AppStrings.transcriptionRewriteHint,
      AppStrings.transcriptionKeyboardLabel,
      AppStrings.transcriptionRewrite,
      AppStrings.transcriptionRewriteAccepted,
      AppStrings.transcriptionRewriteNotEquivalent,
      AppStrings.transcriptionRewriteInvalid,
      AppStrings.transcriptionNew,
    ];

    test('i testi ci sono tutti e sono diversi', () {
      expect(texts, everyElement(isNotEmpty));
      expect(texts.toSet(), hasLength(texts.length));
    });

    test("i pulsanti e le istruzioni sono all'infinito", () {
      expect(AppStrings.transcriptionStart, startsWith('Iniziare'));
      expect(AppStrings.transcriptionFinish, startsWith('Finire'));
      expect(AppStrings.transcriptionCopy, startsWith('Copiare'));
      expect(AppStrings.transcriptionRewrite, startsWith('Applicare'));
      expect(AppStrings.transcriptionIdleHint, startsWith('Scegliere'));
      expect(AppStrings.transcriptionWaiting, startsWith('Eseguire'));
      expect(AppStrings.transcriptionCubeNotConnected, contains('connettere'));
      expect(AppStrings.transcriptionRewriteHint, contains('cambiare'));
    });

    test('i testi non hanno il trattino lungo né la barra verticale', () {
      final dash = String.fromCharCode(0x2014);

      for (final text in texts) {
        expect(text, isNot(contains(dash)));
        expect(text, isNot(contains('|')));
      }
    });

    test('il titolo della sezione è quello del piano', () {
      expect(AppStrings.sectionTranscription, 'Trascrizione delle mosse');
      expect(AppStrings.sectionTranscriptionHint, isNotEmpty);
    });
  });

  group('AppStrings: conteggio delle mosse', () {
    test('al singolare dice mossa', () {
      expect(AppStrings.transcriptionMoveCount(1), '1 mossa');
    });

    test('a zero e al plurale dice mosse', () {
      expect(AppStrings.transcriptionMoveCount(0), '0 mosse');
      expect(AppStrings.transcriptionMoveCount(2), '2 mosse');
      expect(AppStrings.transcriptionMoveCount(14), '14 mosse');
    });
  });

  group('AppStrings: esito della riscrittura', () {
    test('ogni esito della riscrittura ha il suo testo', () {
      expect(
        AppStrings.transcriptionRewriteResult(RewriteResult.accepted),
        AppStrings.transcriptionRewriteAccepted,
      );
      expect(
        AppStrings.transcriptionRewriteResult(RewriteResult.notEquivalent),
        AppStrings.transcriptionRewriteNotEquivalent,
      );
      expect(
        AppStrings.transcriptionRewriteResult(RewriteResult.invalidNotation),
        AppStrings.transcriptionRewriteInvalid,
      );
    });

    test('la riscrittura rifiutata dice che la trascrizione non cambia', () {
      expect(AppStrings.transcriptionRewriteNotEquivalent, contains('non'));
      expect(AppStrings.transcriptionRewriteInvalid, contains('non'));
    });

    test("a trascrizione non finita non c'è niente da dire", () {
      expect(
        AppStrings.transcriptionRewriteResult(RewriteResult.notFinished),
        isNull,
      );
    });
  });
}
