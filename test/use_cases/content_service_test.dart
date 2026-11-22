import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart' show BlockPart;
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/use_cases/content_service.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

import '../fixtures/move_text.dart';
import '../fixtures/sticker_text.dart';

// I passi del tutorial di Old Pochmann (card #77). I due esempi sono:
// - pari, con le lettere L e R per gli spigoli e W e D per gli angoli (passi
//   da 0 a 6);
// - dispari, con L per gli spigoli e W per gli angoli (passi da 7 a 9).
// Gli stati e gli effetti attesi vengono da un modello indipendente in
// Python: gli sticker di un cubo fisico in 3D, con rotazioni vere degli
// strati. Nell'esempio pari restano fuori posto gli spigoli UR, FL e BL e gli
// angoli UFL, ULB e DRB; in quello dispari solo gli spigoli UR e FL e gli
// angoli ULB e DRB. Nel dispari, dopo la T-perm gli angoli UBR e URF sono
// scambiati e dopo la Ra-perm lo sono gli spigoli UB e UL.

const _yPerm = "R U' R' U' R U R' F' R U R' U' R' F R";
const _parity = "R U' R' U' R U R D R' U' R D' R' U2 R' U'";

/// Le mosse come testo: `R U R'`.
String _text(List<Move> moves) => moves.join(' ');

/// I nomi degli sticker, per confrontare insiemi di posti.
Set<String> _names(Iterable<Object> stickers) {
  return {for (final sticker in stickers) sticker.toString()};
}

void main() {
  late List<TutorialStep> steps;
  late SolutionPlanner planner;

  setUp(() {
    steps = ContentService().tutorialSteps;
    planner = SolutionPlanner(
      scheme: LetterScheme.speffz,
      orientation: Orientation.standard,
    );
  });

  group('elenco dei passi', () {
    test("ce ne è uno per ogni argomento, nell'ordine dell'enum", () {
      expect(steps.map((step) => step.topic), TutorialTopic.values);
      expect(steps, hasLength(10));
    });

    test('si calcola una volta sola', () {
      final service = ContentService();

      expect(identical(service.tutorialSteps, service.tutorialSteps), isTrue);
    });

    test('non si può modificare', () {
      expect(() => steps.removeLast(), throwsUnsupportedError);
    });

    test('due servizi danno gli stessi passi', () {
      final other = ContentService().tutorialSteps;

      for (var i = 0; i < steps.length; i++) {
        expect(other[i].topic, steps[i].topic);
        expect(other[i].start, steps[i].start);
        expect(other[i].moves, steps[i].moves);
      }
    });
  });

  group('primo esempio (pari)', () {
    test('il primo passo mostra il cubo risolto, senza mosse', () {
      expect(steps[0].start.isSolved, isTrue);
      expect(steps[0].moves, isEmpty);
      expect(steps[0].parts, isEmpty);
    });

    test("il secondo passo mostra lo stato dell'esempio, senza mosse", () {
      expect(steps[1].start.isSolved, isFalse);
      expect(steps[1].moves, isEmpty);
    });

    test('i passi da 1 a 6 si concatenano', () {
      for (var i = 2; i <= 6; i++) {
        expect(steps[i].start, steps[i - 1].end, reason: 'passo $i');
      }
    });

    test("solo l'ultimo passo lascia il cubo risolto", () {
      expect(steps[0].end.isSolved, isTrue);
      for (var i = 1; i <= 5; i++) {
        expect(steps[i].end.isSolved, isFalse, reason: 'passo $i');
      }
      expect(steps[6].end.isSolved, isTrue);
    });

    test('le lettere sono la memo dello stato di partenza', () {
      final state = steps[1].start;

      expect(planner.edgeMemo(state), ['L', 'R']);
      expect(planner.cornerMemo(state), ['W', 'D']);
      expect(planner.needsParity(state), isFalse);
      for (var i = 0; i <= 6; i++) {
        expect(steps[i].edgeMemo, ['L', 'R'], reason: 'passo $i');
        expect(steps[i].cornerMemo, ['W', 'D'], reason: 'passo $i');
      }
    });

    test("il setup è L' e porta lo sticker nel bersaglio", () {
      expect(_text(steps[2].moves), "L'");
      expect(steps[2].parts, hasLength(1));
      expect(steps[2].parts.single.kind, BlockKind.edge);
      expect(steps[2].parts.single.part, BlockPart.setup);
      expect(steps[2].parts.single.letter, 'L');
    });

    test('lo scambio è la T-perm completa', () {
      expect(_text(steps[3].moves), tPermNotation);
      expect(steps[3].parts.single.part, BlockPart.algorithm);
      expect(steps[3].parts.single.letter, 'L');
    });

    test("l'annullamento del setup è L", () {
      expect(_text(steps[4].moves), 'L');
      expect(steps[4].parts.single.part, BlockPart.undo);
      expect(steps[4].parts.single.letter, 'L');
    });

    test('la seconda lettera degli spigoli è un blocco intero', () {
      expect(_text(steps[5].moves), "L $tPermNotation L'");
      expect(steps[5].parts.map((part) => part.part), [
        BlockPart.setup,
        BlockPart.algorithm,
        BlockPart.undo,
      ]);
      expect(steps[5].parts.map((part) => part.letter).toSet(), {'R'});
      expect(steps[5].parts.map((part) => part.kind).toSet(), {BlockKind.edge});
    });

    test('gli angoli sono due blocchi interi con la Y-perm ridotta', () {
      expect(_text(steps[6].moves), "D' $_yPerm D F2 $_yPerm F2");
      expect(steps[6].parts, hasLength(6));
      expect(steps[6].parts.map((part) => part.kind).toSet(), {
        BlockKind.corner,
      });
      expect(steps[6].parts.map((part) => part.letter), [
        'W',
        'W',
        'W',
        'D',
        'D',
        'D',
      ]);
    });

    test('le mosse sono quelle delle sequenze del pianificatore', () {
      expect(
        steps[2].moves + steps[3].moves + steps[4].moves,
        planner.edgeSequence('L').cubeMoves,
      );
      expect(steps[5].moves, planner.edgeSequence('R').cubeMoves);
      expect(steps[6].moves, [
        ...planner.cornerSequence('W').cubeMoves,
        ...planner.cornerSequence('D').cubeMoves,
      ]);
    });

    test('gli sticker evidenziati sono buffer, bersaglio e lettere', () {
      // Il setup parte dallo sticker della lettera, che arriva nel bersaglio;
      // l'annullamento parte dal bersaglio, che arriva al posto della lettera.
      expect(steps[0].highlightedEdges, [edgeSticker('UR')]);
      expect(steps[0].highlightedCorners, [cornerSticker('LBU')]);
      expect(steps[1].highlightedEdges, [
        edgeSticker('UR'),
        edgeSticker('FL'),
        edgeSticker('BL'),
      ]);
      expect(steps[1].highlightedCorners, [
        cornerSticker('LBU'),
        cornerSticker('DRB'),
        cornerSticker('UFL'),
      ]);
      expect(steps[2].highlightedEdges, [edgeSticker('FL')]);
      expect(steps[3].highlightedEdges, [edgeSticker('UR'), edgeSticker('UL')]);
      expect(steps[4].highlightedEdges, [edgeSticker('UL')]);
      expect(steps[5].highlightedEdges, [edgeSticker('UR'), edgeSticker('BL')]);
      expect(steps[6].highlightedCorners, [
        cornerSticker('LBU'),
        cornerSticker('DRB'),
      ]);
    });

    test('nei passi degli spigoli non si evidenziano angoli', () {
      for (var i = 2; i <= 5; i++) {
        expect(steps[i].highlightedCorners, isEmpty, reason: 'passo $i');
      }
      expect(steps[6].highlightedEdges, isEmpty);
    });

    test('il passo della memo evidenzia il buffer e i posti della memo', () {
      // Gli sticker toccati dal ciclo: il buffer e il posto di ogni lettera,
      // cioè UR, FL e BL per gli spigoli (B, L, R) e LBU, DRB e UFL per gli
      // angoli (E, W, D).
      final step = steps[1];

      expect(step.highlightedEdges, hasLength(1 + step.edgeMemo.length));
      expect(step.highlightedCorners, hasLength(1 + step.cornerMemo.length));
      expect(step.highlightedEdges.first, edgeSticker('UR'));
      expect(step.highlightedCorners.first, cornerSticker('LBU'));
    });
  });

  group('secondo esempio (dispari)', () {
    test('parte da due scambi con il buffer e chiede la parità', () {
      final state = steps[7].start;

      expect(planner.edgeMemo(state), ['L']);
      expect(planner.cornerMemo(state), ['W']);
      expect(planner.needsParity(state), isTrue);
      for (var i = 7; i <= 9; i++) {
        expect(steps[i].edgeMemo, ['L'], reason: 'passo $i');
        expect(steps[i].cornerMemo, ['W'], reason: 'passo $i');
      }
    });

    test('gli effetti collaterali sono una lettera degli spigoli intera', () {
      expect(_text(steps[7].moves), "L' $tPermNotation L");
      expect(steps[7].parts, hasLength(3));
      expect(steps[7].parts.map((part) => part.letter).toSet(), {'L'});
      expect(steps[7].end.isSolved, isFalse);
    });

    test('la parità è la sola Ra-perm, senza lettera', () {
      expect(_text(steps[8].moves), _parity);
      expect(steps[8].parts, hasLength(1));
      expect(steps[8].parts.single.kind, BlockKind.parity);
      expect(steps[8].parts.single.part, BlockPart.algorithm);
      expect(steps[8].parts.single.letter, isNull);
      expect(steps[8].end.isSolved, isFalse);
    });

    test('il passo finale è la lettera degli angoli e risolve il cubo', () {
      expect(_text(steps[9].moves), "D' $_yPerm D");
      expect(steps[9].parts, hasLength(3));
      expect(steps[9].parts.map((part) => part.letter).toSet(), {'W'});
      expect(steps[9].parts.map((part) => part.kind).toSet(), {
        BlockKind.corner,
      });
      expect(steps[9].end.isSolved, isTrue);
    });

    test('i passi si concatenano', () {
      expect(steps[8].start, steps[7].end);
      expect(steps[9].start, steps[8].end);
    });

    test('le mosse sono quelle del pianificatore', () {
      expect(steps[7].moves, planner.edgeSequence('L').cubeMoves);
      expect(steps[8].moves, planner.paritySequences().first.cubeMoves);
      expect(steps[9].moves, planner.cornerSequence('W').cubeMoves);
    });

    test('si evidenziano i pezzi toccati dagli effetti fissi', () {
      const corners = {'UBR', 'BRU', 'RUB', 'URF', 'RFU', 'FUR'};

      expect(_names(steps[7].highlightedCorners), corners);
      expect(_names(steps[8].highlightedCorners), corners);
      expect(_names(steps[8].highlightedEdges), {'UB', 'BU', 'UL', 'LU'});
    });

    test('il passo degli effetti collaterali evidenzia due spigoli', () {
      // Gli sticker che la T-perm scambia: il buffer e quello che sta nel
      // posto della lettera, che il setup porta nel bersaglio.
      expect(steps[7].highlightedEdges, [edgeSticker('UR'), edgeSticker('FL')]);
    });

    test('il passo finale evidenzia due spigoli interi e due angoli', () {
      // I due spigoli che la Y-perm ridotta scambia senza volerlo, interi, e
      // i due sticker degli angoli che scambia: il buffer e quello che sta
      // nel posto della lettera.
      expect(_names(steps[9].highlightedEdges), {'UB', 'BU', 'UL', 'LU'});
      expect(steps[9].highlightedCorners, [
        cornerSticker('LBU'),
        cornerSticker('DRB'),
      ]);
    });

    test('le parti del passo finale non scelgono altri sticker', () {
      // Gli sticker si scelgono una volta sola, all'inizio del passo, e si
      // seguono fino alla fine.
      for (final part in steps[9].parts) {
        expect(part.hasHighlight, isFalse);
      }
      for (final part in steps[7].parts) {
        expect(part.hasHighlight, isFalse);
      }
    });
  });

  group('scramble dei passi', () {
    test('il primo passo mostra il cubo risolto, senza scramble', () {
      expect(steps[0].scramble, isNull);
      expect(steps[0].start.isSolved, isTrue);
    });

    test('dal secondo al settimo passo si risolve lo scramble 1', () {
      for (var i = 1; i <= 6; i++) {
        expect(steps[i].scramble, 1, reason: 'passo $i');
      }
    });

    test('gli ultimi tre passi risolvono lo scramble 2', () {
      for (var i = 7; i <= 9; i++) {
        expect(steps[i].scramble, 2, reason: 'passo $i');
      }
    });

    test('lo scramble 1 finisce risolto e il 2 parte mescolato', () {
      expect(steps[6].end.isSolved, isTrue);
      expect(steps[7].start.isSolved, isFalse);
    });
  });
}
