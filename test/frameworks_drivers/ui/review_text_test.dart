import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_text.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// Le otto mosse di prova: `U R U' R' F D L B'`.
const _notations = ['U', 'R', "U'", "R'", 'F', 'D', 'L', "B'"];

List<ReviewMove> _moves() => [
  for (var index = 0; index < _notations.length; index++)
    ReviewMove(
      index: index,
      notation: _notations[index],
      elapsed: Duration(milliseconds: 100 * index),
    ),
];

ReviewBlockPart _part(BlockPart part, int firstMove, int endMove) =>
    ReviewBlockPart(part: part, firstMove: firstMove, endMove: endMove);

/// Spigoli B con setup, algoritmo e undo (mosse 0-4), parità con la seconda
/// variante (mossa 5) e un tratto non riconosciuto (mosse 6 e 7).
final _edge = ReviewBlock(
  index: 0,
  kind: BlockKind.edge,
  letter: 'B',
  firstMove: 0,
  endMove: 5,
  start: Duration.zero,
  duration: const Duration(seconds: 1),
  parts: [
    _part(BlockPart.setup, 0, 1),
    _part(BlockPart.algorithm, 1, 4),
    _part(BlockPart.undo, 4, 5),
  ],
);

final _parity = ReviewBlock(
  index: 1,
  kind: BlockKind.parity,
  variant: 1,
  firstMove: 5,
  endMove: 6,
  start: const Duration(seconds: 1),
  duration: const Duration(seconds: 1),
  parts: [_part(BlockPart.algorithm, 5, 6)],
);

const _unrecognized = ReviewBlock(
  index: 2,
  kind: null,
  firstMove: 6,
  endMove: 8,
  start: Duration(seconds: 2),
  duration: Duration(seconds: 1),
);

ReviewLetters _letters({bool parityExpected = true, int parityPerformed = 1}) {
  return ReviewLetters(
    edges: const [
      ReviewLetter(kind: LetterEditKind.match, expected: 'B', observed: 'B'),
      ReviewLetter(
        kind: LetterEditKind.substitution,
        expected: 'C',
        observed: 'D',
      ),
    ],
    corners: const [
      ReviewLetter(kind: LetterEditKind.unrecognized, expected: 'F'),
    ],
    parityExpected: parityExpected,
    parityPerformed: parityPerformed,
  );
}

const _success = AttemptResult(
  outcome: Outcome.success,
  memoTime: Duration(seconds: 1),
  executionTime: Duration(seconds: 12),
  totalTime: Duration(seconds: 13),
);

SolveReviewState _review({
  AttemptResult result = _success,
  String scramble = "R U' F2",
  Orientation orientation = Orientation.standard,
  List<ReviewMove>? moves,
  List<ReviewBlock>? blocks,
  ReviewLetters? letters,
}) => SolveReviewState(
  id: 1,
  savedAt: DateTime.utc(2026, 11, 12),
  result: result,
  moves: moves ?? _moves(),
  blocks: blocks ?? [_edge, _parity, _unrecognized],
  letters: letters,
  scramble: scramble,
  orientation: orientation,
);

void main() {
  group('reviewBlockTitle', () {
    ReviewBlock block(
      BlockKind? kind, {
      String? letter,
      int variant = 0,
      bool isShortcut = false,
    }) => ReviewBlock(
      index: 0,
      kind: kind,
      letter: letter,
      variant: variant,
      isShortcut: isShortcut,
      firstMove: 0,
      endMove: 1,
      start: Duration.zero,
      duration: Duration.zero,
    );

    test('gli spigoli e gli angoli hanno la lettera', () {
      expect(
        reviewBlockTitle(block(BlockKind.edge, letter: 'B')),
        'Spigoli: B',
      );
      expect(
        reviewBlockTitle(block(BlockKind.corner, letter: 'C')),
        'Angoli: C',
      );
    });

    test('una scorciatoia lo dice', () {
      final shortcut = block(BlockKind.corner, letter: 'C', isShortcut: true);

      expect(reviewBlockTitle(shortcut), 'Angoli: C (scorciatoia)');
    });

    test('la parità ha la variante, contata da 1', () {
      expect(reviewBlockTitle(block(BlockKind.parity)), 'Parità (variante 1)');
      expect(
        reviewBlockTitle(block(BlockKind.parity, variant: 2)),
        'Parità (variante 3)',
      );
    });

    test('un tratto non riconosciuto ha il suo nome', () {
      expect(reviewBlockTitle(block(null)), 'Mosse non riconosciute');
    });

    test('senza lettera il nome è quello del tipo', () {
      expect(reviewBlockTitle(block(BlockKind.edge)), 'Spigoli');
    });
  });

  group('reviewMovesText', () {
    test('mette le mosse eseguite in fila', () {
      expect(reviewMovesText(_review()), "U R U' R' F D L B'");
    });

    test('senza mosse è vuoto', () {
      expect(reviewMovesText(_review(moves: const [])), isEmpty);
    });
  });

  group('reviewBlockText', () {
    test('un blocco riconosciuto ha una riga per parte', () {
      expect(
        reviewBlockText(_review(), _edge),
        "Spigoli: B\nSetup: U\nAlgoritmo: R U' R'\nUndo setup: F",
      );
    });

    test('una parte senza mosse non compare', () {
      final block = ReviewBlock(
        index: 0,
        kind: BlockKind.edge,
        letter: 'A',
        isShortcut: true,
        firstMove: 0,
        endMove: 3,
        start: Duration.zero,
        duration: Duration.zero,
        parts: [_part(BlockPart.algorithm, 0, 2), _part(BlockPart.undo, 2, 3)],
      );

      expect(
        reviewBlockText(_review(), block),
        "Spigoli: A (scorciatoia)\nAlgoritmo: U R\nUndo setup: U'",
      );
    });

    test('la parità ha la sua variante e le sue mosse', () {
      expect(
        reviewBlockText(_review(), _parity),
        'Parità (variante 2)\nAlgoritmo: D',
      );
    });

    test('un tratto non riconosciuto è una riga sola', () {
      expect(
        reviewBlockText(_review(), _unrecognized),
        "Mosse non riconosciute\nL B'",
      );
    });

    test('un blocco senza la divisione è una riga sola', () {
      const block = ReviewBlock(
        index: 0,
        kind: BlockKind.corner,
        letter: 'C',
        firstMove: 2,
        endMove: 5,
        start: Duration.zero,
        duration: Duration.zero,
      );

      expect(reviewBlockText(_review(), block), "Angoli: C\nU' R' F");
    });
  });

  group('mezzi giri', () {
    List<ReviewMove> movesOf(List<String> notations) => [
      for (var index = 0; index < notations.length; index++)
        ReviewMove(
          index: index,
          notation: notations[index],
          elapsed: Duration(milliseconds: 100 * index),
        ),
    ];

    test('le mosse eseguite scrivono due quarti uguali come mezzo giro', () {
      final review = _review(
        moves: movesOf(["L'", "L'", 'R', 'U']),
        blocks: const [],
      );

      expect(reviewMovesText(review), 'L2 R U');
    });

    test('due quarti che si annullano restano come sono', () {
      final review = _review(
        moves: movesOf(['R', "R'", 'U', 'F']),
        blocks: const [],
      );

      expect(reviewMovesText(review), "R R' U F");
    });

    test('tre quarti uguali sono un mezzo giro e un quarto', () {
      final review = _review(moves: movesOf(['R', 'R', 'R']), blocks: const []);

      expect(reviewMovesText(review), 'R2 R');
    });

    test('un blocco ha i mezzi giri nelle sue parti', () {
      final block = ReviewBlock(
        index: 0,
        kind: BlockKind.edge,
        letter: 'K',
        firstMove: 0,
        endMove: 5,
        start: Duration.zero,
        duration: Duration.zero,
        parts: [
          _part(BlockPart.setup, 0, 2),
          _part(BlockPart.algorithm, 2, 3),
          _part(BlockPart.undo, 3, 5),
        ],
      );
      final review = _review(
        moves: movesOf(["L'", "L'", 'R', "L'", "L'"]),
        blocks: [block],
      );

      expect(
        reviewBlockText(review, block),
        'Spigoli: K\nSetup: L2\nAlgoritmo: R\nUndo setup: L2',
      );
    });

    test('un tratto non riconosciuto ha i mezzi giri', () {
      const block = ReviewBlock(
        index: 0,
        kind: null,
        firstMove: 0,
        endMove: 3,
        start: Duration.zero,
        duration: Duration.zero,
      );
      final review = _review(
        moves: movesOf(['U', 'U', 'F']),
        blocks: const [block],
      );

      expect(reviewBlockText(review, block), 'Mosse non riconosciute\nU2 F');
    });

    test('la solve intera ha i mezzi giri nelle mosse eseguite', () {
      final review = _review(
        moves: movesOf(["B'", "B'", 'R']),
        blocks: const [],
      );

      expect(reviewSolveText(review), contains('Mosse eseguite: B2 R'));
    });

    test('un mezzo giro a cavallo di due parti resta due mosse', () {
      final block = ReviewBlock(
        index: 0,
        kind: BlockKind.edge,
        letter: 'K',
        firstMove: 0,
        endMove: 3,
        start: Duration.zero,
        duration: Duration.zero,
        parts: [_part(BlockPart.setup, 0, 1), _part(BlockPart.algorithm, 1, 3)],
      );
      final review = _review(moves: movesOf(['L', 'L', 'R']), blocks: [block]);

      expect(
        reviewBlockText(review, block),
        'Spigoli: K\nSetup: L\nAlgoritmo: L R',
      );
    });
  });

  group('reviewLetterSectionText', () {
    test('ha il titolo e una riga per lettera', () {
      expect(
        reviewLetterSectionText('Spigoli', _letters().edges),
        'Spigoli\nB: giusta\nAttesa C, eseguita D',
      );
    });

    test('senza lettere lo dice', () {
      expect(
        reviewLetterSectionText('Angoli', const []),
        'Angoli\nNessuna lettera',
      );
    });
  });

  group('reviewParityText', () {
    test('ha il titolo e come è andata', () {
      expect(
        reviewParityText(_letters(parityPerformed: 0)),
        'Parità\nServiva e non è stata eseguita.',
      );
      expect(
        reviewParityText(_letters(parityExpected: false, parityPerformed: 2)),
        'Parità\nNon serviva ed è stata eseguita 2 volte.',
      );
    });
  });

  group('reviewLettersText', () {
    test('ha spigoli, parità e angoli, ognuno con il suo titolo', () {
      expect(
        reviewLettersText(_letters()),
        [
          'Lettere e parità',
          'Spigoli\nB: giusta\nAttesa C, eseguita D',
          'Parità\nServiva ed è stata eseguita.',
          'Angoli\nAttesa F, blocco non riconosciuto',
        ].join('\n\n'),
      );
    });
  });

  group('reviewSolveText', () {
    test('mette prima la testata, poi i blocchi, poi le lettere', () {
      final text = reviewSolveText(_review(letters: _letters()));

      expect(
        text,
        [
          [
            "Scramble: R U' F2",
            'Orientamento: Bianco in alto, verde davanti',
            'Esito: Successo, 13.000',
            'Tempi: Memo 1.000, esecuzione 12.000, totale 13.000',
            "Mosse eseguite: U R U' R' F D L B'",
          ].join('\n'),
          "Spigoli: B\nSetup: U\nAlgoritmo: R U' R'\nUndo setup: F",
          'Parità (variante 2)\nAlgoritmo: D',
          "Mosse non riconosciute\nL B'",
          reviewLettersText(_letters()),
        ].join('\n\n'),
      );
    });

    test('un +2 ha il tempo ufficiale con i due secondi', () {
      const plusTwo = AttemptResult(
        outcome: Outcome.plusTwo,
        memoTime: Duration(seconds: 1),
        executionTime: Duration(seconds: 12),
        totalTime: Duration(seconds: 13),
      );

      final text = reviewSolveText(_review(result: plusTwo));

      expect(text, contains('Esito: +2, 15.000'));
    });

    test('un DNF non ha il tempo ufficiale', () {
      const dnf = AttemptResult(
        outcome: Outcome.dnf,
        memoTime: Duration(seconds: 1),
        executionTime: Duration(seconds: 12),
        totalTime: Duration(seconds: 13),
      );

      final text = reviewSolveText(_review(result: dnf));

      expect(text, contains('Esito: DNF\n'));
    });

    test("l'orientamento è quello della solve", () {
      final orientation = Orientation.all.firstWhere(
        (candidate) => candidate != Orientation.standard,
      );

      final text = reviewSolveText(_review(orientation: orientation));

      expect(
        text,
        contains('Orientamento: ${orientationLabel(orientation)}\n'),
      );
      expect(text, isNot(contains('Bianco in alto, verde davanti')));
    });

    test('senza scramble la riga manca', () {
      final text = reviewSolveText(_review(scramble: ''));

      expect(text, isNot(contains('Scramble')));
      expect(text, startsWith('Orientamento: '));
    });

    test('senza mosse la riga delle mosse manca', () {
      final text = reviewSolveText(_review(moves: const [], blocks: const []));

      expect(text, isNot(contains('Mosse eseguite')));
    });

    test('senza analisi ci sono solo la testata e le mosse', () {
      final text = reviewSolveText(_review(blocks: const []));

      expect(text.split('\n\n'), hasLength(1));
      expect(text, endsWith("Mosse eseguite: U R U' R' F D L B'"));
      expect(text, isNot(contains('Lettere')));
    });

    test('senza lettere non ci sono le sezioni delle lettere', () {
      final text = reviewSolveText(_review());

      expect(text, isNot(contains('Lettere e parità')));
      expect(text, contains("Mosse non riconosciute\nL B'"));
    });
  });
}
