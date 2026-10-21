import 'package:blindsolveit/entities/move.dart';

/// Uno strato intermedio del cubo: gira come una faccia, ma senza muovere i
/// due strati esterni. M sta tra L e R e gira come L, E sta tra U e D e gira
/// come D, S sta tra F e B e gira come F.
enum Slice {
  middle('M'),
  equator('E'),
  standing('S');

  const Slice(this.letter);

  /// La lettera dello strato nella notazione.
  final String letter;
}

/// L'asse attorno a cui gira tutto il cubo: x gira come R, y come U, z come F.
enum RotationAxis {
  x('x'),
  y('y'),
  z('z');

  const RotationAxis(this.letter);

  /// La lettera dell'asse nella notazione.
  final String letter;
}

/// Una mossa nella forma scritta: la notazione dell'utente, riferita a ciò che
/// l'utente vede (U è la faccia in alto, R quella a destra, e così via).
///
/// A differenza di [Move], che nomina le facce dal colore dei loro centri,
/// qui ci sono anche le mosse wide (`Uw` o `u`), quelle dello strato centrale
/// (`M`, `E`, `S`) e le rotazioni del cubo intero (`x`, `y`, `z`). Il cubo non
/// le comunica come tali: la conversione nella forma del cubo è la card #23.
sealed class WrittenMove {
  const WrittenMove(this.turn);

  /// Di quanto gira la mossa.
  final Turn turn;

  /// Il simbolo senza il segno del giro: `R`, `Rw`, `M`, `x`.
  String get symbol;

  /// La mossa in notazione: `R`, `Rw'`, `M2`, `x`. Una mossa wide si scrive
  /// sempre con la w, anche se è stata letta con la lettera minuscola.
  @override
  String toString() => '$symbol${turn.suffix}';

  /// Legge una mossa, per esempio `R`, `U'`, `Rw2`, `u`, `M`, `x2`.
  ///
  /// Il segno del giro è nessuno (orario), `'` (antiorario), `2` o `2'`
  /// (mezzo giro), `3` (tre quarti di giro orari, come `'`) o `3'` (tre
  /// quarti antiorari, come nessun segno). L'apostrofo tipografico `’` vale
  /// come `'`. Restituisce null se [token] non è una mossa.
  static WrittenMove? tryParse(String token) {
    final match = _tokenPattern.firstMatch(token.replaceAll('\u2019', "'"));
    if (match == null) {
      return null;
    }
    final build = _builders[match[1]];
    if (build == null) {
      return null;
    }
    final turn = switch (match[2]) {
      null || "3'" => Turn.clockwise,
      "'" || '3' => Turn.counterclockwise,
      _ => Turn.half,
    };
    return build(turn);
  }

  /// Legge una sequenza di mosse separate da spazi (anche più di uno, o a
  /// capo). Una stringa vuota dà la sequenza vuota.
  ///
  /// Se una mossa non è valida lancia una [FormatException] con la sequenza
  /// intera come `source` e la posizione della mossa come `offset`.
  static List<WrittenMove> parseAll(String notation) {
    final moves = <WrittenMove>[];
    for (final match in _word.allMatches(notation)) {
      final token = match[0]!;
      final move = tryParse(token);
      if (move == null) {
        throw FormatException(
          'Mossa non valida: $token',
          notation,
          match.start,
        );
      }
      moves.add(move);
    }
    return moves;
  }

  /// Un simbolo seguito, se c'è, dal segno del giro.
  static final _tokenPattern = RegExp(r"^([A-Za-z]+)([23]'?|')?$");

  /// Una parola: tutto ciò che sta tra due spazi.
  static final _word = RegExp(r'\S+');

  /// Per ogni simbolo, come costruire la mossa a partire dal giro.
  static final Map<String, WrittenMove Function(Turn)> _builders = {
    for (final face in Face.values) face.letter: (turn) => FaceMove(face, turn),
    for (final face in Face.values)
      '${face.letter}w': (turn) => WideMove(face, turn),
    for (final face in Face.values)
      face.letter.toLowerCase(): (turn) => WideMove(face, turn),
    for (final slice in Slice.values)
      slice.letter: (turn) => SliceMove(slice, turn),
    for (final axis in RotationAxis.values)
      axis.letter: (turn) => RotationMove(axis, turn),
  };
}

/// Una mossa di faccia: `U`, `R`, `F`, `D`, `L`, `B`, con `'` o `2`.
final class FaceMove extends WrittenMove {
  const FaceMove(this.face, super.turn);

  final Face face;

  @override
  String get symbol => face.letter;

  @override
  bool operator ==(Object other) =>
      other is FaceMove && other.face == face && other.turn == turn;

  @override
  int get hashCode => Object.hash(face, turn);
}

/// Una mossa wide: la faccia e lo strato accanto, scritta `Uw` o `u`.
final class WideMove extends WrittenMove {
  const WideMove(this.face, super.turn);

  final Face face;

  @override
  String get symbol => '${face.letter}w';

  @override
  bool operator ==(Object other) =>
      other is WideMove && other.face == face && other.turn == turn;

  @override
  int get hashCode => Object.hash(face, turn);
}

/// Una mossa dello strato centrale: `M`, `E`, `S`.
final class SliceMove extends WrittenMove {
  const SliceMove(this.slice, super.turn);

  final Slice slice;

  @override
  String get symbol => slice.letter;

  @override
  bool operator ==(Object other) =>
      other is SliceMove && other.slice == slice && other.turn == turn;

  @override
  int get hashCode => Object.hash(slice, turn);
}

/// Una rotazione del cubo intero: `x`, `y`, `z`.
final class RotationMove extends WrittenMove {
  const RotationMove(this.axis, super.turn);

  final RotationAxis axis;

  @override
  String get symbol => axis.letter;

  @override
  bool operator ==(Object other) =>
      other is RotationMove && other.axis == axis && other.turn == turn;

  @override
  int get hashCode => Object.hash(axis, turn);
}
