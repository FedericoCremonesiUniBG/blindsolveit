import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/use_cases/block_segmenter.dart';

import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';

// I valori attesi vengono da un modello indipendente in Python, che calcola
// le cancellazioni nel prodotto libero dei giri delle tre coppie di facce
// opposte (forma normale) e cerca i confini sulle mosse osservate. Il modello
// ha provato anche oltre 4000 solve casuali, fino a 14 blocchi di Old Pochmann
// con le scorciatoie e la parità, in tutte le 24 orientazioni e con più stili
// di cancellazione: ogni blocco è stato riconosciuto e nessun tratto è
// rimasto fuori.

/// Y-perm senza la prima e l'ultima mossa, per gli angoli di Old Pochmann.
const _yPerm = "R U' R' U' R U R' F' R U R' U' R' F R";

/// L'immagine allo specchio della T-perm, un terzo blocco di prova.
const _mirrorTPerm = "L' U' L U L F' L2 U L U L' U' L F";

/// L'esempio di una cancellazione: la prima sequenza finisce con `R'` e la
/// seconda comincia con `R`.
const _first = "R U R' U R U2 R'";
const _second = "R D R'";

BlockPattern _pattern(
  String letter,
  String notation, {
  BlockKind kind = BlockKind.edge,
}) => BlockPattern(kind: kind, letter: letter, moves: readMoves(notation));

RecognizedBlock _block(
  String letter,
  int start,
  int end, {
  BlockKind kind = BlockKind.edge,
}) => RecognizedBlock(start: start, end: end, kind: kind, letter: letter);

UnrecognizedStretch _stretch(int start, int end) =>
    UnrecognizedStretch(start: start, end: end);

/// Le mosse dei blocchi in notazione, di fila, come quarti di giro.
List<Move> _run(List<String> notations) => [
  for (final notation in notations) ...quarterTurns(readMoves(notation)),
];

List<Move> _without(List<Move> moves, int index) => [
  ...moves.sublist(0, index),
  ...moves.sublist(index + 1),
];

List<Move> _with(List<Move> moves, int index, Move move) => [
  ...moves.sublist(0, index),
  move,
  ...moves.sublist(index),
];

List<Move> _replaced(List<Move> moves, int index, Move move) => [
  ...moves.sublist(0, index),
  move,
  ...moves.sublist(index + 1),
];

void main() {
  final cancelling = BlockSegmenter([
    _pattern('P', _first),
    _pattern('Q', _second),
  ], maxCancelled: 2);

  group('BlockSegmenter: blocchi di fila', () {
    test('senza mosse non ci sono tratti', () {
      expect(cancelling.segment(const []), isEmpty);
    });

    test('un blocco intero', () {
      expect(cancelling.segment(_run([_first])), [_block('P', 0, 8)]);
    });

    test("due blocchi uno dopo l'altro", () {
      // R' e R si disfano anche se l'utente le esegue: la forma normale le
      // cancella lo stesso, e il confine resta al posto giusto.
      expect(cancelling.segment(_run([_first, _second])), [
        _block('P', 0, 8),
        _block('Q', 8, 11),
      ]);
    });

    test('lo stesso blocco può comparire più volte', () {
      expect(cancelling.segment(_run([_second, _first, _second])), [
        _block('Q', 0, 3),
        _block('P', 3, 11),
        _block('Q', 11, 14),
      ]);
    });

    test('i tratti cominciano da zero e arrivano alla fine, senza buchi', () {
      final observed = _run([_first, _second, _first]);
      final segments = cancelling.segment(observed);

      expect(segments.first.start, 0);
      expect(segments.last.end, observed.length);
      for (var i = 1; i < segments.length; i++) {
        expect(segments[i].start, segments[i - 1].end);
      }
    });
  });

  group('BlockSegmenter: cancellazioni', () {
    test('la cancellazione tra due blocchi di fila', () {
      // R U R' U R U2 R' e poi R D R' diventano R U R' U R U2 D R': l'ultima
      // mossa della prima sequenza e la prima della seconda si cancellano, e
      // restano sette mosse per P e due per Q.
      expect(cancelling.segment(readMoves("R U R' U R U U D R'")), [
        _block('P', 0, 7),
        _block('Q', 7, 9),
      ]);
    });

    test('lo stesso con il mezzo giro eseguito in senso antiorario', () {
      expect(cancelling.segment(readMoves("R U R' U R U' U' D R'")), [
        _block('P', 0, 7),
        _block('Q', 7, 9),
      ]);
    });

    test("R2 e poi R fanno R', a cavallo dei due blocchi", () {
      // U R2 e poi R U' L: il mezzo giro e il quarto di giro sulla stessa
      // faccia si sommano.
      final merging = BlockSegmenter([
        _pattern('X', 'U R2'),
        _pattern('Y', "R U' L"),
      ], maxCancelled: 2);

      expect(merging.segment(readMoves("U R' U' L")), [
        _block('X', 0, 2),
        _block('Y', 2, 4),
      ]);
      expect(merging.segment(readMoves("U R R R U' L")), [
        _block('X', 0, 3),
        _block('Y', 3, 6),
      ]);
    });

    test('con zero sillabe cancellabili la cancellazione non si riconosce', () {
      final strict = BlockSegmenter([
        _pattern('P', _first),
        _pattern('Q', _second),
      ], maxCancelled: 0);

      expect(strict.segment(readMoves("R U R' U R U U D R'")), [
        _stretch(0, 9),
      ]);
    });

    test('maxCancelled non può essere negativo', () {
      expect(
        () => BlockSegmenter(const [], maxCancelled: -1),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('BlockSegmenter: mezzi giri', () {
    test('un mezzo giro arriva come due quarti di giro in ogni verso', () {
      final segmenter = BlockSegmenter([
        _pattern('H', "F R2 U'"),
      ], maxCancelled: 2);

      expect(segmenter.segment(readMoves("F R R U'")), [_block('H', 0, 4)]);
      expect(segmenter.segment(readMoves("F R' R' U'")), [_block('H', 0, 4)]);
    });
  });

  group('BlockSegmenter: tipo, lettera, variante e scorciatoia', () {
    test('passano dal blocco cercato al blocco riconosciuto', () {
      final segmenter = BlockSegmenter([
        BlockPattern(
          kind: BlockKind.parity,
          variant: 1,
          moves: readMoves("R U R' U'"),
        ),
        BlockPattern(
          kind: BlockKind.edge,
          letter: 'A',
          variant: 1,
          isShortcut: true,
          moves: readMoves("F D F' D'"),
        ),
      ], maxCancelled: 1);

      expect(segmenter.segment(readMoves("R U R' U' F D F' D'")), [
        const RecognizedBlock(
          start: 0,
          end: 4,
          kind: BlockKind.parity,
          variant: 1,
        ),
        const RecognizedBlock(
          start: 4,
          end: 8,
          kind: BlockKind.edge,
          letter: 'A',
          variant: 1,
          isShortcut: true,
        ),
      ]);
    });
  });

  group('BlockSegmenter: un errore in mezzo', () {
    final segmenter = BlockSegmenter([
      _pattern('A', tPermNotation),
      _pattern('B', _yPerm, kind: BlockKind.corner),
      _pattern('C', _mirrorTPerm),
    ], maxCancelled: 3);
    // Cinque blocchi di 15 mosse ciascuno: A B C A B.
    final clean = _run([
      tPermNotation,
      _yPerm,
      _mirrorTPerm,
      tPermNotation,
      _yPerm,
    ]);

    RecognizedBlock a(int start, int end) => _block('A', start, end);
    RecognizedBlock b(int start, int end) =>
        _block('B', start, end, kind: BlockKind.corner);

    test('senza errori ogni blocco è riconosciuto', () {
      expect(segmenter.segment(clean), [
        a(0, 15),
        b(15, 30),
        _block('C', 30, 45),
        a(45, 60),
        b(60, 75),
      ]);
    });

    test('con una mossa in meno il blocco colpito non è riconosciuto', () {
      expect(segmenter.segment(_without(clean, 33)), [
        a(0, 15),
        b(15, 30),
        _stretch(30, 44),
        a(44, 59),
        b(59, 74),
      ]);
    });

    test('con una mossa in più il blocco colpito non è riconosciuto', () {
      final observed = _with(clean, 33, const Move(Face.up, Turn.clockwise));

      expect(segmenter.segment(observed), [
        a(0, 15),
        b(15, 30),
        _stretch(30, 46),
        a(46, 61),
        b(61, 76),
      ]);
    });

    test('con una mossa sbagliata il blocco colpito non è riconosciuto', () {
      final observed = _replaced(
        clean,
        35,
        const Move(Face.down, Turn.clockwise),
      );

      expect(segmenter.segment(observed), [
        a(0, 15),
        b(15, 30),
        _stretch(30, 45),
        a(45, 60),
        b(60, 75),
      ]);
    });

    test('un errore nel primo blocco lascia riconosciuti gli altri', () {
      expect(segmenter.segment(_without(clean, 3)), [
        _stretch(0, 14),
        b(14, 29),
        _block('C', 29, 44),
        a(44, 59),
        b(59, 74),
      ]);
    });

    test("un errore nell'ultimo blocco lascia riconosciuti gli altri", () {
      expect(segmenter.segment(_without(clean, 70)), [
        a(0, 15),
        b(15, 30),
        _block('C', 30, 45),
        a(45, 60),
        _stretch(60, 74),
      ]);
    });

    test('una mossa in più prima o dopo tutto resta un tratto da sola', () {
      const extra = Move(Face.up, Turn.clockwise);

      expect(segmenter.segment([...clean, extra]).last, _stretch(75, 76));
      expect(segmenter.segment([extra, ...clean]).first, _stretch(0, 1));
    });

    test('mosse che non sono blocchi sono un solo tratto non riconosciuto', () {
      expect(segmenter.segment(readMoves("U R U'")), [_stretch(0, 3)]);
      expect(segmenter.segment(readMoves('U')), [_stretch(0, 1)]);
    });

    test('mosse che si annullano tutte sono un tratto non riconosciuto', () {
      expect(segmenter.segment(readMoves("R R'")), [_stretch(0, 2)]);
    });
  });
}
