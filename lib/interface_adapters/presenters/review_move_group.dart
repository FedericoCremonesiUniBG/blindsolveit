import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';

/// Una o due mosse eseguite che la revisione mostra insieme: due quarti di
/// giro uguali e di fila sono un mezzo giro, scritto `L2` e non `L' L'`.
///
/// Il cubo comunica solo quarti di giro, quindi un mezzo giro dell'utente
/// arriva come due mosse uguali. Il raggruppamento riguarda solo come si
/// scrive e si tocca la mossa: la riproduzione resta mossa per mossa, e un
/// gruppo si porta in fondo alla sua ultima mossa.
final class ReviewMoveGroup {
  /// Un gruppo di [moves]: una mossa sola o due quarti di giro uguali e
  /// vicini.
  ReviewMoveGroup(Iterable<ReviewMove> moves)
    : moves = List<ReviewMove>.unmodifiable(moves),
      assert(moves.isNotEmpty && moves.length <= 2, 'Un gruppo ha 1 o 2 mosse');

  /// Le mosse del gruppo, in ordine.
  final List<ReviewMove> moves;

  /// Vero se sono due quarti di giro che fanno un mezzo giro.
  bool get isHalfTurn => moves.length == 2;

  /// Il posto della prima mossa del gruppo.
  int get firstIndex => moves.first.index;

  /// Il posto dell'ultima mossa del gruppo.
  int get lastIndex => moves.last.index;

  /// La notazione del gruppo: quella della mossa, o la faccia con `2` per un
  /// mezzo giro.
  String get notation =>
      isHalfTurn ? '${moves.first.notation[0]}2' : moves.first.notation;

  /// Vero se almeno una mossa del gruppo è in un punto d'errore.
  bool get isFlagged => moves.any((move) => move.isFlagged);

  /// Vero se la mossa al posto [moveIndex] è una di quelle del gruppo.
  bool contains(int moveIndex) =>
      moveIndex >= firstIndex && moveIndex <= lastIndex;
}

/// Divide [moves] in gruppi, da sinistra: due mosse di fila uguali, e che
/// non sono già un mezzo giro, diventano un gruppo solo. Tre mosse uguali
/// sono un mezzo giro e una mossa. Le mosse che si annullano, come `R R'`,
/// restano separate: sono un'imprecisione dell'utente, e si devono vedere.
List<ReviewMoveGroup> groupHalfTurns(List<ReviewMove> moves) {
  final groups = <ReviewMoveGroup>[];
  var index = 0;
  while (index < moves.length) {
    final move = moves[index];
    final next = index + 1 < moves.length ? moves[index + 1] : null;
    final isPair =
        next != null &&
        next.notation == move.notation &&
        next.index == move.index + 1 &&
        !move.notation.endsWith('2');
    groups.add(ReviewMoveGroup(isPair ? [move, next] : [move]));
    index += isPair ? 2 : 1;
  }
  return groups;
}
