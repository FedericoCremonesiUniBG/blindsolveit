import 'dart:math' show min;

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

/// Dice in quale parte ha sbagliato l'utente in un tratto di mosse che non è
/// nessun blocco, confrontandolo con le mosse della lettera che doveva
/// eseguire.
///
/// Il blocco di una lettera ha tre parti: il setup, l'algoritmo di scambio e
/// l'annullamento del setup. Il tratto e il blocco atteso si confrontano come
/// quarti di giro (come li comunica il cubo) con la distanza di edit di
/// Levenshtein: ogni mossa sbagliata, mancante o in più dentro il blocco
/// costa 1. Ogni differenza si attribuisce alla parte del blocco in cui cade:
///
/// - una mossa sbagliata o mancante è della parte della mossa attesa;
/// - una mossa in più dentro una parte è di quella parte, e tra due parti
///   diverse può essere dell'una o dell'altra, quindi si danno tutte e due;
/// - le mosse prima e dopo il blocco non costano e non si attribuiscono: ai
///   bordi il tratto può contenere mosse delle lettere vicine, che il
///   segmentatore riunisce al tratto quando non sono complete.
///
/// Se più confronti hanno lo stesso costo minimo le cause sono l'unione di
/// quelle di tutti, perché le sole mosse non distinguono. Il setup e il suo
/// annullamento sono la causa `setupExecution`, l'algoritmo è
/// `algorithmExecution`. Se ci sono errori in tutte e due le parti, o se non
/// si distingue, si danno tutte e due le cause.
///
/// Per gli spigoli con scorciatoie (in Speffz le J-perm per A e per C) il
/// confronto è con la variante più vicina al tratto: le scorciatoie non hanno
/// setup, e un errore nel loro algoritmo non va al setup.
///
/// Un mezzo giro arriva dal cubo come due quarti di giro uguali, orari o
/// antiorari: nei confronti i due versi sono equivalenti.
///
/// Limiti: a parità di distanza vince la prima variante (la principale prima
/// delle scorciatoie). Le mosse che mancano agli estremi del blocco possono
/// essere cancellazioni con le lettere vicine, che il confronto conta come
/// errori del setup. Se la lettera eseguita era un'altra e anche le sue mosse
/// sono sbagliate, il tratto si confronta lo stesso con la lettera attesa: le
/// mosse non dicono quale delle due cose è successa.
final class StretchDiagnoser {
  const StretchDiagnoser();

  /// Le cause dell'errore nelle mosse [moves] del tratto, per la [letter] di
  /// tipo [kind] che l'utente doveva eseguire, in ordine di [ErrorCause]
  /// (prima il setup, poi l'algoritmo). Non è mai vuota.
  ///
  /// Le [moves] sono nella forma del cubo. Se [letter] non ha un blocco (è uno
  /// sticker del buffer), o se il tratto coincide con il blocco atteso, non
  /// si sa quale parte è sbagliata: le cause sono tutte e due.
  List<ErrorCause> diagnose({
    required SolutionPlanner planner,
    required BlockKind kind,
    required String letter,
    required List<Move> moves,
  }) {
    final observed = _quarterTurns(moves);
    Set<ErrorCause>? blamed;
    var bestDistance = 0;
    for (final expected in _variantsOf(planner, kind, letter)) {
      final (distance, found) = _align(expected, observed);
      if (blamed == null || distance < bestDistance) {
        blamed = found;
        bestDistance = distance;
      }
    }
    final causes = blamed == null || blamed.isEmpty ? _both : blamed;
    return [
      for (final cause in ErrorCause.values)
        if (causes.contains(cause)) cause,
    ];
  }

  static const Set<ErrorCause> _both = {
    ErrorCause.setupExecution,
    ErrorCause.algorithmExecution,
  };

  /// Un costo che nessun percorso raggiunge: vieta un passo.
  static const int _unreachable = 1 << 30;

  /// Le mosse attese per la [letter]: il blocco con setup, algoritmo e
  /// annullamento, e per gli spigoli le scorciatoie. Nessuna se la lettera non
  /// ha un setup (è uno sticker del buffer).
  List<List<_Expected>> _variantsOf(
    SolutionPlanner planner,
    BlockKind kind,
    String letter,
  ) {
    final manager = planner.setupMoves;
    final isEdge = kind == BlockKind.edge;
    final setup = isEdge
        ? manager.edgeSetup(letter)
        : manager.cornerSetup(letter);
    if (setup == null) {
      return const [];
    }
    final algorithm = isEdge ? manager.edgeAlgorithm : manager.cornerAlgorithm;
    final shortcuts = isEdge
        ? manager.edgeShortcuts(letter)
        : const <SetupAlgorithm>[];
    return [
      _expectedOf(planner.orientation, [
        (setup, ErrorCause.setupExecution),
        (algorithm, ErrorCause.algorithmExecution),
        (setup.inverse, ErrorCause.setupExecution),
      ]),
      for (final shortcut in shortcuts)
        _expectedOf(planner.orientation, [
          (shortcut, ErrorCause.algorithmExecution),
        ]),
    ];
  }

  /// I quarti di giro delle [parts] eseguite una dopo l'altra con il cubo
  /// tenuto in [start], ognuno con la causa della sua parte.
  ///
  /// Le parti si convertono insieme perché le wide e le rotazioni di una
  /// cambiano i nomi delle facce nelle seguenti (vedi [MoveSequence]).
  List<_Expected> _expectedOf(
    Orientation start,
    List<(SetupAlgorithm, ErrorCause)> parts,
  ) {
    final sequence = MoveSequence([
      for (final (part, _) in parts) ...part.moves,
    ], start: start);
    final expected = <_Expected>[];
    var step = 0;
    for (final (part, cause) in parts) {
      for (var i = 0; i < part.moves.length; i++) {
        for (final move in sequence.cubeMovesByStep[step]) {
          final isHalf = move.turn == Turn.half;
          final quarter = isHalf ? Move(move.face, Turn.clockwise) : move;
          expected.add(_Expected(quarter, cause, isHalf: isHalf));
          if (isHalf) {
            expected.add(_Expected(quarter, cause, isHalf: true));
          }
        }
        step++;
      }
    }
    return expected;
  }

  /// Le [moves] come quarti di giro: un mezzo giro sono due quarti orari.
  List<Move> _quarterTurns(List<Move> moves) {
    return [
      for (final move in moves)
        if (move.turn == Turn.half) ...[
          Move(move.face, Turn.clockwise),
          Move(move.face, Turn.clockwise),
        ] else
          move,
    ];
  }

  /// La distanza di edit tra le mosse [expected] e quelle [observed], con le
  /// mosse osservate prima e dopo il blocco gratis, e l'unione delle cause
  /// delle differenze di tutti i confronti di costo minimo.
  ///
  /// `forward[i][j]` è il costo minimo per arrivare al punto in cui le prime
  /// `i` mosse attese sono confrontate con le prime `j` osservate (le mosse
  /// osservate prima del blocco non costano), e `backward[i][j]` quello per
  /// finire da lì. Un passo sta su un percorso di costo minimo quando il costo
  /// per arrivarci, il suo e quello per finire si sommano al minimo.
  (int, Set<ErrorCause>) _align(List<_Expected> expected, List<Move> observed) {
    final rows = expected.length;
    final columns = observed.length;
    final forward = [
      for (var i = 0; i <= rows; i++) List<int>.filled(columns + 1, 0),
    ];
    for (var i = 1; i <= rows; i++) {
      forward[i][0] = i;
      for (var j = 1; j <= columns; j++) {
        // Dopo l'ultima mossa attesa le mosse osservate sono gratis: non si
        // contano come mosse in più.
        final extra = i < rows ? forward[i][j - 1] + 1 : _unreachable;
        forward[i][j] = min(
          forward[i - 1][j - 1] + _mismatch(expected[i - 1], observed[j - 1]),
          min(forward[i - 1][j] + 1, extra),
        );
      }
    }
    final backward = [
      for (var i = 0; i <= rows; i++) List<int>.filled(columns + 1, 0),
    ];
    for (var i = rows - 1; i >= 0; i--) {
      for (var j = columns; j >= 0; j--) {
        var best = backward[i + 1][j] + 1;
        if (j < columns) {
          best = min(
            best,
            _mismatch(expected[i], observed[j]) + backward[i + 1][j + 1],
          );
          // Prima della prima mossa attesa le mosse osservate sono gratis.
          if (i > 0) {
            best = min(best, backward[i][j + 1] + 1);
          }
        }
        backward[i][j] = best;
      }
    }
    final optimum = [for (var j = 0; j <= columns; j++) backward[0][j]]
        .reduce(min);

    final blamed = <ErrorCause>{};
    for (var i = 0; i <= rows; i++) {
      for (var j = 0; j <= columns; j++) {
        final here = forward[i][j];
        if (here + backward[i][j] != optimum) {
          continue;
        }
        if (i < rows) {
          final cause = expected[i].cause;
          // La mossa attesa manca.
          if (here + 1 + backward[i + 1][j] == optimum) {
            blamed.add(cause);
          }
          // La mossa osservata è sbagliata.
          if (j < columns &&
              _mismatch(expected[i], observed[j]) == 1 &&
              here + 1 + backward[i + 1][j + 1] == optimum) {
            blamed.add(cause);
          }
        }
        // Una mossa in più tra due mosse attese: dell'una o dell'altra parte.
        if (i > 0 &&
            i < rows &&
            j < columns &&
            here + 1 + backward[i][j + 1] == optimum) {
          blamed.add(expected[i - 1].cause);
          blamed.add(expected[i].cause);
        }
      }
    }
    return (optimum, blamed);
  }

  /// 0 se la mossa [observed] è quella attesa, 1 altrimenti. Un mezzo giro
  /// atteso vale con tutti e due i versi.
  int _mismatch(_Expected expected, Move observed) {
    if (observed.face != expected.move.face) {
      return 1;
    }
    return expected.isHalf || observed.turn == expected.move.turn ? 0 : 1;
  }
}

/// Un quarto di giro atteso, con la causa dell'errore se manca o è sbagliato.
final class _Expected {
  const _Expected(this.move, this.cause, {required this.isHalf});

  /// La mossa, sempre un quarto di giro.
  final Move move;

  /// La causa di un errore in questa mossa: il setup (o il suo annullamento)
  /// o l'algoritmo.
  final ErrorCause cause;

  /// Vero se la mossa è metà di un mezzo giro, che vale con tutti e due i
  /// versi.
  final bool isHalf;
}
