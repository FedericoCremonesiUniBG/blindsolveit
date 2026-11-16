import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

/// Cerca l'evidenza di un +2: l'ultima mossa dell'esecuzione in più o
/// mancante.
///
/// Un +2 è un cubo a una sola mossa di faccia dal risolto. Se il cubo era
/// risolto da una a tre mosse prima della fine, l'utente ha fatto una mossa
/// in più (due quarti di giro se è un mezzo giro, tre se sono tre quarti di
/// giro della stessa faccia): le mosse dopo quel punto sono in più.
/// Altrimenti si è fermato troppo presto, e la mossa che manca è quella che
/// dal cubo com'è finito lo risolve.
final class PlusTwoInspector {
  const PlusTwoInspector();

  /// Quante mosse prima della fine il cubo può essere stato risolto perché le
  /// mosse dopo siano in più: un mezzo giro arriva come due quarti di giro, e
  /// tre quarti di giro della stessa faccia sono un quarto dall'altra parte.
  static const _maxExtraMoves = 3;

  /// L'evidenza del +2 di un'esecuzione di [moves] (nella forma del cubo) che
  /// parte da [scrambled], con il cubo tenuto come dice [orientation].
  ///
  /// Dà null se il cubo non finisce a una mossa di faccia dal risolto: con un
  /// successo o un DNF non c'è niente da evidenziare.
  PlusTwoEvidence? inspect({
    required CubeState scrambled,
    required List<Move> moves,
    required Orientation orientation,
  }) {
    final states = <CubeState>[scrambled];
    for (final move in moves) {
      states.add(states.last.apply(move));
    }
    final end = states.last;
    final correction = _correctionOf(end);
    if (correction == null) {
      return null;
    }
    final userCorrection = orientation.writtenFor(correction);
    for (var back = 1; back <= _maxExtraMoves; back++) {
      final at = moves.length - back;
      if (at >= 0 && states[at].isSolved) {
        return PlusTwoEvidence(
          kind: PlusTwoKind.extraMoves,
          firstMove: at,
          endMove: moves.length,
          correction: correction,
          userCorrection: userCorrection,
        );
      }
    }
    return PlusTwoEvidence(
      kind: PlusTwoKind.missingMove,
      firstMove: moves.length,
      endMove: moves.length,
      correction: correction,
      userCorrection: userCorrection,
    );
  }

  /// La mossa di faccia che risolve [state], o null se il cubo non è a una
  /// mossa di faccia dal risolto (o è già risolto).
  Move? _correctionOf(CubeState state) {
    if (state.isSolved) {
      return null;
    }
    for (final face in Face.values) {
      for (final turn in Turn.values) {
        final move = Move(face, turn);
        if (state.apply(move).isSolved) {
          return move;
        }
      }
    }
    return null;
  }
}
