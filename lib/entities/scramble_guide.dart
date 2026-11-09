import 'package:blindsolveit/entities/move.dart';

/// A che punto è una mossa dello scramble.
enum ScrambleMoveStatus {
  /// Non ancora eseguita.
  pending,

  /// Un mezzo giro di cui l'utente ha eseguito uno solo dei due quarti di
  /// giro.
  partial,

  /// Eseguita.
  done,
}

/// Segue l'utente mentre esegue uno scramble sul cubo e dice, a ogni mossa
/// del cubo, se è quella giusta e a che punto si è arrivati.
///
/// Lo scramble è una lista di mosse nella forma del cubo (anche con mezzi
/// giri), da eseguire con il bianco in alto e il verde davanti. Il cubo
/// comunica solo quarti di giro, quindi la guida accetta:
/// - un mezzo giro (`R2`) come due quarti di giro nello stesso verso, `R R`
///   oppure `R' R'`, ma non come `R R'`, che non lo compie;
/// - mosse consecutive su facce opposte (`R L'`) in qualunque ordine, anche
///   con i quarti di giro di un mezzo giro tra l'uno e l'altro (`R L' R` per
///   `R2 L'`), perché le due facce girano senza intralciarsi.
///
/// Ogni altra mossa è sbagliata. Mosse su assi diversi non si scambiano: lo
/// scramble `R L U` vuole la U dopo R e L, non prima.
///
/// Per questo le mosse dello scramble si dividono in *gruppi*: serie di mosse
/// consecutive sullo stesso asse (U e D, R e L, F e B). Dentro un gruppo ogni
/// faccia procede per conto suo, in ordine; da un gruppo al successivo si va
/// solo a gruppo completo. Gli scramble di `ScrambleService` hanno gruppi di
/// una o due mosse, ma la guida funziona con qualunque sequenza.
///
/// L'oggetto è immutabile: [accept] non cambia la guida, ne restituisce una
/// nuova.
final class ScrambleGuide {
  /// Crea la guida per lo scramble [moves], all'inizio.
  ///
  /// Con uno scramble vuoto la guida è completa subito.
  factory ScrambleGuide(Iterable<Move> moves) {
    final list = List<Move>.unmodifiable(moves);
    return ScrambleGuide._(
      list,
      _groupsOf(list),
      List<int>.filled(list.length, 0, growable: false),
    );
  }

  ScrambleGuide._(this.moves, this._groups, this._quarters);

  /// Le mosse dello scramble, nell'ordine in cui vanno mostrate.
  final List<Move> moves;

  /// Per ogni mossa, il numero del suo gruppo.
  final List<int> _groups;

  /// Per ogni mossa, i quarti di giro eseguiti con il loro segno: 1 per un
  /// quarto orario, -1 per uno antiorario, 2 o -2 per due quarti di un mezzo
  /// giro. Una mossa singola è eseguita con 1 o -1, il verso scelto dallo
  /// scramble; un mezzo giro con 2 o -2.
  final List<int> _quarters;

  /// Vero quando tutte le mosse dello scramble sono state eseguite.
  bool get isComplete => currentIndex == moves.length;

  /// Il numero della prima mossa non ancora eseguita, per l'indicatore. Vale
  /// `moves.length` a scramble completo. Se l'utente ha già eseguito una mossa
  /// più avanti dello stesso gruppo (`L'` prima di `R`), quella risulta
  /// eseguita in [statusOf] ma non sposta questo numero.
  int get currentIndex {
    for (var i = 0; i < moves.length; i++) {
      if (!_isDone(i)) {
        return i;
      }
    }
    return moves.length;
  }

  /// Quante mosse sono state eseguite del tutto.
  int get doneCount {
    var count = 0;
    for (var i = 0; i < moves.length; i++) {
      if (_isDone(i)) {
        count++;
      }
    }
    return count;
  }

  /// A che punto è la mossa numero [index].
  ScrambleMoveStatus statusOf(int index) {
    if (_isDone(index)) {
      return ScrambleMoveStatus.done;
    }
    return _quarters[index] == 0
        ? ScrambleMoveStatus.pending
        : ScrambleMoveStatus.partial;
  }

  /// La guida dopo che l'utente ha eseguito [move], oppure `null` se la mossa
  /// è sbagliata o lo scramble è già completo.
  ///
  /// Il cubo comunica quarti di giro; un `Turn.half` si accetta lo stesso, ma
  /// solo come mezzo giro intero di una mossa non ancora iniziata.
  ScrambleGuide? accept(Move move) {
    final current = currentIndex;
    if (current == moves.length) {
      return null;
    }
    final group = _groups[current];
    for (var i = current; i < moves.length && _groups[i] == group; i++) {
      if (_isDone(i) || moves[i].face != move.face) {
        continue;
      }
      // Tra le mosse non eseguite della stessa faccia conta la prima: una
      // faccia ripetuta nel gruppo si esegue in ordine.
      final quarters = _quartersAfter(i, move.turn);
      if (quarters == null) {
        return null;
      }
      final next = List<int>.of(_quarters);
      next[i] = quarters;
      return ScrambleGuide._(moves, _groups, List<int>.unmodifiable(next));
    }
    return null;
  }

  /// I quarti di giro della mossa [index] dopo [turn], o `null` se [turn] non
  /// è accettato in questo punto.
  int? _quartersAfter(int index, Turn turn) {
    final done = _quarters[index];
    final expected = moves[index].turn;
    if (expected != Turn.half) {
      if (done != 0 || turn != expected) {
        return null;
      }
      return turn == Turn.clockwise ? 1 : -1;
    }
    return switch (turn) {
      Turn.half => done == 0 ? 2 : null,
      Turn.clockwise => done == 0 ? 1 : (done == 1 ? 2 : null),
      Turn.counterclockwise => done == 0 ? -1 : (done == -1 ? -2 : null),
    };
  }

  bool _isDone(int index) =>
      _quarters[index].abs() == (moves[index].turn == Turn.half ? 2 : 1);

  static List<int> _groupsOf(List<Move> moves) {
    final groups = <int>[];
    var group = -1;
    for (var i = 0; i < moves.length; i++) {
      if (i == 0 || !_sameAxis(moves[i - 1].face, moves[i].face)) {
        group++;
      }
      groups.add(group);
    }
    return List<int>.unmodifiable(groups);
  }

  static bool _sameAxis(Face a, Face b) => a == b || a.opposite == b;

  @override
  String toString() =>
      'ScrambleGuide(${moves.join(' ')}, $doneCount/${moves.length})';
}
