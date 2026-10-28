import 'package:blindsolveit/entities/move.dart';

/// La sexy move, usata come esempio in più test.
const sexyMoveNotation = "R U R' U'";

/// La T-perm, usata come esempio in più test.
const tPermNotation = "R U R' U' R' F R2 U' R' U' R U R' F'";

/// Uno scramble di 12 mosse, usato come esempio in più test.
const scrambleNotation = "R U2 F' L D B2 U' R2 F L' D2 B";

/// Legge le mosse in notazione separate da spazi, per esempio "R U R' U'".
/// La stringa vuota dà la sequenza vuota. Serve solo ai test: la lettura vera
/// della notazione dell'utente è `WrittenMove.parseAll`.
List<Move> readMoves(String notation) {
  if (notation.isEmpty) {
    return const [];
  }
  return [for (final token in notation.split(' ')) _readMove(token)];
}

Move _readMove(String token) {
  final face = Face.values.firstWhere((face) => face.letter == token[0]);
  final turn = switch (token.substring(1)) {
    '' => Turn.clockwise,
    '2' => Turn.half,
    "'" => Turn.counterclockwise,
    _ => throw ArgumentError('Mossa non valida: $token'),
  };
  return Move(face, turn);
}
