import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Una sequenza di mosse nella forma scritta, quella con cui l'utente scrive
/// e salva le sue setup moves e i suoi algoritmi.
///
/// La forma scritta si riferisce a ciò che l'utente vede (U è la faccia in
/// alto) e comprende le mosse wide, quelle dello strato centrale e le
/// rotazioni. Si salva così, e si confronta con ciò che fa il cubo solo dopo
/// averla convertita con [toMoveSequence].
///
/// La sequenza vuota è valida: è il setup della lettera che sta già nel
/// bersaglio.
final class SetupAlgorithm {
  /// Crea la sequenza dalle [moves], nell'ordine in cui si eseguono.
  SetupAlgorithm(Iterable<WrittenMove> moves)
    : moves = List<WrittenMove>.unmodifiable(moves);

  /// Legge una sequenza scritta in notazione, per esempio `D2 L2`. La stringa
  /// vuota dà la sequenza vuota.
  ///
  /// Lancia [FormatException] se una mossa non è valida (vedi
  /// [WrittenMove.parseAll]).
  factory SetupAlgorithm.parse(String notation) {
    return SetupAlgorithm(WrittenMove.parseAll(notation));
  }

  /// Le mosse nella forma scritta, nell'ordine in cui si eseguono.
  final List<WrittenMove> moves;

  /// Vero se non ci sono mosse.
  bool get isEmpty => moves.isEmpty;

  /// La sequenza che annulla questa: le stesse mosse in ordine inverso, ognuna
  /// con il giro opposto (il mezzo giro resta mezzo giro). Serve
  /// all'annullamento del setup, dopo l'algoritmo.
  SetupAlgorithm get inverse {
    return SetupAlgorithm([for (final move in moves.reversed) _inverted(move)]);
  }

  /// La sequenza convertita nella forma del cubo, per un cubo tenuto in
  /// [start] prima di eseguirla (vedi [MoveSequence]).
  MoveSequence toMoveSequence({Orientation start = Orientation.standard}) {
    return MoveSequence(moves, start: start);
  }

  @override
  bool operator ==(Object other) {
    if (other is! SetupAlgorithm || other.moves.length != moves.length) {
      return false;
    }
    for (var i = 0; i < moves.length; i++) {
      if (other.moves[i] != moves[i]) {
        return false;
      }
    }
    return true;
  }

  @override
  int get hashCode => Object.hashAll(moves);

  /// Le mosse in notazione, separate da uno spazio: `D2 L2`.
  @override
  String toString() => moves.join(' ');
}

/// La stessa mossa con il giro opposto.
WrittenMove _inverted(WrittenMove move) {
  return switch (move) {
    FaceMove(:final face, :final turn) => FaceMove(face, turn.inverse),
    WideMove(:final face, :final turn) => WideMove(face, turn.inverse),
    SliceMove(:final slice, :final turn) => SliceMove(slice, turn.inverse),
    RotationMove(:final axis, :final turn) => RotationMove(axis, turn.inverse),
  };
}
