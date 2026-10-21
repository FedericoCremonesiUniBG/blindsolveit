/// Una delle sei facce del cubo, nominata dal colore del suo centro.
///
/// L'ordine è quello di Kociemba e dei messaggi del cubo (U, R, F, D, L, B):
/// il numero della faccia è `index`.
enum Face {
  up('U'),
  right('R'),
  front('F'),
  down('D'),
  left('L'),
  back('B');

  const Face(this.letter);

  /// La lettera della faccia nella notazione.
  final String letter;

  /// La faccia dall'altra parte del cubo: U e D, R e L, F e B.
  Face get opposite => values[(index + 3) % 6];
}

/// Di quanto gira una faccia, visto dalla faccia stessa.
enum Turn {
  clockwise(1, ''),
  half(2, '2'),
  counterclockwise(3, "'");

  const Turn(this.quarters, this.suffix);

  /// Quanti quarti di giro in senso orario equivalgono a questo giro.
  final int quarters;

  /// Il segno che segue la lettera della faccia nella notazione.
  final String suffix;

  /// Il giro che annulla questo.
  Turn get inverse => switch (this) {
    Turn.clockwise => Turn.counterclockwise,
    Turn.half => Turn.half,
    Turn.counterclockwise => Turn.clockwise,
  };
}

/// Una mossa nella forma del cubo: una faccia nominata dal colore del suo
/// centro e il giro che compie.
///
/// Il cubo comunica solo quarti di giro (un mezzo giro arriva come due mosse
/// uguali). Il mezzo giro serve alla forma scritta (`R2`) e alle
/// configurazioni a una mossa dal risolto (+2).
final class Move {
  const Move(this.face, this.turn);

  final Face face;
  final Turn turn;

  /// La mossa che annulla questa: stessa faccia, giro opposto.
  Move get inverse => Move(face, turn.inverse);

  @override
  bool operator ==(Object other) =>
      other is Move && other.face == face && other.turn == turn;

  @override
  int get hashCode => Object.hash(face, turn);

  /// La mossa in notazione: `R`, `R'` o `R2`.
  @override
  String toString() => '${face.letter}${turn.suffix}';
}
