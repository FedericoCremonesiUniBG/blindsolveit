import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// Un esito qualunque per costruire lo stato.
const _result = AttemptResult(
  outcome: Outcome.dnf,
  memoTime: Duration(seconds: 10),
  executionTime: Duration(seconds: 30),
  totalTime: Duration(seconds: 40),
);

/// Una mossa di prova al posto [index].
ReviewMove _move(int index) => ReviewMove(
  index: index,
  notation: 'R',
  elapsed: Duration(milliseconds: 100 * index),
);

/// Un blocco di prova dalle mosse [first] a [end] (escluso), al posto [index].
ReviewBlock _block(int index, int first, int end) => ReviewBlock(
  index: index,
  kind: BlockKind.edge,
  firstMove: first,
  endMove: end,
  start: Duration(milliseconds: 100 * first),
  duration: Duration(milliseconds: 100 * (end - first)),
);

/// Un'ipotesi con la causa [cause], per le prove sulle cause.
ErrorHypothesis _hypothesis(ErrorCause cause) => ErrorHypothesis(
  cause,
  ErrorPoint(kind: BlockKind.edge, firstMove: 0, endMove: 3),
);

/// Una lettera uguale a quella attesa.
ReviewLetter _match(String letter) => ReviewLetter(
  kind: LetterEditKind.match,
  expected: letter,
  observed: letter,
);

/// Uno stato di prova con i dati dati; il resto è come per una solve senza
/// analisi.
SolveReviewState _state({
  List<ReviewMove> moves = const [],
  List<ReviewBlock> blocks = const [],
  ReviewLetters? letters,
  List<ErrorHypothesis> hypotheses = const [],
}) => SolveReviewState(
  id: 3,
  savedAt: DateTime.utc(2026, 11, 12),
  result: _result,
  moves: moves,
  blocks: blocks,
  letters: letters,
  hypotheses: hypotheses,
);

void main() {
  group('ReviewBlock', () {
    test('moveCount conta le mosse del blocco', () {
      expect(_block(0, 3, 11).moveCount, 8);
    });

    test('senza opzioni è la prima variante e non è una scorciatoia', () {
      final block = _block(0, 0, 4);

      expect(block.variant, 0);
      expect(block.isShortcut, isFalse);
      expect(block.hasError, isFalse);
      expect(block.letter, isNull);
    });

    test('senza parti la lista è vuota', () {
      expect(_block(0, 0, 4).parts, isEmpty);
    });

    test("conserva le sue parti nell'ordine dato", () {
      final parts = [
        const ReviewBlockPart(part: BlockPart.setup, firstMove: 0, endMove: 2),
        const ReviewBlockPart(
          part: BlockPart.algorithm,
          firstMove: 2,
          endMove: 8,
        ),
        const ReviewBlockPart(part: BlockPart.undo, firstMove: 8, endMove: 10),
      ];
      final block = ReviewBlock(
        index: 0,
        kind: BlockKind.edge,
        firstMove: 0,
        endMove: 10,
        start: Duration.zero,
        duration: const Duration(seconds: 1),
        parts: parts,
      );

      expect(
        [for (final part in block.parts) part.part],
        [BlockPart.setup, BlockPart.algorithm, BlockPart.undo],
      );
    });
  });

  group('ReviewBlockPart', () {
    test('conserva la parte e il tratto di mosse', () {
      const part = ReviewBlockPart(
        part: BlockPart.algorithm,
        firstMove: 3,
        endMove: 17,
      );

      expect(part.part, BlockPart.algorithm);
      expect(part.firstMove, 3);
      expect(part.endMove, 17);
    });

    test('moveCount conta le mosse della parte', () {
      const part = ReviewBlockPart(
        part: BlockPart.setup,
        firstMove: 4,
        endMove: 6,
      );

      expect(part.moveCount, 2);
    });
  });

  group('ReviewLetter', () {
    test('è una differenza se non è una corrispondenza', () {
      expect(_match('A').isDifference, isFalse);
      for (final kind in LetterEditKind.values) {
        final letter = ReviewLetter(kind: kind);

        expect(
          letter.isDifference,
          kind != LetterEditKind.match,
          reason: kind.name,
        );
      }
    });
  });

  group('ReviewLetters', () {
    ReviewLetters letters({
      List<ReviewLetter>? edges,
      List<ReviewLetter>? corners,
      bool parityExpected = false,
      int parityPerformed = 0,
    }) => ReviewLetters(
      edges: edges ?? [_match('A'), _match('B')],
      corners: corners ?? [_match('C')],
      parityExpected: parityExpected,
      parityPerformed: parityPerformed,
    );

    test('con tutte le lettere giuste e la parità giusta è esatto', () {
      expect(letters().isExact, isTrue);
      expect(letters(parityExpected: true, parityPerformed: 1).isExact, isTrue);
    });

    test('una lettera diversa da quella attesa non è esatto', () {
      final wrong = ReviewLetter(
        kind: LetterEditKind.substitution,
        expected: 'B',
        observed: 'D',
      );

      expect(letters(edges: [_match('A'), wrong]).isExact, isFalse);
      expect(letters(corners: [wrong]).isExact, isFalse);
    });

    test('la parità è giusta se eseguita una volta solo quando serve', () {
      expect(letters().parityCorrect, isTrue);
      expect(
        letters(parityExpected: true, parityPerformed: 1).parityCorrect,
        isTrue,
      );
      expect(letters(parityExpected: true).parityCorrect, isFalse);
      expect(letters(parityPerformed: 1).parityCorrect, isFalse);
      expect(
        letters(parityExpected: true, parityPerformed: 2).parityCorrect,
        isFalse,
      );
    });

    test('una parità sbagliata non è esatto, anche con le lettere giuste', () {
      expect(letters(parityExpected: true).isExact, isFalse);
      expect(letters(parityPerformed: 1).isExact, isFalse);
    });

    test("senza la parità eseguita la prima mossa non c'è", () {
      expect(letters().parityFirstMove, isNull);
    });

    test('conserva la prima mossa della parità eseguita', () {
      final item = ReviewLetters(
        edges: const [],
        corners: const [],
        parityExpected: true,
        parityPerformed: 1,
        parityFirstMove: 12,
      );

      expect(item.parityFirstMove, 12);
    });

    test('le liste di lettere non si possono modificare', () {
      final item = letters();

      expect(() => item.edges.add(_match('Z')), throwsUnsupportedError);
      expect(() => item.corners.clear(), throwsUnsupportedError);
    });
  });

  group('SolveReviewState', () {
    test('hasAnalysis dipende dalle lettere', () {
      final analyzed = ReviewLetters(
        edges: const [],
        corners: const [],
        parityExpected: false,
        parityPerformed: 0,
      );

      expect(_state().hasAnalysis, isFalse);
      expect(_state(letters: analyzed).hasAnalysis, isTrue);
    });

    test('causes dà le cause una volta, nell\'ordine di ErrorCause', () {
      final state = _state(
        hypotheses: [
          _hypothesis(ErrorCause.recall),
          _hypothesis(ErrorCause.setupExecution),
          _hypothesis(ErrorCause.memo),
          _hypothesis(ErrorCause.recall),
        ],
      );

      expect(state.causes, [
        ErrorCause.memo,
        ErrorCause.recall,
        ErrorCause.setupExecution,
      ]);
    });

    test('senza scramble né orientamento sono vuoto e standard', () {
      final state = _state();

      expect(state.scramble, isEmpty);
      expect(state.orientation, Orientation.standard);
    });

    test("conserva lo scramble e l'orientamento dati", () {
      final held = Orientation.all.firstWhere(
        (orientation) => orientation != Orientation.standard,
      );

      final state = SolveReviewState(
        id: 3,
        savedAt: DateTime.utc(2026, 11, 12),
        result: _result,
        moves: const [],
        scramble: "R U' F2",
        orientation: held,
      );

      expect(state.scramble, "R U' F2");
      expect(state.orientation, held);
    });

    test('senza ipotesi non ci sono cause', () {
      expect(_state().causes, isEmpty);
    });

    test('blockOfMove dà il posto del blocco che contiene la mossa', () {
      final state = _state(
        moves: [for (var index = 0; index < 5; index++) _move(index)],
        blocks: [_block(0, 0, 3), _block(1, 3, 5)],
      );

      expect(
        [for (var move = 0; move < 5; move++) state.blockOfMove(move)],
        [0, 0, 0, 1, 1],
      );
    });

    test('blockOfMove dà null fuori dalle mosse e senza blocchi', () {
      final state = _state(
        moves: [for (var index = 0; index < 5; index++) _move(index)],
        blocks: [_block(0, 0, 3), _block(1, 3, 5)],
      );

      expect(state.blockOfMove(5), isNull);
      expect(state.blockOfMove(-1), isNull);
      expect(_state().blockOfMove(0), isNull);
    });

    test('senza nota il testo è vuoto e la causa non c\'è', () {
      final state = _state();

      expect(state.note, isEmpty);
      expect(state.userCause, isNull);
      expect(state.plusTwo, isNull);
      expect(state.isExplained, isTrue);
    });

    test('mosse, blocchi e ipotesi non si possono modificare', () {
      final state = _state(
        moves: [_move(0)],
        blocks: [_block(0, 0, 1)],
        hypotheses: [_hypothesis(ErrorCause.memo)],
      );

      expect(() => state.moves.add(_move(1)), throwsUnsupportedError);
      expect(() => state.blocks.clear(), throwsUnsupportedError);
      expect(() => state.hypotheses.clear(), throwsUnsupportedError);
    });
  });
}
