import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Una sequenza di mosse nella forma scritta, convertita nella forma del cubo
/// tenendo traccia di come il cubo gira in mano all'utente.
///
/// La forma scritta si riferisce a ciò che l'utente vede (U è la faccia in
/// alto) e comprende wide, strati centrali e rotazioni. La forma del cubo ha
/// solo mosse di faccia, nominate dal colore dei centri: è ciò che il cubo
/// comunica. La conversione, per ogni mossa scritta e con l'orientazione che
/// c'è prima di eseguirla:
///
/// - una mossa di faccia diventa la mossa della faccia che sta in quella
///   posizione ([Orientation.cubeFaceAt]), con lo stesso giro;
/// - una mossa wide diventa la mossa della faccia opposta più una rotazione
///   del cubo intero: `Uw` è `D` seguita da `y`, `Rw` è `L` seguita da `x`,
///   `Fw` è `B` seguita da `z`, `Dw` è `U` seguita da `y'`;
/// - una mossa dello strato centrale arriva come due mosse di facce opposte e
///   fa girare il cubo: `M` arriva come `R L'` e il cubo ruota come `x'`, `E`
///   come `U D'` e `y'`, `S` come `F' B` e `z`;
/// - una rotazione non arriva dal cubo: non dà nessuna mossa e cambia solo
///   l'orientazione.
///
/// Dopo una rotazione, una wide o una mossa dello strato centrale cambiano i
/// nomi di tutte le mosse successive: `Uw R U R' U' Uw'` arriva come
/// `D B U B' U' D'`. Per questo si converte una sequenza intera in una volta e
/// non una mossa alla volta. La conversione inversa non esiste: senza
/// giroscopio `D` e `Uw` arrivano nello stesso modo.
final class MoveSequence {
  const MoveSequence._(
    this.written,
    this.start,
    this.trace,
    this.cubeMovesByStep,
    this.cubeMoves,
  );

  /// Converte [written], eseguita con il cubo tenuto in [start]. Senza
  /// [start] il cubo è nell'orientazione standard (bianco in alto, verde
  /// davanti).
  factory MoveSequence(
    Iterable<WrittenMove> written, {
    Orientation start = Orientation.standard,
  }) {
    final moves = List<WrittenMove>.unmodifiable(written);
    final trace = <Orientation>[start];
    final byStep = <List<Move>>[];
    for (final move in moves) {
      final (cubeMoves, next) = _convertStep(trace.last, move);
      byStep.add(List<Move>.unmodifiable(cubeMoves));
      trace.add(next);
    }
    return MoveSequence._(
      moves,
      start,
      List<Orientation>.unmodifiable(trace),
      List<List<Move>>.unmodifiable(byStep),
      List<Move>.unmodifiable([for (final step in byStep) ...step]),
    );
  }

  /// Legge [notation] (mosse separate da spazi, come in
  /// [WrittenMove.parseAll]) e la converte.
  ///
  /// Lancia [FormatException] se una mossa non è valida.
  factory MoveSequence.parse(
    String notation, {
    Orientation start = Orientation.standard,
  }) {
    return MoveSequence(WrittenMove.parseAll(notation), start: start);
  }

  /// Le mosse nella forma scritta, nell'ordine in cui l'utente le esegue.
  final List<WrittenMove> written;

  /// L'orientazione del cubo prima della prima mossa.
  final Orientation start;

  /// L'orientazione del cubo lungo la sequenza: `trace[i]` è quella con cui si
  /// esegue la mossa `written[i]` e l'ultima è quella dopo l'ultima mossa.
  /// Ha una voce più delle mosse, e la prima è [start].
  final List<Orientation> trace;

  /// Le mosse del cubo che nascono da ciascuna mossa scritta: una per le mosse
  /// di faccia e per le wide, due per `M`, `E` e `S`, nessuna per le
  /// rotazioni. `cubeMovesByStep[i]` viene da `written[i]`.
  final List<List<Move>> cubeMovesByStep;

  /// Tutte le mosse nella forma del cubo, in ordine. Per i confronti con ciò
  /// che il cubo comunica serve l'equivalenza di `move_equivalence.dart`: per
  /// esempio `M2` qui è `R2 L2`, mentre il cubo la comunica come quattro
  /// quarti di giro.
  final List<Move> cubeMoves;

  /// L'orientazione del cubo dopo l'ultima mossa.
  Orientation get end => trace.last;

  /// La sequenza nella forma scritta, per esempio `Uw R U R' U' Uw'`.
  @override
  String toString() => written.join(' ');
}

/// Converte una mossa scritta, eseguita con il cubo tenuto in [orientation]:
/// restituisce le mosse del cubo e l'orientazione dopo la mossa.
(List<Move>, Orientation) _convertStep(
  Orientation orientation,
  WrittenMove move,
) {
  return switch (move) {
    FaceMove(:final face, :final turn) => (
      [Move(orientation.cubeFaceAt(face), turn)],
      orientation,
    ),
    // La wide è la mossa della faccia opposta più la rotazione del cubo
    // intero attorno all'asse della faccia. U, R e F (indici 0, 1 e 2)
    // girano come la rotazione, D, L e B nel verso contrario.
    WideMove(:final face, :final turn) => (
      [Move(orientation.cubeFaceAt(face.opposite), turn)],
      orientation.rotated(_axisOf(face), face.index < 3 ? turn : turn.inverse),
    ),
    SliceMove(:final slice, :final turn) => switch (slice) {
      // M gira come L: arriva come R e L', e il cubo ruota come x'.
      Slice.middle => (
        [
          Move(orientation.cubeFaceAt(Face.right), turn),
          Move(orientation.cubeFaceAt(Face.left), turn.inverse),
        ],
        orientation.rotated(RotationAxis.x, turn.inverse),
      ),
      // E gira come D: arriva come U e D', e il cubo ruota come y'.
      Slice.equator => (
        [
          Move(orientation.cubeFaceAt(Face.up), turn),
          Move(orientation.cubeFaceAt(Face.down), turn.inverse),
        ],
        orientation.rotated(RotationAxis.y, turn.inverse),
      ),
      // S gira come F: arriva come F' e B, e il cubo ruota come z.
      Slice.standing => (
        [
          Move(orientation.cubeFaceAt(Face.front), turn.inverse),
          Move(orientation.cubeFaceAt(Face.back), turn),
        ],
        orientation.rotated(RotationAxis.z, turn),
      ),
    },
    RotationMove(:final axis, :final turn) => (
      const <Move>[],
      orientation.rotated(axis, turn),
    ),
  };
}

/// L'asse della rotazione del cubo intero che passa per la faccia [face].
RotationAxis _axisOf(Face face) => switch (face) {
  Face.up || Face.down => RotationAxis.y,
  Face.right || Face.left => RotationAxis.x,
  Face.front || Face.back => RotationAxis.z,
};
