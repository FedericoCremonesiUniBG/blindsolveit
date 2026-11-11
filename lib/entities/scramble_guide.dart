import 'package:blindsolveit/entities/cube_state.dart';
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
/// **Correzioni.** [accept] dice solo se la mossa è giusta. [follow] segue
/// l'utente anche quando sbaglia: la mossa sbagliata non fa avanzare la guida
/// ma la mette *fuori strada* ([isOffTrack]) e [corrections] dà le mosse che
/// riportano il cubo al punto raggiunto, cioè le inverse delle mosse sbagliate
/// in ordine inverso. Finché si è fuori strada ogni mossa va o a una
/// correzione o a un'altra mossa sbagliata; eseguite tutte le correzioni la
/// sequenza riprende dal punto raggiunto.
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
      const [],
    );
  }

  ScrambleGuide._(this.moves, this._groups, this._quarters, this._off);

  /// Le mosse dello scramble, nell'ordine in cui vanno mostrate.
  final List<Move> moves;

  /// Per ogni mossa, il numero del suo gruppo.
  final List<int> _groups;

  /// Per ogni mossa, i quarti di giro eseguiti con il loro segno: 1 per un
  /// quarto orario, -1 per uno antiorario, 2 o -2 per due quarti di un mezzo
  /// giro. Una mossa singola è eseguita con 1 o -1, il verso scelto dallo
  /// scramble; un mezzo giro con 2 o -2.
  final List<int> _quarters;

  /// Le mosse sbagliate eseguite dopo l'ultima mossa giusta e non ancora
  /// annullate, nell'ordine in cui sono state eseguite. Mosse sulla stessa
  /// faccia, anche con la faccia opposta in mezzo (le due girano senza
  /// intralciarsi), sono unite in una: due `R` diventano `R2`, `R` e `R'` si
  /// annullano. Il cubo è nello stato [reachedState] con queste mosse sopra.
  final List<Move> _off;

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

  /// Vero se l'utente ha eseguito mosse sbagliate che non ha ancora annullato.
  /// Non cambia [currentIndex] né [statusOf]: descrivono il punto raggiunto
  /// prima dell'errore.
  bool get isOffTrack => _off.isNotEmpty;

  /// Le mosse che riportano il cubo al punto raggiunto: le inverse delle mosse
  /// sbagliate, in ordine inverso. Vuota se [isOffTrack] è falso. L'utente può
  /// eseguire in qualunque ordine due correzioni su facce opposte.
  List<Move> get corrections =>
      List<Move>.unmodifiable([for (final move in _off.reversed) move.inverse]);

  /// Lo stato che il cubo ha al punto raggiunto: lo stato risolto con sopra le
  /// mosse giuste eseguite finora, senza le mosse sbagliate. A scramble
  /// completo è lo stato dello scramble.
  CubeState get reachedState => CubeState.solved.applyAll(_executedMoves());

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
  /// è sbagliata, se lo scramble è già completo o se si è fuori strada
  /// ([isOffTrack]): finché le correzioni non sono eseguite nessuna mossa fa
  /// avanzare lo scramble.
  ///
  /// Il cubo comunica quarti di giro; un `Turn.half` si accetta lo stesso, ma
  /// solo come mezzo giro intero di una mossa non ancora iniziata.
  ScrambleGuide? accept(Move move) {
    if (_off.isNotEmpty) {
      return null;
    }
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
      return ScrambleGuide._(
        moves,
        _groups,
        List<int>.unmodifiable(next),
        _off,
      );
    }
    return null;
  }

  /// La guida dopo che l'utente ha eseguito [move], giusta o sbagliata.
  ///
  /// Una mossa giusta fa avanzare lo scramble, come [accept]. Una mossa
  /// sbagliata mette fuori strada la guida, che tiene il punto raggiunto: da
  /// lì [corrections] dice come tornarci. Fuori strada una mossa che annulla
  /// una di quelle sbagliate accorcia le correzioni, ogni altra le allunga;
  /// tolta l'ultima la guida è di nuovo sulla strada, allo stesso punto.
  ///
  /// A scramble completo non c'è più niente da seguire e la guida resta
  /// com'è.
  ScrambleGuide follow(Move move) {
    if (isComplete) {
      return this;
    }
    final next = accept(move);
    if (next != null) {
      return next;
    }
    return ScrambleGuide._(moves, _groups, _quarters, _offAfter(move));
  }

  /// Le mosse sbagliate dopo [move]: la mossa si unisce all'ultima mossa
  /// sbagliata sulla stessa faccia, passando sopra quelle sulla faccia
  /// opposta, o si aggiunge in fondo.
  List<Move> _offAfter(Move move) {
    final off = List<Move>.of(_off);
    for (var i = off.length - 1; i >= 0; i--) {
      final other = off[i];
      if (other.face == move.face) {
        final quarters = (other.turn.quarters + move.turn.quarters) % 4;
        if (quarters == 0) {
          off.removeAt(i);
        } else {
          off[i] = Move(
            move.face,
            Turn.values.firstWhere((turn) => turn.quarters == quarters),
          );
        }
        return List<Move>.unmodifiable(off);
      }
      if (other.face != move.face.opposite) {
        break;
      }
    }
    return List<Move>.unmodifiable([...off, move]);
  }

  /// Le mosse giuste eseguite finora, nell'ordine dello scramble: per ogni
  /// mossa con almeno un quarto di giro fatto, il giro compiuto. Mosse dello
  /// stesso gruppo sono su facce opposte e si possono scambiare, quindi
  /// l'ordine dello scramble dà lo stesso stato di quello dell'utente.
  List<Move> _executedMoves() {
    final executed = <Move>[];
    for (var i = 0; i < moves.length; i++) {
      final turn = switch (_quarters[i]) {
        0 => null,
        1 => Turn.clockwise,
        -1 => Turn.counterclockwise,
        _ => Turn.half,
      };
      if (turn != null) {
        executed.add(Move(moves[i].face, turn));
      }
    }
    return executed;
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
