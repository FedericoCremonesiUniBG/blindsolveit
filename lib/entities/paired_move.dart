import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Una mossa del cubo dopo l'accoppiamento di `SliceMovePairer`: una mossa di
/// faccia sola ([SingleMove]) oppure una mossa dello strato centrale
/// ([CubeSliceMove]), nata da due mosse di facce opposte.
///
/// Il cubo comunica solo mosse di faccia. Una `M`, una `E` o una `S` arriva
/// come due mosse di facce opposte con versi opposti, a pochi millisecondi
/// l'una dall'altra: l'accoppiamento le riconosce e le riunisce.
sealed class PairedMove {
  const PairedMove(this.timestamp);

  /// L'istante in millisecondi, come quello di `TimedMove`. Per una mossa dello
  /// strato centrale è quello della prima delle due mosse.
  final int timestamp;

  /// Le mosse del cubo da cui nasce, nell'ordine in cui sono arrivate: una per
  /// una mossa sola, due per una mossa dello strato centrale.
  List<Move> get moves;
}

/// Una mossa di faccia che non ha formato una coppia.
final class SingleMove extends PairedMove {
  const SingleMove(this.move, super.timestamp);

  final Move move;

  @override
  List<Move> get moves => [move];

  @override
  bool operator ==(Object other) {
    if (other is! SingleMove) return false;
    return other.move == move && other.timestamp == timestamp;
  }

  @override
  int get hashCode => Object.hash(move, timestamp);

  @override
  String toString() => 'SingleMove($move, $timestamp)';
}

/// Una mossa dello strato centrale nella forma del cubo: `M`, `E` o `S`, con
/// i nomi del cubo (`M` sta tra le facce R e L del cubo, qualunque sia il modo
/// in cui l'utente lo tiene in mano). Per averla nella forma scritta
/// dell'utente serve la sua orientazione.
///
/// Il cubo comunica solo quarti di giro, quindi [turn] è orario o antiorario:
/// un mezzo giro (`M2`) arriva come due mosse dello strato centrale uguali,
/// una dopo l'altra.
final class CubeSliceMove extends PairedMove {
  const CubeSliceMove(
    this.slice,
    this.turn,
    this.first,
    this.second,
    super.timestamp,
  );

  /// Lo strato che gira.
  final Slice slice;

  /// Il giro, nel verso della mossa scritta: `M` gira come L, `E` come D, `S`
  /// come F.
  final Turn turn;

  /// Le due mosse del cubo da cui nasce, nell'ordine in cui sono arrivate. Le
  /// coppie sono: `M` da `R` e `L'`, `E` da `U` e `D'`, `S` da `F'` e `B`;
  /// le mosse con l'apostrofo da `R'` e `L`, `U'` e `D`, `F` e `B'`.
  final Move first;
  final Move second;

  @override
  List<Move> get moves => [first, second];

  /// La mossa in notazione: `M`, `E'`, `S`.
  String get notation => '${slice.letter}${turn.suffix}';

  @override
  bool operator ==(Object other) {
    if (other is! CubeSliceMove) return false;
    return other.slice == slice &&
        other.turn == turn &&
        other.first == first &&
        other.second == second &&
        other.timestamp == timestamp;
  }

  @override
  int get hashCode => Object.hash(slice, turn, first, second, timestamp);

  @override
  String toString() => 'CubeSliceMove($notation, $timestamp)';
}
