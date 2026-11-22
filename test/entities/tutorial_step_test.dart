import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart' show BlockPart;
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';

import '../fixtures/move_text.dart';
import '../fixtures/sticker_text.dart';

// Il passo del tutorial (card #77): uno stato da cui partire, le mosse da
// animare e gli sticker da mettere in evidenza. Qui si prova il modello con
// poche mosse; i passi veri sono provati in content_service_test.dart.

TutorialPart _part(BlockPart part, String notation, {String? letter = 'L'}) {
  return TutorialPart(
    kind: BlockKind.edge,
    part: part,
    letter: letter,
    moves: readMoves(notation),
  );
}

void main() {
  group('TutorialPart', () {
    test('tiene tipo, ruolo, lettera e mosse', () {
      final part = _part(BlockPart.setup, "L' D2");

      expect(part.kind, BlockKind.edge);
      expect(part.part, BlockPart.setup);
      expect(part.letter, 'L');
      expect(part.moves, readMoves("L' D2"));
    });

    test('la parità non ha lettera', () {
      final part = TutorialPart(
        kind: BlockKind.parity,
        part: BlockPart.algorithm,
        moves: readMoves('R U'),
      );

      expect(part.letter, isNull);
    });

    test('le mosse non si possono modificare', () {
      final part = _part(BlockPart.setup, 'R');

      expect(
        () => part.moves.add(readMoves('U').single),
        throwsUnsupportedError,
      );
    });
  });

  group('TutorialStep', () {
    test('le mosse del passo sono quelle delle parti, in ordine', () {
      final step = TutorialStep(
        topic: TutorialTopic.repeat,
        start: CubeState.solved,
        parts: [
          _part(BlockPart.setup, "L'"),
          _part(BlockPart.algorithm, "R U R' U'"),
          _part(BlockPart.undo, 'L'),
        ],
      );

      expect(step.moves, readMoves("L' R U R' U' L"));
      expect(step.parts, hasLength(3));
      expect(step.parts[1].part, BlockPart.algorithm);
    });

    test('senza parti non ci sono mosse e la fine è la partenza', () {
      final start = CubeState.solved.applyAll(readMoves('R U F'));
      final step = TutorialStep(topic: TutorialTopic.letters, start: start);

      expect(step.parts, isEmpty);
      expect(step.moves, isEmpty);
      expect(step.end, start);
    });

    test('la fine è lo stato dopo le mosse del passo', () {
      final start = CubeState.solved.applyAll(readMoves('F2 U'));
      final step = TutorialStep(
        topic: TutorialTopic.swap,
        start: start,
        parts: [_part(BlockPart.algorithm, "R U R'")],
      );

      expect(step.end, start.applyAll(readMoves("R U R'")));
      expect(step.end, isNot(start));
    });

    test('un passo che annulla le sue mosse finisce dove è partito', () {
      final step = TutorialStep(
        topic: TutorialTopic.undo,
        start: CubeState.solved,
        parts: [_part(BlockPart.setup, "L'"), _part(BlockPart.undo, 'L')],
      );

      expect(step.end.isSolved, isTrue);
    });

    test('senza altri dati evidenziazioni e memo sono vuote', () {
      final step = TutorialStep(
        topic: TutorialTopic.buffer,
        start: CubeState.solved,
      );

      expect(step.highlightedEdges, isEmpty);
      expect(step.highlightedCorners, isEmpty);
      expect(step.edgeMemo, isEmpty);
      expect(step.cornerMemo, isEmpty);
    });

    test("tiene i posti evidenziati e le lettere dell'esempio", () {
      final step = TutorialStep(
        topic: TutorialTopic.buffer,
        start: CubeState.solved,
        highlightedEdges: [edgeSticker('UR'), edgeSticker('FL')],
        highlightedCorners: [cornerSticker('LBU')],
        edgeMemo: ['L', 'R'],
        cornerMemo: ['J', 'T'],
      );

      expect(step.topic, TutorialTopic.buffer);
      expect(step.highlightedEdges, [edgeSticker('UR'), edgeSticker('FL')]);
      expect(step.highlightedCorners, [cornerSticker('LBU')]);
      expect(step.edgeMemo, ['L', 'R']);
      expect(step.cornerMemo, ['J', 'T']);
    });

    test('liste e parti non si possono modificare', () {
      final step = TutorialStep(
        topic: TutorialTopic.setup,
        start: CubeState.solved,
        parts: [_part(BlockPart.setup, "L'")],
        highlightedEdges: [edgeSticker('UL')],
        highlightedCorners: [cornerSticker('DFR')],
        edgeMemo: ['L'],
        cornerMemo: ['J'],
      );

      expect(() => step.parts.clear(), throwsUnsupportedError);
      expect(() => step.moves.clear(), throwsUnsupportedError);
      expect(() => step.highlightedEdges.clear(), throwsUnsupportedError);
      expect(() => step.highlightedCorners.clear(), throwsUnsupportedError);
      expect(() => step.edgeMemo.clear(), throwsUnsupportedError);
      expect(() => step.cornerMemo.clear(), throwsUnsupportedError);
    });

    test('le liste date non sono legate al passo', () {
      final parts = [_part(BlockPart.setup, "L'")];
      final step = TutorialStep(
        topic: TutorialTopic.setup,
        start: CubeState.solved,
        parts: parts,
      );

      parts.clear();

      expect(step.parts, hasLength(1));
      expect(step.moves, readMoves("L'"));
    });
  });

  group('TutorialStep: scramble e argomenti', () {
    test('senza scramble il passo mostra il cubo risolto', () {
      final step = TutorialStep(
        topic: TutorialTopic.letters,
        start: CubeState.solved,
      );

      expect(step.scramble, isNull);
    });

    test('tiene il numero dello scramble', () {
      final step = TutorialStep(
        topic: TutorialTopic.parity,
        start: CubeState.solved,
        scramble: 2,
      );

      expect(step.scramble, 2);
    });

    test("l'ultimo argomento è la fine, dopo la parità", () {
      expect(TutorialTopic.values, hasLength(10));
      expect(TutorialTopic.values[8], TutorialTopic.parity);
      expect(TutorialTopic.values.last, TutorialTopic.finish);
    });
  });
}
