import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/written_move.dart';

export 'package:blindsolveit/entities/block_kind.dart';

/// Una mossa dell'esecuzione come la rivede l'analisi: la mossa comunicata dal
/// cubo, la stessa nel riferimento dell'utente e il suo istante.
///
/// Le due forme descrivono la stessa mossa fisica: [cubeMove] ha il nome della
/// faccia dal centro, [userMove] quello della posizione in cui l'utente vede
/// la faccia, con il cubo tenuto come dicono le preferenze del tentativo. Con
/// il bianco in alto e il verde davanti coincidono.
final class AnalyzedMove {
  const AnalyzedMove({
    required this.index,
    required this.cubeMove,
    required this.userMove,
    required this.timestamp,
    required this.elapsed,
  });

  /// Il posto della mossa in `Attempt.moves`, da 0.
  final int index;

  /// La mossa nella forma del cubo, come l'ha comunicata il cubo.
  final Move cubeMove;

  /// La mossa nella forma scritta dell'utente, sempre di faccia: il cubo non
  /// comunica le mosse wide né le rotazioni, quindi una `Uw` è qui una `D`.
  final FaceMove userMove;

  /// L'istante della mossa, in millisecondi sulla scala del cubo (vedi
  /// `TimedMove.timestamp`): ha significato solo come differenza.
  final int timestamp;

  /// Il tempo trascorso dalla prima mossa dell'esecuzione. È zero per la
  /// prima mossa.
  final Duration elapsed;

  @override
  bool operator ==(Object other) =>
      other is AnalyzedMove &&
      other.index == index &&
      other.cubeMove == cubeMove &&
      other.userMove == userMove &&
      other.timestamp == timestamp &&
      other.elapsed == elapsed;

  @override
  int get hashCode =>
      Object.hash(index, cubeMove, userMove, timestamp, elapsed);

  @override
  String toString() => 'AnalyzedMove(#$index, $userMove, $elapsed)';
}

/// Un tratto dell'esecuzione: le mosse da [start] (compreso) a [end] (escluso),
/// contate come i posti di [SolveAnalysis.moves].
///
/// I tratti di un'analisi sono uno dopo l'altro, senza buchi e senza
/// sovrapposizioni: ognuno comincia dove finisce il precedente.
sealed class ExecutionSegment {
  const ExecutionSegment({required this.start, required this.end})
    : assert(start >= 0, 'Il tratto comincia prima della prima mossa'),
      assert(end >= start, 'Il tratto finisce prima di cominciare');

  /// Il posto della prima mossa del tratto.
  final int start;

  /// Il posto che segue l'ultima mossa del tratto.
  final int end;

  /// Quante mosse ha il tratto.
  int get length => end - start;
}

/// Un tratto che è un blocco di Old Pochmann: setup, algoritmo e annullamento
/// del setup di una lettera, una scorciatoia o la parità.
///
/// Il blocco è riconosciuto anche quando l'utente ha cancellato le mosse che
/// si annullano tra due blocchi di fila: `R U R' U R U2 R'` seguita da
/// `R D R'` si esegue come `R U R' U R U2 D R'`. Nel punto in cui due blocchi
/// si toccano, una mossa che appartiene a entrambi si assegna a uno dei due,
/// quindi il confine può spostarsi di una o due mosse.
final class RecognizedBlock extends ExecutionSegment {
  const RecognizedBlock({
    required super.start,
    required super.end,
    required this.kind,
    this.letter,
    this.variant = 0,
    this.isShortcut = false,
  });

  /// Se è un blocco di spigoli, di angoli o la parità.
  final BlockKind kind;

  /// La lettera dello schema che l'utente vede, o null per la parità.
  final String? letter;

  /// Quale degli algoritmi alternativi è stato eseguito: per le scorciatoie
  /// e per la parità è il posto nella lista (0 è il predefinito), negli altri
  /// blocchi è sempre 0.
  final int variant;

  /// Vero se è una scorciatoia al posto di setup, T-perm e annullamento.
  final bool isShortcut;

  @override
  bool operator ==(Object other) =>
      other is RecognizedBlock &&
      other.start == start &&
      other.end == end &&
      other.kind == kind &&
      other.letter == letter &&
      other.variant == variant &&
      other.isShortcut == isShortcut;

  @override
  int get hashCode =>
      Object.hash(start, end, kind, letter, variant, isShortcut);

  @override
  String toString() {
    final what = letter == null ? kind.name : '${kind.name} $letter';
    final alternative = isShortcut || kind == BlockKind.parity;
    final suffix = alternative ? ' #$variant' : '';
    return 'RecognizedBlock($what$suffix, $start..$end)';
  }
}

/// Un tratto che non è un blocco riconosciuto: le mosse non danno una lettera
/// di Old Pochmann, per esempio perché ne manca una o ce n'è una in più.
///
/// Il tratto comprende anche le mosse dei blocchi vicini che non si
/// distinguono con certezza dall'errore.
final class UnrecognizedStretch extends ExecutionSegment {
  const UnrecognizedStretch({required super.start, required super.end});

  @override
  bool operator ==(Object other) =>
      other is UnrecognizedStretch && other.start == start && other.end == end;

  @override
  int get hashCode => Object.hash(UnrecognizedStretch, start, end);

  @override
  String toString() => 'UnrecognizedStretch($start..$end)';
}

/// L'analisi di una solve: ciò che `SolveAnalyzer` ricava da un tentativo
/// finito per mostrarne la revisione.
///
/// La solve ha due fasi. La memo non ha mosse: il cubo sta fermo e resta
/// solo il suo tempo ([result], campo `memoTime`). L'esecuzione comincia con
/// la prima mossa dopo lo scramble e finisce al tocco dell'utente: le sue
/// mosse sono in [moves], con il tempo di ognuna.
///
/// Le mosse dell'esecuzione sono divise in blocchi di Old Pochmann
/// ([segments]): per ogni lettera il setup, l'algoritmo e l'annullamento del
/// setup. Le lettere dei blocchi si confrontano con le memo plausibili dello
/// stato di partenza ([letters]), e dal confronto e dai blocchi nascono le
/// cause dell'esito ([diagnosis]).
///
/// L'analisi vale per ogni esito, anche per un successo. Usa sempre le
/// preferenze con cui il tentativo è stato fatto ([Attempt.preferences]),
/// anche se l'utente le ha cambiate dopo.
final class SolveAnalysis {
  /// Crea l'analisi di [attempt], con il suo [result], le sue [moves], i
  /// suoi [segments], il confronto delle sue [letters] e la sua [diagnosis].
  /// Le liste si copiano e non si possono modificare.
  ///
  /// I [segments] sono vuoti, oppure coprono tutte le [moves] uno dopo
  /// l'altro: in caso contrario lancia un [AssertionError] (solo con le
  /// asserzioni attive).
  SolveAnalysis({
    required this.attempt,
    required this.result,
    required Iterable<AnalyzedMove> moves,
    Iterable<ExecutionSegment> segments = const [],
    Iterable<BlockSplit?> splits = const [],
    this.letters,
    this.diagnosis,
  }) : moves = List<AnalyzedMove>.unmodifiable(moves),
       segments = List<ExecutionSegment>.unmodifiable(segments),
       splits = List<BlockSplit?>.unmodifiable(splits) {
    assert(
      _coversAll(this.segments, this.moves.length),
      "I tratti devono coprire tutte le mosse, uno dopo l'altro",
    );
    assert(
      _splitsFit(this.segments, this.splits),
      'Le divisioni devono essere una per tratto, e solo dei blocchi '
      'riconosciuti, con tante mosse quante ne ha il blocco',
    );
  }

  /// Il tentativo analizzato.
  final Attempt attempt;

  /// L'esito e i tempi di memo, esecuzione e totale, quelli di
  /// `AttemptEvaluator`: l'esito viene dallo stato finale del cubo.
  final AttemptResult result;

  /// Le mosse dell'esecuzione, nell'ordine in cui sono state fatte, una per
  /// mossa di `Attempt.moves`. Vuota se l'utente ha chiuso il tentativo senza
  /// muovere il cubo.
  final List<AnalyzedMove> moves;

  /// Le mosse divise in blocchi riconosciuti e tratti non riconosciuti,
  /// nell'ordine dell'esecuzione. Vuota se non ci sono mosse e se il metodo
  /// del tentativo non è Old Pochmann.
  final List<ExecutionSegment> segments;

  /// Come si dividono le mosse di ogni blocco in setup, algoritmo e
  /// annullamento del setup: una voce per ogni tratto di [segments], null per
  /// i tratti non riconosciuti. Vuota se non ci sono tratti.
  final List<BlockSplit?> splits;

  /// Le lettere eseguite, ricavate dai blocchi riconosciuti, e il loro
  /// confronto con le memo plausibili dello stato di partenza: spigoli,
  /// angoli e parità. Con nessuna mossa ci sono lo stesso, con tutte le lettere
  /// attese mancanti. È null se il metodo del tentativo non è Old Pochmann.
  final LetterComparison? letters;

  /// Le cause dell'esito: con un DNF le ipotesi sugli errori (tutte le cause
  /// compatibili, ognuna con il punto della solve), con un +2 l'ultima mossa
  /// mancante o in più, con un successo niente. È null se il metodo del
  /// tentativo non è Old Pochmann.
  final SolveDiagnosis? diagnosis;

  /// Vero se [segments] è vuota oppure comincia dalla prima mossa, finisce
  /// dopo l'ultima e non ha buchi.
  static bool _splitsFit(
    List<ExecutionSegment> segments,
    List<BlockSplit?> splits,
  ) {
    if (splits.isEmpty) {
      return true;
    }
    if (splits.length != segments.length) {
      return false;
    }
    for (var index = 0; index < segments.length; index++) {
      final split = splits[index];
      if (split == null) {
        continue;
      }
      final segment = segments[index];
      if (segment is! RecognizedBlock || split.total != segment.length) {
        return false;
      }
    }
    return true;
  }

  static bool _coversAll(List<ExecutionSegment> segments, int moveCount) {
    if (segments.isEmpty) {
      return true;
    }
    var next = 0;
    for (final segment in segments) {
      if (segment.start != next) {
        return false;
      }
      next = segment.end;
    }
    return next == moveCount;
  }

  @override
  String toString() =>
      'SolveAnalysis(${result.outcome.name}, ${moves.length} mosse)';
}
