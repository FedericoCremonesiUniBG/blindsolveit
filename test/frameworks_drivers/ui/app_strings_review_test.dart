import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

/// Un punto d'errore con il tipo di blocco [kind] e i dati dati.
ErrorPoint _point(
  BlockKind? kind, {
  int firstMove = 0,
  int endMove = 3,
  int? letterIndex,
  ParityFault? parityFault,
  List<String> expected = const [],
  List<String> observed = const [],
}) => ErrorPoint(
  kind: kind,
  firstMove: firstMove,
  endMove: endMove,
  letterIndex: letterIndex,
  parityFault: parityFault,
  expected: expected,
  observed: observed,
);

void main() {
  final dash = String.fromCharCode(0x2014);

  group('AppStrings: esito', () {
    test('ogni esito ha la sua scritta', () {
      expect(AppStrings.outcomeLabel(Outcome.success), 'Successo');
      expect(AppStrings.outcomeLabel(Outcome.plusTwo), '+2');
      expect(AppStrings.outcomeLabel(Outcome.dnf), 'DNF');
    });
  });

  group('AppStrings: riproduzione', () {
    test('la posizione dice a che mossa si è e quante sono', () {
      expect(AppStrings.reviewPosition(3, 24), 'Mossa 3 di 24');
      expect(AppStrings.reviewPosition(0, 4), 'Mossa 0 di 4');
    });

    test('le velocità si scrivono con la virgola e la x', () {
      expect(AppStrings.reviewSpeed(0.5), '0,5x');
      expect(AppStrings.reviewSpeed(1), '1x');
      expect(AppStrings.reviewSpeed(2.0), '2x');
      expect(AppStrings.reviewSpeed(4), '4x');
    });

    test('le due scritte del pulsante di riproduzione sono diverse', () {
      expect(AppStrings.reviewPlay, isNot(AppStrings.reviewPause));
    });
  });

  group('AppStrings: blocchi', () {
    test("spigoli e angoli dicono la lettera, se c'è", () {
      expect(AppStrings.reviewBlockEdge('B'), 'Spigoli: B');
      expect(AppStrings.reviewBlockCorner('C'), 'Angoli: C');
      expect(AppStrings.reviewBlockEdge(null), 'Spigoli');
      expect(AppStrings.reviewBlockCorner(null), 'Angoli');
    });

    test('la variante si conta da 1', () {
      expect(AppStrings.reviewBlockVariant(0), 'variante 1');
      expect(AppStrings.reviewBlockVariant(1), 'variante 2');
    });

    test('i tempi del blocco dicono quando comincia e quanto dura', () {
      expect(AppStrings.reviewBlockTiming('1.2', '3.4'), 'Da 1.2, dura 3.4');
    });
  });

  group('AppStrings: lettere', () {
    test('ogni tipo di confronto ha il suo testo', () {
      expect(
        AppStrings.reviewLetter(LetterEditKind.match, 'A', 'A'),
        'A: giusta',
      );
      expect(
        AppStrings.reviewLetter(LetterEditKind.substitution, 'B', 'D'),
        'Attesa B, eseguita D',
      );
      expect(
        AppStrings.reviewLetter(LetterEditKind.unrecognized, 'F', null),
        'Attesa F, blocco non riconosciuto',
      );
      expect(
        AppStrings.reviewLetter(LetterEditKind.missing, 'C', null),
        'Attesa C, non eseguita',
      );
      expect(
        AppStrings.reviewLetter(LetterEditKind.extra, null, 'E'),
        'Eseguita E, non prevista',
      );
    });

    test('la parità dice se serviva e quante volte è stata eseguita', () {
      String parity(bool expected, int performed) =>
          AppStrings.reviewParityStatus(
            expected: expected,
            performed: performed,
          );

      expect(parity(true, 1), 'Serviva ed è stata eseguita.');
      expect(parity(true, 0), 'Serviva e non è stata eseguita.');
      expect(parity(false, 0), 'Non serviva e non è stata eseguita.');
      expect(parity(false, 1), 'Non serviva ed è stata eseguita.');
      expect(parity(true, 3), 'Serviva ed è stata eseguita 3 volte.');
    });

    test('il blocco delle lettere ha il titolo con la parità', () {
      expect(AppStrings.reviewLettersTitle, 'Lettere e parità');
      expect(AppStrings.reviewLettersEdges, 'Spigoli');
      expect(AppStrings.reviewLettersParity, 'Parità');
      expect(AppStrings.reviewLettersCorners, 'Angoli');
    });
  });

  group('AppStrings: cause', () {
    test('ogni causa ha un nome e una spiegazione', () {
      final names = [
        for (final cause in ErrorCause.values) AppStrings.reviewCause(cause),
      ];
      final hints = [
        for (final cause in ErrorCause.values)
          AppStrings.reviewCauseHint(cause),
      ];

      expect(names, everyElement(isNotEmpty));
      expect(hints, everyElement(isNotEmpty));
      expect(names.toSet(), hasLength(ErrorCause.values.length));
      expect(hints.toSet(), hasLength(ErrorCause.values.length));
    });

    test('i nomi sono quelli delle sette cause', () {
      expect(AppStrings.reviewCause(ErrorCause.memo), 'Memorizzazione');
      expect(AppStrings.reviewCause(ErrorCause.recall), 'Richiamo');
      expect(AppStrings.reviewCause(ErrorCause.parityError), 'Parità');
      expect(ErrorCause.values, hasLength(7));
    });
  });

  group("AppStrings: punti d'errore", () {
    test('un tratto senza tipo si dice non riconosciuto', () {
      expect(
        AppStrings.reviewPoint(_point(null)),
        'Tratto di mosse non riconosciuto',
      );
    });

    test('la parità dice come si è sbagliato', () {
      String parity(ParityFault fault) =>
          AppStrings.reviewPoint(_point(BlockKind.parity, parityFault: fault));

      expect(parity(ParityFault.forgotten), 'Algoritmo di parità non eseguito');
      expect(
        parity(ParityFault.unneeded),
        'Algoritmo di parità eseguito senza che servisse',
      );
      expect(
        parity(ParityFault.misplaced),
        'Algoritmo di parità eseguito nel posto sbagliato',
      );
    });

    test('un punto di spigoli o angoli dice il posto della lettera', () {
      expect(
        AppStrings.reviewPoint(_point(BlockKind.edge, letterIndex: 0)),
        'Spigoli, lettera 1',
      );
      expect(
        AppStrings.reviewPoint(_point(BlockKind.corner, letterIndex: 4)),
        'Angoli, lettera 5',
      );
    });

    test('senza il posto della lettera dice solo il tipo', () {
      expect(AppStrings.reviewPoint(_point(BlockKind.edge)), 'Spigoli');
      expect(AppStrings.reviewPoint(_point(BlockKind.corner)), 'Angoli');
    });

    test('dice che cosa era atteso e che cosa è stato eseguito', () {
      final point = _point(
        BlockKind.edge,
        letterIndex: 2,
        expected: ['B'],
        observed: ['D'],
      );

      expect(
        AppStrings.reviewPoint(point),
        'Spigoli, lettera 3 (attesa B, eseguita D)',
      );
    });

    test('con più lettere le separa con uno spazio', () {
      final point = _point(
        BlockKind.corner,
        expected: ['B', 'C'],
        observed: ['D'],
      );

      expect(AppStrings.reviewPoint(point), 'Angoli (attesa B C, eseguita D)');
    });

    test('con la sola lettera attesa dice solo quella', () {
      final point = _point(BlockKind.edge, expected: ['B']);

      expect(AppStrings.reviewPoint(point), 'Spigoli (attesa B)');
    });

    test('le mosse si contano da 1', () {
      expect(AppStrings.reviewMoveRange(3, 4), 'mossa 4');
      expect(AppStrings.reviewMoveRange(3, 9), 'mosse 4-9');
      expect(AppStrings.reviewMoveRange(0, 2), 'mosse 1-2');
    });

    test("l'intestazione di un errore ha il numero, il punto e le mosse", () {
      final point = _point(
        BlockKind.edge,
        firstMove: 179,
        endMove: 198,
        letterIndex: 12,
        expected: ['J'],
        observed: ['P'],
      );

      expect(
        AppStrings.reviewErrorHeading(3, point),
        'Errore 3: Spigoli, lettera 13 (attesa J, eseguita P), mosse 180-198',
      );
    });

    test("con una sola mossa l'intestazione dice mossa", () {
      final point = _point(
        BlockKind.edge,
        firstMove: 8,
        endMove: 9,
        expected: ['B'],
        observed: ['D'],
      );

      expect(
        AppStrings.reviewErrorHeading(1, point),
        'Errore 1: Spigoli (attesa B, eseguita D), mossa 9',
      );
    });

    test("un errore senza mosse non ha le mosse nell'intestazione", () {
      final point = _point(
        BlockKind.parity,
        firstMove: 8,
        endMove: 8,
        parityFault: ParityFault.forgotten,
      );

      expect(
        AppStrings.reviewErrorHeading(2, point),
        'Errore 2: Algoritmo di parità non eseguito',
      );
    });

    test('un tratto non riconosciuto ha le sue mosse', () {
      final point = _point(null, firstMove: 0, endMove: 4);

      expect(
        AppStrings.reviewErrorHeading(1, point),
        'Errore 1: Tratto di mosse non riconosciuto, mosse 1-4',
      );
    });

    test('le mosse eseguite di un errore si scrivono con il loro nome', () {
      expect(AppStrings.reviewErrorMoves("R U'"), "Mosse eseguite: R U'");
    });
  });

  group('AppStrings: +2', () {
    test('una mossa in più e più mosse in più', () {
      expect(AppStrings.reviewPlusTwoExtra(1), contains('ultima mossa'));
      expect(
        AppStrings.reviewPlusTwoExtra(2),
        contains('risolto 2 mosse prima della fine'),
      );
    });

    test("la mossa che manca si scrive come la scrive l'utente", () {
      expect(
        AppStrings.reviewPlusTwoMissing("U'"),
        contains("eseguendo U' dopo"),
      );
    });
  });

  group('AppStrings: revisione', () {
    test('nessun testo della revisione ha il trattino lungo', () {
      final texts = <String>[
        AppStrings.reviewTitle,
        AppStrings.reviewNotFound,
        AppStrings.reviewUnavailable,
        AppStrings.reviewSavedAt('17/11/2026 20:16'),
        AppStrings.reviewReplayTitle,
        AppStrings.reviewNoMoves,
        AppStrings.reviewRestart,
        AppStrings.reviewMovesHint,
        AppStrings.reviewLettersAllRight,
        AppStrings.reviewSuccessNoErrors,
        AppStrings.reviewPlusTwoExtra(1),
        AppStrings.reviewPlusTwoExtra(2),
        AppStrings.reviewPlusTwoMissing('R'),
        AppStrings.reviewHypothesesHint,
        AppStrings.reviewUnexplained,
        for (final cause in ErrorCause.values) ...[
          AppStrings.reviewCause(cause),
          AppStrings.reviewCauseHint(cause),
        ],
        for (final fault in ParityFault.values)
          AppStrings.reviewPoint(_point(BlockKind.parity, parityFault: fault)),
        AppStrings.reviewErrorHeading(
          1,
          _point(BlockKind.edge, expected: ['A'], observed: ['B']),
        ),
        AppStrings.reviewErrorMoves('R U'),
      ];

      for (final text in texts) {
        expect(text, isNot(contains(dash)), reason: text);
      }
    });

    test('il titolo e la data si compongono', () {
      expect(AppStrings.reviewTitle, 'Revisione della solve');
      expect(
        AppStrings.reviewSavedAt('17/11/2026 20:16'),
        'Salvata il 17/11/2026 20:16',
      );
    });
  });
}
