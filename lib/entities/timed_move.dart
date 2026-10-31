import 'package:blindsolveit/entities/move.dart';

/// Una mossa del cubo con l'istante in cui è stata eseguita.
///
/// L'istante è in millisecondi sulla scala dell'orologio del telefono, ma si
/// ricava da quello del cubo (vedi `CubeClockWindow`): ha gli intervalli
/// regolari del cubo, senza il ritardo variabile con cui ogni mossa arriva via
/// Bluetooth. Da una mossa alla successiva non diminuisce mai. Ha significato
/// solo la differenza tra due istanti, non il valore preso da solo, perché
/// include il ritardo medio di arrivo.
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
