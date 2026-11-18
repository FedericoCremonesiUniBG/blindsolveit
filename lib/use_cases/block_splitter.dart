import 'dart:math' show min;

import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/use_cases/block_segmenter.dart';

/// Una mossa del modello di un blocco, già nella forma in cui il cubo la
/// comunica, con la parte del blocco a cui appartiene.
typedef _Step = ({Move move, bool isHalf, BlockPart part});

/// Divide le mosse osservate di un blocco riconosciuto nelle sue tre parti:
/// setup, algoritmo e annullamento del setup.
///
/// Il segmentatore trova un blocco anche quando non coincide mossa per mossa
/// con il modello: due blocchi vicini possono annullarsi sul confine, e il
/// cubo comunica solo quarti di giro, per cui un mezzo giro del modello
/// arriva come due quarti, in un verso o nell'altro. Per questo non basta
/// tagliare le mosse osservate alle lunghezze del modello.
///
/// Si allineano le mosse osservate a quelle del modello, con i mezzi giri già
/// divisi in due quarti (distanza di modifica: un accoppiamento giusto non
/// costa, ogni mossa saltata, in più o sbagliata costa 1), e ogni mossa
/// osservata prende la parte della mossa del modello a cui è accoppiata. Una
/// mossa osservata senza accoppiamento prende la parte della mossa osservata
/// che la precede, o di quella che la segue se è la prima.
class BlockSplitter {
  const BlockSplitter();

  /// Le parti delle mosse [observed], che il segmentatore ha riconosciuto
  /// come il blocco [pattern].
  ///
  /// La somma delle tre parti è sempre il numero delle mosse osservate. Se le
  /// mosse sono quelle del modello, le parti sono quelle del modello. Con
  /// [observed] vuoto tutte le parti sono vuote.
  BlockSplit split(BlockPattern pattern, List<Move> observed) {
    final steps = _stepsOf(pattern);
    final parts = _partsOf(steps, _alignedSteps(steps, observed));
    var setup = 0;
    var algorithm = 0;
    var undo = 0;
    for (final part in parts) {
      switch (part) {
        case BlockPart.setup:
          setup++;
        case BlockPart.algorithm:
          algorithm++;
        case BlockPart.undo:
          undo++;
      }
    }
    return BlockSplit(setup: setup, algorithm: algorithm, undo: undo);
  }

  /// Le mosse del modello come le comunica il cubo: ogni mezzo giro diventa
  /// due passi, che si accoppiano a un quarto di giro in uno dei due versi.
  List<_Step> _stepsOf(BlockPattern pattern) {
    final steps = <_Step>[];
    for (var index = 0; index < pattern.moves.length; index++) {
      final move = pattern.moves[index];
      final part = _partOf(pattern, index);
      final isHalf = move.turn == Turn.half;
      for (var copy = 0; copy < (isHalf ? 2 : 1); copy++) {
        steps.add((move: move, isHalf: isHalf, part: part));
      }
    }
    return steps;
  }

  BlockPart _partOf(BlockPattern pattern, int index) {
    if (index < pattern.setupLength) {
      return BlockPart.setup;
    }
    if (index >= pattern.moves.length - pattern.undoLength) {
      return BlockPart.undo;
    }
    return BlockPart.algorithm;
  }

  /// Se la mossa [observed] è quella che il passo [step] si aspetta: la
  /// stessa mossa, o almeno la stessa faccia se il passo è metà di un mezzo
  /// giro, di cui il cubo non dice il verso.
  bool _pairs(_Step step, Move observed) =>
      step.isHalf ? step.move.face == observed.face : step.move == observed;

  /// Per ogni mossa di [observed], il posto del passo di [steps] a cui è
  /// accoppiata, o null se non ne ha.
  List<int?> _alignedSteps(List<_Step> steps, List<Move> observed) {
    final cost = [
      for (var i = 0; i <= steps.length; i++)
        List<int>.filled(observed.length + 1, 0),
    ];
    for (var i = 1; i <= steps.length; i++) {
      cost[i][0] = i;
    }
    for (var j = 1; j <= observed.length; j++) {
      cost[0][j] = j;
    }
    // Il costo di allineare i primi i passi e le prime j mosse osservate
    // accoppiando gli ultimi due (i e j contano da 1).
    int paired(int i, int j) =>
        cost[i - 1][j - 1] + (_pairs(steps[i - 1], observed[j - 1]) ? 0 : 1);
    for (var i = 1; i <= steps.length; i++) {
      for (var j = 1; j <= observed.length; j++) {
        final skipped = cost[i - 1][j] + 1;
        final added = cost[i][j - 1] + 1;
        cost[i][j] = min(paired(i, j), min(skipped, added));
      }
    }
    final aligned = List<int?>.filled(observed.length, null);
    var row = steps.length;
    var column = observed.length;
    while (row > 0 || column > 0) {
      if (row > 0 && column > 0 && cost[row][column] == paired(row, column)) {
        aligned[column - 1] = row - 1;
        row--;
        column--;
      } else if (row > 0 && cost[row][column] == cost[row - 1][column] + 1) {
        row--;
      } else {
        column--;
      }
    }
    return aligned;
  }

  /// La parte di ogni mossa osservata, dato il suo accoppiamento.
  List<BlockPart> _partsOf(List<_Step> steps, List<int?> aligned) {
    final parts = List<BlockPart?>.filled(aligned.length, null);
    BlockPart? previous;
    for (var j = 0; j < aligned.length; j++) {
      final index = aligned[j];
      previous = index == null ? previous : steps[index].part;
      parts[j] = previous;
    }
    // Le mosse senza accoppiamento prima della prima accoppiata prendono la
    // parte di questa. Senza nessuna mossa accoppiata sono tutte
    // dell'algoritmo.
    BlockPart? next;
    for (var j = aligned.length - 1; j >= 0; j--) {
      final index = aligned[j];
      next = index == null ? next : steps[index].part;
      parts[j] ??= next;
    }
    return [for (final part in parts) part ?? BlockPart.algorithm];
  }
}
