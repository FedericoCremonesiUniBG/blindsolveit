import 'package:blindsolveit/entities/move.dart';

/// Una mossa del cubo con l'istante in cui è stata eseguita.
///
/// L'istante è in millisecondi sull'orologio del telefono, già corretto per
/// il ritardo con cui la mossa arriva via Bluetooth. Ha significato solo la
/// differenza tra due istanti, non il valore preso da solo.
final class TimedMove {
  const TimedMove(this.move, this.timestamp);

  /// La mossa nella forma del cubo.
  final Move move;

  /// Istante dell'esecuzione, in millisecondi.
  final int timestamp;

  @override
  bool operator ==(Object other) =>
      other is TimedMove && other.move == move && other.timestamp == timestamp;

  @override
  int get hashCode => Object.hash(move, timestamp);

  @override
  String toString() => 'TimedMove($move, $timestamp)';
}
