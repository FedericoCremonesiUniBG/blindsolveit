import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

export 'package:blindsolveit/entities/block_split.dart' show BlockPart;

/// Una mossa dell'esecuzione come la mostra la schermata di revisione.
final class ReviewMove {
  const ReviewMove({
    required this.index,
    required this.notation,
    required this.elapsed,
    this.isFlagged = false,
  });

  /// Il posto della mossa nell'esecuzione, da 0.
  final int index;

  /// La mossa nella notazione dell'utente, per esempio `R`, `U'` o `F2`: come
  /// la scrive chi tiene il cubo nell'orientazione del tentativo.
  final String notation;

  /// Il tempo dalla prima mossa a questa.
  final Duration elapsed;

  /// Vero se la mossa sta in un punto d'errore: tra quelli delle ipotesi sulle
  /// cause o tra le mosse del +2.
  final bool isFlagged;
}

/// Una parte di un blocco riconosciuto: le sue mosse di setup, di algoritmo o
/// di annullamento del setup.
final class ReviewBlockPart {
  const ReviewBlockPart({
    required this.part,
    required this.firstMove,
    required this.endMove,
  });

  /// Se sono le mosse del setup, dell'algoritmo o dell'annullamento.
  final BlockPart part;

  /// La prima mossa della parte: un posto di [SolveReviewState.moves].
  final int firstMove;

  /// Una dopo l'ultima mossa della parte.
  final int endMove;

  /// Quante mosse ha la parte: sempre almeno una.
  int get moveCount => endMove - firstMove;
}

/// Un tratto di mosse dell'esecuzione: un blocco di Old Pochmann riconosciuto
/// (setup, algoritmo e annullamento del setup) o un tratto che non è un
/// blocco.
final class ReviewBlock {
  const ReviewBlock({
    required this.index,
    required this.kind,
    required this.firstMove,
    required this.endMove,
    required this.start,
    required this.duration,
    this.letter,
    this.variant = 0,
    this.isShortcut = false,
    this.hasError = false,
    this.parts = const [],
  });

  /// Il posto del blocco tra i blocchi della solve, da 0: lo stesso di
  /// `SolveAnalysis.segments`.
  final int index;

  /// Il tipo di blocco: spigoli, angoli o parità. Null per un tratto di mosse
  /// che non è stato riconosciuto come un blocco.
  final BlockKind? kind;

  /// La lettera del blocco; null per la parità e per un tratto non
  /// riconosciuto.
  final String? letter;

  /// Quale variante dell'algoritmo è stata eseguita, da 0: la parità ne ha
  /// più d'una, e le scorciatoie sono varianti della lettera.
  final int variant;

  /// Vero se il blocco è una scorciatoia al posto del blocco della lettera
  /// (in Speffz le J-perm per A e per C).
  final bool isShortcut;

  /// La prima mossa del blocco: un posto di [SolveReviewState.moves].
  final int firstMove;

  /// Una dopo l'ultima mossa del blocco.
  final int endMove;

  /// Le parti del blocco, nell'ordine: setup, algoritmo e annullamento del
  /// setup, senza quelle che non hanno mosse (una scorciatoia o la parità non
  /// hanno setup). Vuote per un tratto non riconosciuto, che non ha parti.
  /// Le parti coprono tutte le mosse del blocco, una dopo l'altra.
  final List<ReviewBlockPart> parts;

  /// Il tempo dalla prima mossa dell'esecuzione alla prima mossa del blocco.
  final Duration start;

  /// Il tempo dalla prima mossa del blocco alla prima del successivo, o alla
  /// fine dell'esecuzione per l'ultimo blocco: comprende quindi la pausa dopo
  /// le sue mosse, in cui l'utente ricorda la lettera seguente.
  final Duration duration;

  /// Vero se almeno una mossa del blocco sta in un punto d'errore.
  final bool hasError;

  /// Quante mosse ha il blocco.
  int get moveCount => endMove - firstMove;
}

/// Una lettera della memo messa a confronto con quella eseguita.
final class ReviewLetter {
  const ReviewLetter({
    required this.kind,
    this.expected,
    this.observed,
    this.segmentIndex,
    this.firstMove,
  });

  /// Come la lettera attesa e quella eseguita si corrispondono: uguali,
  /// scambiate, non riconosciuta, mancante o in più.
  final LetterEditKind kind;

  /// La lettera che la memo prevedeva in questo posto; null per una lettera in
  /// più.
  final String? expected;

  /// La lettera che l'utente ha eseguito; null se manca o se il blocco non è
  /// stato riconosciuto.
  final String? observed;

  /// Il posto, tra i blocchi, del blocco che l'utente ha eseguito per questa
  /// lettera; null se la lettera manca e non c'è niente da vedere.
  final int? segmentIndex;

  /// La prima mossa di quel blocco, dove la riproduzione può portarsi per
  /// rivederlo; null come [segmentIndex].
  final int? firstMove;

  /// Vero se la lettera eseguita non è quella attesa.
  bool get isDifference => kind != LetterEditKind.match;
}

/// Le lettere dell'esecuzione messe a confronto con la memo, e la parità.
final class ReviewLetters {
  ReviewLetters({
    required Iterable<ReviewLetter> edges,
    required Iterable<ReviewLetter> corners,
    required this.parityExpected,
    required this.parityPerformed,
    this.parityFirstMove,
  }) : edges = List<ReviewLetter>.unmodifiable(edges),
       corners = List<ReviewLetter>.unmodifiable(corners);

  /// Le lettere degli spigoli, nell'ordine della memo: tutte quelle attese e
  /// quelle eseguite in più.
  final List<ReviewLetter> edges;

  /// Le lettere degli angoli, come [edges].
  final List<ReviewLetter> corners;

  /// Vero se la memo degli spigoli ha un numero dispari di lettere, quindi
  /// serve l'algoritmo di parità.
  final bool parityExpected;

  /// Quante volte l'utente ha eseguito l'algoritmo di parità.
  final int parityPerformed;

  /// La prima mossa della prima parità eseguita: un posto di
  /// [SolveReviewState.moves]. Null se la parità non è stata eseguita.
  final int? parityFirstMove;

  /// Vero se la parità è stata eseguita quando serve e non quando non serve.
  /// Non dice se l'algoritmo è stato eseguito nel posto giusto: per quello ci
  /// sono le ipotesi sulle cause.
  bool get parityCorrect => parityPerformed == (parityExpected ? 1 : 0);

  /// Vero se tutte le lettere sono quelle attese e la parità è giusta.
  bool get isExact =>
      parityCorrect &&
      edges.every((letter) => !letter.isDifference) &&
      corners.every((letter) => !letter.isDifference);
}

/// Un errore di un DNF come lo mostra la schermata: un punto della solve con
/// tutte le cause compatibili e le mosse che l'utente ha eseguito in quel
/// punto.
///
/// Le ipotesi di [SolveReviewState.hypotheses] sono una per causa e per
/// punto; qui le cause dello stesso punto stanno insieme, così la schermata
/// scrive il punto una volta sola e le cause sotto. Gli errori sono numerati
/// nell'ordine in cui avvengono nella solve, perché l'utente possa
/// riferirsi a un errore per numero, nella nota.
final class ReviewError {
  /// Crea un errore. Le liste si copiano e non si possono modificare.
  ReviewError({
    required this.index,
    required this.point,
    required Iterable<ErrorCause> causes,
    Iterable<ReviewMove> moves = const [],
  }) : causes = List<ErrorCause>.unmodifiable(causes),
       moves = List<ReviewMove>.unmodifiable(moves);

  /// Il posto dell'errore tra quelli della solve, da 0, nell'ordine in cui
  /// avvengono.
  final int index;

  /// Il numero dell'errore come lo legge l'utente: da 1.
  int get number => index + 1;

  /// Dove si verifica: il tipo di blocco, la lettera e le mosse interessate.
  final ErrorPoint point;

  /// Le cause compatibili con l'errore, senza ripetizioni, nell'ordine di
  /// [ErrorCause]. Sono possibilità, non certezze.
  final List<ErrorCause> causes;

  /// Le mosse eseguite nel punto, da [ErrorPoint.firstMove] a
  /// [ErrorPoint.endMove], nell'ordine. Vuote se l'errore non ha mosse (una
  /// lettera dimenticata, la parità mancante).
  final List<ReviewMove> moves;

  /// Vero se l'errore ha delle mosse da vedere: la riproduzione può portarsi
  /// alla prima.
  bool get hasMoves => point.moveCount > 0;
}

/// Da dove l'analisi della revisione prende le setup moves e gli algoritmi con
/// cui riconosce i blocchi.
enum ReviewSetupMoves {
  /// Quelli salvati nel tentativo: l'utente li aveva quando ha fatto la solve
  /// (per le solve salvate prima della F8 sono quelli di default).
  attempt,

  /// Quelli in uso adesso: la solve si rianalizza con le setup moves e gli
  /// algoritmi che l'utente ha oggi, senza cambiare la solve salvata.
  current,
}

/// Tutto ciò che la schermata di revisione mostra di una solve, in
/// un'istantanea: l'esito con i tempi, le mosse con i blocchi, le lettere
/// eseguite e attese, le cause possibili degli errori e la nota dell'utente.
///
/// La schermata la costruisce con `SolveReviewPresenter.review` all'apertura e
/// di nuovo quando l'utente sceglie altre setup moves per l'analisi
/// ([setupMoves]): la solve salvata non cambia, a parte la nota, che il
/// deposito riscrive e la schermata rilegge. Per i metodi di cui l'app non
/// riconosce i blocchi mancano blocchi, lettere e ipotesi ([hasAnalysis]
/// falso): restano l'esito, i tempi e le mosse.
final class SolveReviewState {
  SolveReviewState({
    required this.id,
    required this.savedAt,
    required this.result,
    required Iterable<ReviewMove> moves,
    Iterable<ReviewBlock> blocks = const [],
    this.letters,
    Iterable<ErrorHypothesis> hypotheses = const [],
    this.plusTwo,
    this.isExplained = true,
    this.note = '',
    this.userCauses = const {},
    this.scramble = '',
    this.orientation = Orientation.standard,
    this.setupMoves = ReviewSetupMoves.attempt,
  }) : moves = List<ReviewMove>.unmodifiable(moves),
       blocks = List<ReviewBlock>.unmodifiable(blocks),
       hypotheses = List<ErrorHypothesis>.unmodifiable(hypotheses);

  /// L'id con cui il deposito ritrova la solve.
  final int id;

  /// L'istante del salvataggio, in UTC.
  final DateTime savedAt;

  /// L'esito e i tempi di memo, esecuzione e totale.
  final AttemptResult result;

  /// Le mosse dell'esecuzione, nell'ordine; vuote se l'esecuzione non è
  /// cominciata.
  final List<ReviewMove> moves;

  /// I blocchi in cui l'esecuzione si divide, uno dopo l'altro: coprono tutte
  /// le mosse. Vuoti senza analisi o senza mosse.
  final List<ReviewBlock> blocks;

  /// Le lettere eseguite e quelle attese, o null senza analisi.
  final ReviewLetters? letters;

  /// Le cause possibili degli errori di un DNF, ognuna con il punto della solve
  /// in cui si verifica; vuote per un successo e per un +2. Le ipotesi sono
  /// possibilità compatibili con ciò che l'utente ha fatto, non certezze.
  final List<ErrorHypothesis> hypotheses;

  /// La prova di un +2: le mosse in più o la mossa che manca per risolvere il
  /// cubo; null per gli altri esiti.
  final PlusTwoEvidence? plusTwo;

  /// Falso solo per un DNF di cui nessuna causa spiega l'errore: la schermata
  /// lo dice e lascia all'utente di guardare le mosse.
  final bool isExplained;

  /// La nota che l'utente ha scritto sulla solve; vuota se non ne ha scritte.
  final String note;

  /// Le cause che l'utente ritiene più adatte alla solve, scelte tra tutte e
  /// sette: nessuna, una o più. Sono della solve intera, non di un errore.
  final Set<ErrorCause> userCauses;

  /// Lo scramble in notazione, le mosse separate da uno spazio, con il bianco
  /// in alto e il verde davanti: come lo ha eseguito l'utente.
  final String scramble;

  /// Come l'utente teneva il cubo da memo ed esecuzione. Le [moves] sono
  /// scritte per questo orientamento, lo scramble no.
  final Orientation orientation;

  /// Le setup moves e gli algoritmi con cui è fatta l'analisi (blocchi,
  /// lettere e ipotesi): quelli del tentativo o quelli attuali.
  final ReviewSetupMoves setupMoves;

  /// Vero se la solve è stata analizzata: ci sono blocchi e lettere da
  /// mostrare.
  bool get hasAnalysis => letters != null;

  /// Le cause delle ipotesi, senza ripetizioni e nell'ordine di [ErrorCause].
  List<ErrorCause> get causes => [
    for (final cause in ErrorCause.values)
      if (hypotheses.any((hypothesis) => hypothesis.cause == cause)) cause,
  ];

  /// Gli errori di un DNF: le [hypotheses] raggruppate per punto, ognuno con
  /// le sue cause e le mosse eseguite in quel punto. Sono nell'ordine delle
  /// ipotesi, cioè quello in cui gli errori avvengono nella solve; vuoti per un
  /// successo e per un +2.
  late final List<ReviewError> errors = _groupErrors(hypotheses, moves);

  /// Il posto del blocco che contiene la mossa [moveIndex], o null se nessun
  /// blocco la contiene (senza analisi, o un posto fuori dalle mosse).
  int? blockOfMove(int moveIndex) {
    for (final block in blocks) {
      if (moveIndex >= block.firstMove && moveIndex < block.endMove) {
        return block.index;
      }
    }
    return null;
  }
}

/// Raggruppa [hypotheses] per punto: un errore per ogni punto diverso, nel
/// posto in cui il punto compare per la prima volta, con le cause dei punti
/// uguali (senza ripetizioni) e le [moves] che stanno tra la prima e l'ultima
/// mossa del punto.
List<ReviewError> _groupErrors(
  List<ErrorHypothesis> hypotheses,
  List<ReviewMove> moves,
) {
  final causesOfPoint = <ErrorPoint, List<ErrorCause>>{};
  for (final hypothesis in hypotheses) {
    final causes = causesOfPoint.putIfAbsent(hypothesis.point, () => []);
    if (!causes.contains(hypothesis.cause)) {
      causes.add(hypothesis.cause);
    }
  }
  final errors = <ReviewError>[];
  for (final entry in causesOfPoint.entries) {
    final point = entry.key;
    errors.add(
      ReviewError(
        index: errors.length,
        point: point,
        causes: entry.value,
        moves: [
          for (final move in moves)
            if (move.index >= point.firstMove && move.index < point.endMove)
              move,
        ],
      ),
    );
  }
  return errors;
}
