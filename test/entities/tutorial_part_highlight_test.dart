import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart' show BlockPart;
import 'package:blindsolveit/entities/tutorial_step.dart';

import '../fixtures/move_text.dart';
import '../fixtures/sticker_text.dart';

// Gli sticker che una parte di un passo mette in evidenza all'inizio (card
// #77): se non ne sceglie, si continuano a seguire quelli di prima.

TutorialPart _part({
  List<String> edges = const [],
  List<String> corners = const [],
}) {
  return TutorialPart(
    kind: BlockKind.edge,
    part: BlockPart.setup,
    letter: 'L',
    moves: readMoves("L'"),
    highlightedEdges: [for (final name in edges) edgeSticker(name)],
    highlightedCorners: [for (final name in corners) cornerSticker(name)],
  );
}

void main() {
  group('TutorialPart: sticker in evidenza', () {
    test('di base non sceglie niente e continua a seguire gli sticker', () {
      final part = _part();

      expect(part.highlightedEdges, isEmpty);
      expect(part.highlightedCorners, isEmpty);
      expect(part.hasHighlight, isFalse);
    });

    test('tiene i posti di spigolo e di angolo scelti', () {
      final part = _part(edges: ['UR', 'FL'], corners: ['LBU']);

      expect(part.highlightedEdges, [edgeSticker('UR'), edgeSticker('FL')]);
      expect(part.highlightedCorners, [cornerSticker('LBU')]);
      expect(part.hasHighlight, isTrue);
    });

    test('basta uno spigolo o un angolo per scegliere', () {
      expect(_part(edges: ['UL']).hasHighlight, isTrue);
      expect(_part(corners: ['DFR']).hasHighlight, isTrue);
    });

    test('le liste non si possono modificare', () {
      final part = _part(edges: ['UR'], corners: ['LBU']);

      expect(() => part.highlightedEdges.clear(), throwsUnsupportedError);
      expect(() => part.highlightedCorners.clear(), throwsUnsupportedError);
    });

    test('le liste date non sono legate alla parte', () {
      final edges = [edgeSticker('UR')];
      final part = TutorialPart(
        kind: BlockKind.edge,
        part: BlockPart.setup,
        moves: readMoves('L'),
        highlightedEdges: edges,
      );

      edges.clear();

      expect(part.highlightedEdges, [edgeSticker('UR')]);
    });
  });
}
