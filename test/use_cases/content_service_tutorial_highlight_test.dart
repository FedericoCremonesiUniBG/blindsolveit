import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart' show BlockPart;
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/sticker_tracker.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

import '../fixtures/sticker_text.dart';

// Gli sticker che le parti dei passi del tutorial mettono in evidenza (card
// #77): il setup parte dal buffer e dallo sticker della lettera, l'algoritmo
// dal buffer e dal bersaglio, e l'annullamento continua a seguirli. Negli
// ultimi due passi, invece, gli sticker si scelgono una volta sola all'inizio
// del passo e si seguono fino alla fine. I numeri delle caselle vengono da
// una simulazione indipendente in Python dei passi veri, con le setup moves e
// gli algoritmi di base.

/// Il bersaglio degli spigoli (lo sticker U di UL) e quello degli angoli (lo
/// sticker D di DFR).
final _edgeTarget = StickerCell.ofEdge(edgeSticker('UL'));
final _cornerTarget = StickerCell.ofCorner(cornerSticker('DFR'));

/// Una parte con lo stato del cubo in cui comincia.
typedef _Started = ({TutorialPart part, CubeState start});

/// Le parti di [step], ognuna con lo stato in cui comincia.
List<_Started> _started(TutorialStep step) {
  final result = <_Started>[];
  var state = step.start;
  for (final part in step.parts) {
    result.add((part: part, start: state));
    state = state.applyAll(part.moves);
  }
  return result;
}

/// Le caselle che la [part] mette in evidenza all'inizio.
List<StickerCell> _cells(TutorialPart part) => [
  for (final place in part.highlightedEdges) StickerCell.ofEdge(place),
  for (final place in part.highlightedCorners) StickerCell.ofCorner(place),
];

/// Il bersaglio delle parti di tipo [kind].
StickerCell _targetOf(BlockKind kind) =>
    kind == BlockKind.edge ? _edgeTarget : _cornerTarget;

void main() {
  late List<TutorialStep> steps;

  setUp(() {
    steps = ContentService().tutorialSteps;
  });

  /// I passi con le parti che scelgono gli sticker: le altre lettere e gli
  /// angoli.
  List<TutorialStep> lettersSteps() => [steps[5], steps[6]];

  /// Le parti di [role] dei passi con più lettere, con lo stato di partenza.
  List<_Started> partsOf(BlockPart role) => [
    for (final step in lettersSteps())
      for (final entry in _started(step))
        if (entry.part.part == role) entry,
  ];

  group('parti che scelgono gli sticker', () {
    test('negli altri passi nessuna parte sceglie altri sticker', () {
      for (final index in [0, 1, 2, 3, 4, 7, 8, 9]) {
        for (final part in steps[index].parts) {
          expect(part.hasHighlight, isFalse, reason: 'passo $index');
        }
      }
    });

    test('nel passo delle altre lettere ognuna sceglie i suoi sticker', () {
      final parts = steps[5].parts;

      expect(parts, hasLength(3));
      expect(parts[0].highlightedEdges, [edgeSticker('UR'), edgeSticker('BL')]);
      expect(parts[1].highlightedEdges, [edgeSticker('UR'), edgeSticker('UL')]);
      expect(parts[2].hasHighlight, isFalse);
      for (final part in parts) {
        expect(part.highlightedCorners, isEmpty);
      }
    });

    test('nel passo degli angoli ogni lettera sceglie i suoi sticker', () {
      final parts = steps[6].parts;

      expect(parts, hasLength(6));
      expect(parts[0].highlightedCorners, [
        cornerSticker('LBU'),
        cornerSticker('DRB'),
      ]);
      expect(parts[1].highlightedCorners, [
        cornerSticker('LBU'),
        cornerSticker('DFR'),
      ]);
      expect(parts[2].hasHighlight, isFalse);
      expect(parts[3].highlightedCorners, [
        cornerSticker('LBU'),
        cornerSticker('UFL'),
      ]);
      expect(parts[4].highlightedCorners, [
        cornerSticker('LBU'),
        cornerSticker('DFR'),
      ]);
      expect(parts[5].hasHighlight, isFalse);
      for (final part in parts) {
        expect(part.highlightedEdges, isEmpty);
      }
    });

    test('il primo passo con più lettere parte dagli stessi sticker', () {
      expect(steps[5].highlightedEdges, steps[5].parts.first.highlightedEdges);
      expect(
        steps[6].highlightedCorners,
        steps[6].parts.first.highlightedCorners,
      );
    });
  });

  group('gli sticker scelti fanno quello che il testo dice', () {
    test('il setup porta lo sticker della lettera nel bersaglio', () {
      final setups = partsOf(BlockPart.setup);

      expect(setups, hasLength(3));
      for (final entry in setups) {
        final after = entry.start.applyAll(entry.part.moves);
        final tracker = StickerTracker(entry.start);

        expect(
          tracker.whereIs(_cells(entry.part).last, after),
          _targetOf(entry.part.kind),
          reason: 'lettera ${entry.part.letter}',
        );
      }
    });

    test('il setup non sposta il buffer', () {
      for (final entry in partsOf(BlockPart.setup)) {
        final after = entry.start.applyAll(entry.part.moves);
        final buffer = _cells(entry.part).first;

        expect(
          StickerTracker(entry.start).whereIs(buffer, after),
          buffer,
          reason: 'lettera ${entry.part.letter}',
        );
      }
    });

    test("l'algoritmo scambia i due sticker in evidenza", () {
      final algorithms = partsOf(BlockPart.algorithm);

      expect(algorithms, hasLength(3));
      for (final entry in algorithms) {
        final after = entry.start.applyAll(entry.part.moves);
        final tracker = StickerTracker(entry.start);
        final cells = _cells(entry.part);

        expect(cells.last, _targetOf(entry.part.kind));
        expect(tracker.whereIs(cells.first, after), cells.last);
        expect(tracker.whereIs(cells.last, after), cells.first);
      }
    });

    test("l'annullamento riporta il buffer al suo posto", () {
      for (final step in lettersSteps()) {
        final started = _started(step);
        for (var i = 0; i < started.length; i++) {
          if (started[i].part.part != BlockPart.algorithm) {
            continue;
          }
          final algorithm = started[i];
          final undo = started[i + 1];
          final after = undo.start.applyAll(undo.part.moves);
          final place = _cells(started[i - 1].part).last;
          final buffer = _cells(algorithm.part).first;

          expect(
            StickerTracker(algorithm.start).whereIs(buffer, after),
            place,
            reason: 'lettera ${algorithm.part.letter}',
          );
        }
      }
    });
  });

  group('negli ultimi due passi gli sticker si scelgono una volta sola', () {
    /// Dove finiscono, alla fine di [step], gli sticker che all'inizio stanno
    /// in [cells].
    Set<StickerCell> finalCells(TutorialStep step, List<StickerCell> cells) =>
        StickerTracker(step.start).follow(cells, step.end);

    /// Le caselle dei posti di angolo e di spigolo evidenziati dal passo.
    List<StickerCell> cornersOf(TutorialStep step) => [
      for (final place in step.highlightedCorners) StickerCell.ofCorner(place),
    ];

    List<StickerCell> edgesOf(TutorialStep step) => [
      for (final place in step.highlightedEdges) StickerCell.ofEdge(place),
    ];

    test('passo 8: i due sticker degli spigoli si scambiano di posto', () {
      final step = steps[7];
      final edges = edgesOf(step);
      final tracker = StickerTracker(step.start);

      expect(edges, hasLength(2));
      expect(tracker.whereIs(edges.first, step.end), edges.last);
      expect(tracker.whereIs(edges.last, step.end), edges.first);
    });

    test('passo 8: i due angoli interi UBR e URF restano scambiati', () {
      final step = steps[7];
      final corners = cornersOf(step);

      expect(corners, hasLength(6));
      expect(finalCells(step, corners), corners.toSet());
      expect(step.end.isSolved, isFalse);
      // Lo scambio degli angoli si vede: nessuno sticker resta dov'era.
      for (final cell in corners) {
        expect(StickerTracker(step.start).whereIs(cell, step.end), isNot(cell));
      }
    });

    test('passo 10: i due sticker degli angoli si scambiano di posto', () {
      final step = steps[9];
      final corners = cornersOf(step);
      final tracker = StickerTracker(step.start);

      expect(corners, hasLength(2));
      expect(tracker.whereIs(corners.first, step.end), corners.last);
      expect(tracker.whereIs(corners.last, step.end), corners.first);
    });

    test('passo 10: i due spigoli interi UB e UL restano scambiati', () {
      final step = steps[9];
      final edges = edgesOf(step);

      expect(edges, hasLength(4));
      expect(finalCells(step, edges), edges.toSet());
      expect(step.start.isSolved, isFalse);
      for (final cell in edges) {
        expect(StickerTracker(step.start).whereIs(cell, step.end), isNot(cell));
      }
    });
  });

  group('passi con un solo setup, scambio o annullamento', () {
    test('il setup porta lo sticker della lettera nel bersaglio', () {
      final step = steps[2];
      final tracker = StickerTracker(step.start);

      expect(
        tracker.follow([
          StickerCell.ofEdge(step.highlightedEdges.single),
        ], step.end),
        {_edgeTarget},
      );
    });

    test("lo scambio manda l'uno al posto dell'altro buffer e bersaglio", () {
      final step = steps[3];
      final tracker = StickerTracker(step.start);
      final cells = [
        for (final place in step.highlightedEdges) StickerCell.ofEdge(place),
      ];

      expect(tracker.follow(cells, step.end), cells.toSet());
      expect(tracker.whereIs(cells.first, step.end), cells.last);
    });

    test("l'annullamento porta il bersaglio al posto della lettera", () {
      final step = steps[4];
      final tracker = StickerTracker(step.start);

      expect(
        tracker.follow([
          StickerCell.ofEdge(step.highlightedEdges.single),
        ], step.end),
        {StickerCell.ofEdge(edgeSticker('FL'))},
      );
    });
  });
}
