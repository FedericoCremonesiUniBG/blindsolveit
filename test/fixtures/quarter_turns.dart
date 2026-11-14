import 'package:blindsolveit/entities/move.dart';

/// Le [moves] come le comunica il cubo: solo quarti di giro.
///
/// Ogni mezzo giro diventa due quarti di giro uguali, orari o antiorari
/// secondo [half]: il cubo non dice in quale verso l'utente ha girato la
/// faccia, e `R R` e `R' R'` sono entrambi un `R2` fisico.
List<Move> quarterTurns(Iterable<Move> moves, {Turn half = Turn.clockwise}) {
  assert(half != Turn.half, 'Un mezzo giro arriva come due quarti di giro');
  final quarters = <Move>[];
  for (final move in moves) {
    if (move.turn == Turn.half) {
      final quarter = Move(move.face, half);
      quarters.addAll([quarter, quarter]);
    } else {
      quarters.add(move);
    }
  }
  return quarters;
}

/// Le mosse dei [blocks] eseguiti di fila da un utente che cancella ciò che
/// si annulla: una mossa che disfa quella appena fatta si toglie insieme a
/// lei, anche nel punto in cui un blocco finisce e l'altro comincia.
///
/// Dà quarti di giro, come il cubo (vedi [quarterTurns] per [half]).
List<Move> cancelledAtSeams(
  Iterable<Iterable<Move>> blocks, {
  Turn half = Turn.clockwise,
}) {
  final executed = <Move>[];
  for (final block in blocks) {
    for (final move in quarterTurns(block, half: half)) {
      if (executed.isNotEmpty && executed.last == move.inverse) {
        executed.removeLast();
      } else {
        executed.add(move);
      }
    }
  }
  return executed;
}
