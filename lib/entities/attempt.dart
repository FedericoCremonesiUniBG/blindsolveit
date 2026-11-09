import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/timed_move.dart';

/// Un tentativo cronometrato finito: lo scramble, le preferenze con cui è
/// stato fatto, le mosse dell'esecuzione con il loro istante e i tre istanti
/// che dividono il tempo in memo ed esecuzione.
///
/// Gli istanti sono in millisecondi, sulla scala delle mosse del cubo
/// (`TimedMove.timestamp`): hanno significato solo come differenza tra due
/// istanti. Il tocco che chiude il tentativo è letto sull'orologio del
/// telefono, senza il ritardo medio del Bluetooth che gli istanti delle mosse
/// contengono: i tempi che arrivano fino al tocco ([executionTime],
/// [totalTime]) sono quindi più corti del vero di quel ritardo, qualche decina
/// di millisecondi. La differenza tra due mosse, e quindi la durata della
/// memo, non ne risente.
///
/// L'esito (Successo, +2, DNF) non è qui: lo dà `AttemptEvaluator` dallo stato
/// finale ([finalState]).
final class Attempt {
  /// Crea un tentativo finito. Le liste si copiano e non si possono
  /// modificare.
  ///
  /// [memoStartedAt] è l'istante dell'ultima mossa dello scramble.
  /// [executionStartedAt] è l'istante della prima mossa dopo lo scramble, che
  /// è anche quello di `moves.first`; è `null` se l'utente ha chiuso il
  /// tentativo senza muovere il cubo, e allora `moves` è vuota. [endedAt] è
  /// l'istante in cui l'utente ha chiuso il tentativo.
  ///
  /// Lancia un [ArgumentError] se gli istanti non sono in ordine
  /// (`memoStartedAt` ≤ `executionStartedAt` ≤ istanti delle mosse ≤
  /// `endedAt`) o se [executionStartedAt] non coincide con la prima mossa.
  factory Attempt({
    required Iterable<Move> scramble,
    required AttemptPreferences preferences,
    required Iterable<TimedMove> moves,
    required int memoStartedAt,
    required int? executionStartedAt,
    required int endedAt,
  }) {
    final movesCopy = List<TimedMove>.unmodifiable(moves);
    if (movesCopy.isEmpty) {
      if (executionStartedAt != null) {
        throw ArgumentError("executionStartedAt senza mosse dell'esecuzione");
      }
    } else {
      if (executionStartedAt != movesCopy.first.timestamp) {
        throw ArgumentError(
          "executionStartedAt deve essere l'istante della prima mossa",
        );
      }
      if (movesCopy.first.timestamp < memoStartedAt) {
        throw ArgumentError('Una mossa precede la fine dello scramble');
      }
      for (var i = 1; i < movesCopy.length; i++) {
        if (movesCopy[i].timestamp < movesCopy[i - 1].timestamp) {
          throw ArgumentError('Le mosse non sono in ordine di istante');
        }
      }
      if (movesCopy.last.timestamp > endedAt) {
        throw ArgumentError('Una mossa segue la fine del tentativo');
      }
    }
    if (endedAt < memoStartedAt) {
      throw ArgumentError('Il tentativo finisce prima di cominciare');
    }
    return Attempt._(
      List<Move>.unmodifiable(scramble),
      preferences,
      movesCopy,
      memoStartedAt,
      executionStartedAt,
      endedAt,
    );
  }

  const Attempt._(
    this.scramble,
    this.preferences,
    this.moves,
    this.memoStartedAt,
    this.executionStartedAt,
    this.endedAt,
  );

  /// Lo scramble eseguito, nella forma del cubo, con il bianco in alto e il
  /// verde davanti.
  final List<Move> scramble;

  /// Le preferenze lette quando lo scramble è partito.
  final AttemptPreferences preferences;

  /// Le mosse dell'esecuzione, nella forma del cubo e in ordine di istante:
  /// quelle dopo lo scramble fino al tocco, comprese le mosse in ritardo.
  final List<TimedMove> moves;

  /// L'istante dell'ultima mossa dello scramble, da cui parte la memo.
  final int memoStartedAt;

  /// L'istante della prima mossa dopo lo scramble, da cui parte
  /// l'esecuzione, o `null` se non c'è stata nessuna mossa.
  final int? executionStartedAt;

  /// L'istante in cui l'utente ha chiuso il tentativo.
  final int endedAt;

  /// Il tempo di memo: dall'ultima mossa dello scramble alla prima
  /// dell'esecuzione. Senza esecuzione è tutto il tempo fino al tocco.
  Duration get memoTime =>
      Duration(milliseconds: (executionStartedAt ?? endedAt) - memoStartedAt);

  /// Il tempo di esecuzione: dalla prima mossa al tocco. Senza mosse è zero.
  Duration get executionTime {
    final start = executionStartedAt;
    if (start == null) {
      return Duration.zero;
    }
    return Duration(milliseconds: endedAt - start);
  }

  /// Il tempo totale: dall'ultima mossa dello scramble al tocco, cioè memo più
  /// esecuzione.
  Duration get totalTime => Duration(milliseconds: endedAt - memoStartedAt);

  /// Lo stato del cubo dopo lo scramble.
  CubeState get scrambledState => CubeState.solved.applyAll(scramble);

  /// Lo stato del cubo alla fine del tentativo: quello dopo lo scramble con le
  /// mosse dell'esecuzione. Non conta le mosse fatte dopo il tocco.
  CubeState get finalState =>
      scrambledState.applyAll([for (final timed in moves) timed.move]);

  @override
  String toString() =>
      'Attempt(scramble: ${scramble.length} mosse, '
      'esecuzione: ${moves.length} mosse, totale: $totalTime)';
}
