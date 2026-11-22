import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/sticker_tracker.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/tutorial_replay.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

import '../../fixtures/fake_scene_3d.dart';

// Gli sticker in evidenza e le lettere che seguono i pezzi (card #77). I
// passi sono quelli veri del ContentService: 1 la memo dello scramble 1, 2 il
// setup (L'), 3 lo scambio (T-perm, 14 mosse), 4 l'annullamento (L), 5 la
// seconda lettera (setup, T-perm e annullamento: 16 mosse), 6 gli angoli (due
// lettere da 17 mosse), 7 gli effetti fissi dello scramble 2 (16 mosse), 8 la
// parità (16 mosse), 9 l'ultimo angolo (17 mosse). I numeri delle caselle e
// delle lettere vengono da una simulazione indipendente in Python dei passi
// veri.

/// Le caselle in evidenza come testo, per esempio `{U5, L0}`.
Set<String> _lit(TutorialReplay replay) => {
  for (final cell in replay.highlightedCells) cell.toString(),
};

/// Le caselle in evidenza prima dell'ultima mossa, come testo.
Set<String> _litBefore(TutorialReplay replay) => {
  for (final cell in replay.highlightedCellsBeforeMove) cell.toString(),
};

/// Le 54 lettere di Kociemba dello [state].
String _facelets(CubeState state) => kociembaFacelets(
  cp: state.cornerPermutation,
  co: state.cornerOrientation,
  ep: state.edgePermutation,
  eo: state.edgeOrientation,
);

/// Il colore della [cell] nelle [facelets].
String _colorAt(String facelets, StickerCell cell) =>
    facelets[cell.face.index * 9 + cell.index];

/// I colori delle [cells] dello [state], in ordine.
List<String> _sortedColors(CubeState state, Iterable<StickerCell> cells) {
  final facelets = _facelets(state);
  return [for (final cell in cells) _colorAt(facelets, cell)]..sort();
}

void main() {
  late List<TutorialStep> steps;
  late TutorialReplay replay;

  setUp(() {
    steps = ContentService().tutorialSteps;
    replay = TutorialReplay(Cube3DPresenter(FakeScene3D()), steps);
  });

  group('TutorialReplay: gli sticker in evidenza seguono i pezzi', () {
    test('nel setup lo sticker della lettera arriva nel bersaglio', () {
      replay.goToStep(2);

      expect(_lit(replay), {'F3'});

      replay.goTo(1);

      expect(_lit(replay), {'U3'});
    });

    test("nell'annullamento lo sticker del bersaglio torna al suo posto", () {
      replay.goToStep(4);

      expect(_lit(replay), {'U3'});

      replay.goTo(1);

      expect(_lit(replay), {'F3'});
    });

    test('nello scambio si muovono con la T-perm e finiscono scambiati', () {
      replay.goToStep(3);

      expect(_lit(replay), {'U5', 'U3'});

      replay.goTo(1);

      // La prima mossa è R: lo sticker U5 va in B3, il bersaglio non si muove.
      expect(_lit(replay), {'B3', 'U3'});

      replay.goTo(replay.length);

      expect(_lit(replay), {'U3', 'U5'});
    });

    test('in ogni punto sono dove il tracciamento porta gli sticker', () {
      replay.goToStep(3);
      final step = replay.step;
      final tracker = StickerTracker(step.start);
      const seeds = [StickerCell(Face.up, 5), StickerCell(Face.up, 3)];

      for (var position = 0; position <= replay.length; position++) {
        replay.goTo(position);
        final state = step.start.applyAll(step.moves.take(position));

        expect(
          replay.highlightedCells,
          tracker.follow(seeds, state),
          reason: 'mossa $position',
        );
      }
    });

    test('durante la T-perm gli sticker in evidenza cambiano casella', () {
      replay.goToStep(3);
      final positions = <Set<String>>{};

      for (var position = 0; position <= replay.length; position++) {
        replay.goTo(position);
        positions.add(_lit(replay));
      }

      expect(positions.length, greaterThan(3));
    });

    test('hanno sempre i colori degli sticker di partenza', () {
      for (final index in [2, 3, 4, 7, 8, 9]) {
        replay.goToStep(index);
        final expected = _sortedColors(
          replay.step.start,
          replay.highlightedCells,
        );

        for (var position = 0; position <= replay.length; position++) {
          replay.goTo(position);

          expect(
            _sortedColors(replay.state, replay.highlightedCells),
            expected,
            reason: 'passo $index mossa $position',
          );
        }
      }
    });

    test('tornare indietro rimette le caselle di prima', () {
      replay.goToStep(3);
      final start = _lit(replay);

      replay.stepForward();
      replay.stepForward();
      replay.stepBack();
      replay.stepBack();

      expect(_lit(replay), start);
    });

    test("saltare a una mossa dà le stesse caselle che l'avere eseguito", () {
      replay.goToStep(5);
      final stepped = <Set<String>>[_lit(replay)];
      while (replay.stepForward()) {
        stepped.add(_lit(replay));
      }

      expect(stepped, hasLength(17));
      for (var position = 0; position <= replay.length; position++) {
        replay.goTo(position);

        expect(_lit(replay), stepped[position], reason: 'mossa $position');
      }
    });
  });

  group('TutorialReplay: le parti scelgono altri sticker', () {
    test('nelle altre lettere il setup parte da buffer e lettera', () {
      replay.goToStep(5);

      expect(_lit(replay), {'U5', 'B5'});

      replay.goTo(1);

      expect(_lit(replay), {'U5', 'U3'});
    });

    test("l'algoritmo riparte da buffer e bersaglio, senza salti", () {
      replay.goToStep(5);
      replay.goTo(1);
      final beforeAlgorithm = _lit(replay);

      replay.goTo(2);

      expect(beforeAlgorithm, {'U5', 'U3'});
      expect(_lit(replay), isNot(beforeAlgorithm));

      replay.goTo(15);

      expect(_lit(replay), {'U3', 'U5'});
    });

    test("alla fine l'annullamento ha riportato il buffer al suo posto", () {
      replay.goToStep(5);

      replay.goTo(replay.length);

      // Lo sticker che era nel buffer è tornato nel posto della lettera (B5),
      // quello della lettera è nel buffer.
      expect(_lit(replay), {'B5', 'U5'});
    });

    test('nel passo degli angoli ogni lettera ricomincia dal suo setup', () {
      replay.goToStep(6);

      expect(_lit(replay), {'L0', 'D8'});

      replay.goTo(1);

      expect(_lit(replay), {'L0', 'D2'});

      replay.goTo(17);

      // Qui comincia il setup della seconda lettera: si scelgono il buffer e
      // lo sticker della lettera D.
      expect(_lit(replay), {'L0', 'U6'});

      replay.goTo(16);

      // Prima dell'annullamento i due sticker sono scambiati.
      expect(_lit(replay), {'D2', 'L0'});

      replay.goTo(18);

      expect(_lit(replay), {'L0', 'D2'});

      replay.goTo(replay.length);

      expect(_lit(replay), {'U6', 'L0'});
    });

    test('nel passo degli effetti fissi si seguono gli otto sticker', () {
      replay.goToStep(7);
      final start = _lit(replay);

      // Due sticker di spigoli (il buffer e quello della lettera L) e i sei
      // dei due angoli UBR e URF.
      expect(start, {'U5', 'F3', 'U2', 'B0', 'R2', 'U8', 'R0', 'F2'});

      replay.goTo(3);

      expect(_lit(replay), hasLength(8));
      expect(_lit(replay), isNot(start));

      replay.goTo(replay.length);

      // Dopo la T-perm i due angoli sono scambiati e i due sticker degli
      // spigoli pure: le otto caselle sono le stesse, con gli sticker
      // scambiati.
      expect(_lit(replay), start);
    });

    test('nel passo degli effetti fissi i due spigoli si scambiano', () {
      replay.goToStep(7);

      // Il setup L' porta lo sticker di F3 nel bersaglio U3.
      replay.goTo(1);

      expect(_lit(replay), contains('U3'));
      expect(_lit(replay), isNot(contains('F3')));

      // Dopo lo scambio e l'annullamento sono tornati nei loro posti, ma
      // con gli sticker dell'uno al posto dell'altro.
      replay.goTo(replay.length);

      expect(_lit(replay), containsAll(['U5', 'F3']));
    });

    test('nella parità si seguono i dieci sticker degli effetti fissi', () {
      replay.goToStep(8);
      final start = _lit(replay);

      expect(start, hasLength(10));

      replay.goTo(1);

      expect(_lit(replay), hasLength(10));
      expect(_lit(replay), isNot(start));

      replay.goTo(replay.length);

      // La Ra-perm scambia tra loro i due angoli e i due spigoli: le dieci
      // caselle sono le stesse, con gli sticker scambiati.
      expect(_lit(replay), start);
    });

    test("nell'ultimo passo gli spigoli UB e UL restano in evidenza", () {
      replay.goToStep(9);
      const edges = {'U1', 'B1', 'U3', 'L1'};

      expect(_lit(replay), {'L0', 'D8', ...edges});

      replay.goTo(1);

      // Il setup D' porta lo sticker di D8 nel bersaglio D2.
      expect(_lit(replay), {'L0', 'D2', ...edges});

      replay.goTo(2);

      // La prima mossa della Y-perm ridotta (R) porta lo sticker di D2 in F2.
      expect(_lit(replay), containsAll(['L0', 'F2']));

      replay.goTo(16);

      expect(_lit(replay), {'L0', 'D2', ...edges});

      replay.goTo(replay.length);

      // I due angoli e i due spigoli sono scambiati: le caselle sono le
      // stesse di prima, con gli sticker dell'uno al posto dell'altro.
      expect(_lit(replay), {'L0', 'D8', ...edges});
    });

    test('un passo senza mosse non cambia le caselle', () {
      replay.goToStep(1);
      final start = _lit(replay);

      replay.goTo(0);
      replay.stepForward();

      expect(_lit(replay), start);
    });
  });

  group('TutorialReplay: caselle prima della mossa', () {
    test("all'inizio sono quelle di ora", () {
      expect(replay.highlightedCellsBeforeMove, replay.highlightedCells);
    });

    test('dopo una mossa sono quelle di prima della mossa', () {
      replay.goToStep(3);

      replay.stepForward();

      expect(_litBefore(replay), {'U5', 'U3'});
      expect(_lit(replay), {'B3', 'U3'});
    });

    test('dopo la mossa precedente sono quelle di prima del ritorno', () {
      replay.goToStep(3);
      replay.goTo(1);

      replay.stepBack();

      expect(_litBefore(replay), {'B3', 'U3'});
      expect(_lit(replay), {'U5', 'U3'});
    });

    test('con un salto o un passo nuovo sono uguali a quelle di ora', () {
      replay.goToStep(3);
      replay.stepForward();

      replay.goTo(5);

      expect(replay.highlightedCellsBeforeMove, replay.highlightedCells);

      replay.stepForward();
      replay.nextStep();

      expect(replay.highlightedCellsBeforeMove, replay.highlightedCells);

      replay.stepForward();
      replay.previousStep();

      expect(replay.highlightedCellsBeforeMove, replay.highlightedCells);
    });
  });

  group('TutorialReplay: lettere sugli sticker', () {
    /// La lettera sulla casella [index] della faccia [face], se c'è.
    String? at(Map<StickerCell, String> letters, Face face, int index) =>
        letters[StickerCell(face, index)];

    test('a cubo risolto sono le lettere dei posti', () {
      final letters = replay.letters;

      // B: spigolo UR (sticker U), E: angolo LBU (sticker L), L: FL (sticker
      // F), D: UL (sticker U), V: DFR (sticker D), C e J: URF (U e F).
      expect(at(letters, Face.up, 5), 'B');
      expect(at(letters, Face.left, 0), 'E');
      expect(at(letters, Face.front, 3), 'L');
      expect(at(letters, Face.up, 3), 'D');
      expect(at(letters, Face.down, 2), 'V');
      expect(at(letters, Face.up, 8), 'C');
      expect(at(letters, Face.front, 2), 'J');
    });

    test('ci sono 48 lettere e nessuna sui centri', () {
      final letters = replay.letters;

      expect(letters, hasLength(48));
      for (final face in Face.values) {
        expect(letters.containsKey(StickerCell(face, 4)), isFalse);
      }
    });

    test('ogni lettera è su due sticker, anche a cubo mescolato', () {
      for (final index in [0, 1, 7]) {
        replay.goToStep(index);
        final counts = <String, int>{};
        for (final letter in replay.letters.values) {
          counts[letter] = (counts[letter] ?? 0) + 1;
        }

        expect(counts, hasLength(24), reason: 'passo $index');
        expect(counts.values.toSet(), {2}, reason: 'passo $index');
      }
    });

    test('a cubo mescolato le lettere non sono in ordine', () {
      final solved = replay.letters;

      replay.goToStep(1);

      expect(replay.letters, isNot(solved));
      expect(at(replay.letters, Face.front, 3), 'R');
      expect(at(replay.letters, Face.up, 0), 'T');
    });

    test('nello scramble 1 la memo si legge sugli sticker', () {
      replay.goToStep(1);
      final letters = replay.letters;
      final step = replay.step;

      // Nel buffer c'è lo sticker della prima lettera, nel suo posto quello
      // della seconda, e nel posto di questa lo sticker del buffer stesso.
      expect(at(letters, Face.up, 5), step.edgeMemo[0]);
      expect(at(letters, Face.front, 3), step.edgeMemo[1]);
      expect(at(letters, Face.back, 5), 'B');
      expect(at(letters, Face.left, 0), step.cornerMemo[0]);
      expect(at(letters, Face.down, 8), step.cornerMemo[1]);
      expect(at(letters, Face.up, 6), 'E');
    });

    test('nello scramble 2 il buffer ha la lettera da memorizzare', () {
      replay.goToStep(7);
      final letters = replay.letters;

      expect(at(letters, Face.up, 5), 'L');
      expect(at(letters, Face.front, 3), 'B');
      expect(at(letters, Face.left, 0), 'W');
      expect(at(letters, Face.down, 8), 'E');
    });

    test('dopo una mossa la lettera si sposta con lo sticker', () {
      replay.goToStep(2);

      expect(at(replay.letters, Face.front, 3), 'R');
      expect(at(replay.letters, Face.up, 3), 'D');

      replay.goTo(1);

      // La mossa L' porta lo sticker F3 in U3 e lo sticker U3 in B5.
      expect(at(replay.letters, Face.up, 3), 'R');
      expect(at(replay.letters, Face.back, 5), 'D');
      expect(at(replay.letters, Face.up, 5), 'L');
    });

    test('lo scambio manda la lettera del buffer nel bersaglio', () {
      replay.goToStep(3);

      expect(at(replay.letters, Face.up, 5), 'L');
      expect(at(replay.letters, Face.up, 3), 'R');

      replay.goTo(replay.length);

      expect(at(replay.letters, Face.up, 5), 'R');
      expect(at(replay.letters, Face.up, 3), 'L');
    });

    test("alla fine dell'annullamento la lettera L è al suo posto", () {
      replay.goToStep(4);
      replay.goTo(replay.length);

      expect(at(replay.letters, Face.front, 3), 'L');
      expect(at(replay.letters, Face.up, 5), 'R');
      expect(at(replay.letters, Face.back, 5), 'B');
    });

    test('alla fine della seconda lettera il buffer ha la sua lettera', () {
      replay.goToStep(5);
      replay.goTo(replay.length);

      expect(at(replay.letters, Face.up, 5), 'B');
      expect(at(replay.letters, Face.back, 5), 'R');
      expect(at(replay.letters, Face.front, 3), 'L');
    });

    test('la lettera non cambia da un passo al successivo', () {
      for (final index in [1, 2, 3, 4, 5, 7, 8]) {
        replay.goToStep(index);
        replay.goTo(replay.length);
        final atEnd = replay.letters;

        replay.nextStep();

        expect(replay.letters, atEnd, reason: 'dal passo $index');
      }
    });

    test('a fine scramble le lettere sono tornate ai posti', () {
      final solved = replay.letters;

      for (final index in [6, 9]) {
        replay.goToStep(index);
        replay.goTo(replay.length);

        expect(replay.letters, solved, reason: 'passo $index');
      }
    });

    test('una lettera sta sullo stesso sticker per tutto il passo', () {
      for (final index in [2, 3, 5, 6, 7, 8, 9]) {
        replay.goToStep(index);
        final tracker = StickerTracker(replay.step.start);
        final first = replay.letters;

        for (var position = 0; position <= replay.length; position++) {
          replay.goTo(position);
          final letters = replay.letters;
          for (final entry in first.entries) {
            final moved = tracker.whereIs(entry.key, replay.state);

            expect(
              letters[moved],
              entry.value,
              reason: 'passo $index mossa $position ${entry.key}',
            );
          }
        }
      }
    });

    test('lo stesso stato ha le stesse lettere, comunque ci si arrivi', () {
      replay.goToStep(5);
      final stepped = <Map<StickerCell, String>>[replay.letters];
      while (replay.stepForward()) {
        stepped.add(replay.letters);
      }

      for (var position = 0; position <= replay.length; position++) {
        replay.goTo(position);

        expect(replay.letters, stepped[position], reason: 'mossa $position');
      }
    });

    test('tornare alla mossa 0 rimette le lettere ai posti', () {
      replay.goToStep(3);
      final start = replay.letters;

      replay.goTo(7);

      expect(replay.letters, isNot(start));

      replay.goTo(0);

      expect(replay.letters, start);
    });

    test('il colore sotto ogni lettera è quello che aveva a inizio passo', () {
      for (final index in [2, 3, 5, 6, 7, 8, 9]) {
        replay.goToStep(index);
        final startColors = _facelets(replay.step.start);
        // Una lettera è su due sticker, uno di spigolo e uno di angolo, che
        // restano tali: si distinguono con il tipo di casella.
        final startCell = {
          for (final entry in replay.letters.entries)
            (entry.value, entry.key.edgePlace != null): entry.key,
        };

        for (var position = 0; position <= replay.length; position++) {
          replay.goTo(position);
          final colors = _facelets(replay.state);
          for (final entry in replay.letters.entries) {
            final isEdge = entry.key.edgePlace != null;
            final origin = startCell[(entry.value, isEdge)]!;

            expect(
              _colorAt(colors, entry.key),
              _colorAt(startColors, origin),
              reason: 'passo $index mossa $position ${entry.key}',
            );
          }
        }
      }
    });
  });
}
