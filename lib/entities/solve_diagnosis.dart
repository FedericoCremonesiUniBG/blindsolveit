import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Le sette cause di un errore in una solve con Old Pochmann, quelle dei
/// requisiti.
///
/// Dalle sole mosse non sempre si distingue una causa dall'altra: una lettera
/// sbagliata eseguita per intero può venire da [memo], da [recall] o da
/// [wrongSetup]. In quei casi l'analisi dà tutte le cause compatibili, come
/// ipotesi.
enum ErrorCause {
  /// Memorizzazione: l'utente ha memorizzato una lettera sbagliata guardando
  /// uno sticker (per esempio ha dato la lettera A allo sticker che è L).
  memo,

  /// Dimenticanza di pezzi: l'utente pensa di aver finito la memorizzazione,
  /// ma restano pezzi non risolti che le lettere non coprono (cicli di scambi,
  /// o semplici spigoli capovolti e angoli girati).
  forgottenPieces,

  /// Richiamo: durante l'esecuzione l'utente si ricorda una lettera sbagliata
  /// anche se l'aveva memorizzata giusta (V al posto di W).
  recall,

  /// Setup scelto sbagliato: l'utente ricorda la lettera giusta ma esegue il
  /// setup (e l'annullamento) di un'altra lettera.
  wrongSetup,

  /// Errore sull'algoritmo di parità: l'utente si dimentica di eseguirlo
  /// quando ha memorizzato un numero dispari di lettere degli spigoli, oppure
  /// lo esegue quando non serve, con un numero pari, oppure lo esegue in un
  /// momento sbagliato, non in mezzo alle due esecuzioni (spigoli e angoli).
  /// Se il numero delle lettere è già sbagliato la causa sono le lettere, non
  /// la parità.
  parityError,

  /// Esecuzione del setup o del suo annullamento: le mosse non sono quelle di
  /// nessuna lettera del cubo (per esempio R2 U2).
  setupExecution,

  /// Esecuzione dell'algoritmo: le mosse dell'algoritmo di scambio o di
  /// parità sono eseguite in modo errato (una mossa in più, in meno o
  /// diversa).
  algorithmExecution,
}

/// Come si sbaglia con l'algoritmo di parità: manca, è eseguito senza che
/// serva, o è eseguito nel posto sbagliato.
enum ParityFault {
  /// L'algoritmo serve e non è stato eseguito.
  forgotten,

  /// L'algoritmo è stato eseguito e non serviva.
  unneeded,

  /// L'algoritmo serviva ed è stato eseguito, ma non in mezzo alle due
  /// esecuzioni, quella degli spigoli e quella degli angoli.
  misplaced,
}

/// Il punto della solve in cui si verifica un errore: il tipo di blocco, il
/// posto della lettera nella memo attesa e le mosse interessate.
///
/// Il tipo di blocco manca ([kind] null) per un tratto di mosse di cui non si
/// sa se è degli spigoli, degli angoli o della parità: il punto dice solo
/// dove sono le mosse.
///
/// Le mosse sono contate come i posti di `SolveAnalysis.moves`: l'errore
/// comincia a [firstMove] e finisce prima di [endMove]. Quando una lettera
/// o l'algoritmo di parità manca non ci sono mosse da indicare: [firstMove] e
/// [endMove] coincidono e sono il posto in cui doveva cominciare.
final class ErrorPoint {
  /// Crea il punto di un errore. Le liste si copiano e non si possono
  /// modificare.
  ///
  /// Lancia un [AssertionError] (solo con le asserzioni attive) se le mosse
  /// non sono in ordine.
  ErrorPoint({
    required this.kind,
    required this.firstMove,
    required this.endMove,
    this.letterIndex,
    this.segmentIndex,
    ParityFault? parityFault,
    Iterable<String> expected = const [],
    Iterable<String> observed = const [],
  }) : _parityFault = parityFault,
       expected = List<String>.unmodifiable(expected),
       observed = List<String>.unmodifiable(observed),
       assert(
         firstMove >= 0 && endMove >= firstMove,
         'Le mosse del punto non sono in ordine',
       ),
       assert(
         parityFault == null || kind == BlockKind.parity,
         "L'errore di parità è solo dei punti di parità",
       );

  /// Il tipo di blocco: spigoli, angoli o parità. Null per un tratto non
  /// assegnato a nessuno dei tre.
  final BlockKind? kind;

  /// La prima mossa interessata, o il posto in cui doveva cominciare una
  /// lettera mancante.
  final int firstMove;

  /// Una dopo l'ultima mossa interessata: come [firstMove] se non ce ne sono.
  final int endMove;

  /// Il posto, da 0, della prima lettera interessata nella memo attesa di
  /// [kind], o null se il punto non è una lettera della memo (la parità, un
  /// tratto di mosse in più).
  final int? letterIndex;

  /// Il posto in `SolveAnalysis.segments` del blocco o del tratto interessato,
  /// o null se manca (una lettera mancante, la parità dimenticata).
  final int? segmentIndex;

  /// L'errore di parità dato alla nascita del punto, o null se lo si ricava
  /// dal [segmentIndex].
  final ParityFault? _parityFault;

  /// Le lettere attese in questo punto: una per una lettera sbagliata, più
  /// d'una per una serie di lettere mancanti, nessuna per le mosse in più.
  final List<String> expected;

  /// Le lettere eseguite in questo punto: una per una lettera sbagliata o in
  /// più, nessuna se manca o se il blocco non è stato riconosciuto.
  final List<String> observed;

  /// Quante mosse ha il punto.
  int get moveCount => endMove - firstMove;

  /// Per un punto di parità, se l'algoritmo manca (nessun blocco), è stato
  /// eseguito senza che servisse o nel posto sbagliato (il suo blocco in
  /// [segmentIndex] in tutti e due i casi). Null per gli altri tipi di blocco.
  ///
  /// Se alla nascita del punto non è stato dato, si ricava dal
  /// [segmentIndex]: senza blocco l'algoritmo manca, con un blocco non
  /// serviva. Il posto sbagliato va quindi sempre indicato.
  ParityFault? get parityFault {
    if (kind != BlockKind.parity) {
      return null;
    }
    return _parityFault ??
        (segmentIndex == null ? ParityFault.forgotten : ParityFault.unneeded);
  }

  @override
  bool operator ==(Object other) =>
      other is ErrorPoint &&
      other.kind == kind &&
      other.firstMove == firstMove &&
      other.endMove == endMove &&
      other.letterIndex == letterIndex &&
      other.segmentIndex == segmentIndex &&
      other.parityFault == parityFault &&
      _sameLetters(other.expected, expected) &&
      _sameLetters(other.observed, observed);

  @override
  int get hashCode => Object.hash(
    kind,
    firstMove,
    endMove,
    letterIndex,
    segmentIndex,
    parityFault,
    Object.hashAll(expected),
    Object.hashAll(observed),
  );

  @override
  String toString() =>
      'ErrorPoint(${kind?.name ?? 'no kind'}, moves $firstMove..$endMove'
      '${letterIndex == null ? '' : ', letter #$letterIndex'}'
      '${parityFault == null ? '' : ', ${parityFault!.name}'}'
      '${expected.isEmpty ? '' : ', expected $expected'}'
      '${observed.isEmpty ? '' : ', observed $observed'})';
}

/// Una causa compatibile con un errore, con il punto della solve in cui si
/// verifica.
final class ErrorHypothesis {
  const ErrorHypothesis(this.cause, this.point);

  /// La causa.
  final ErrorCause cause;

  /// Dove si verifica.
  final ErrorPoint point;

  @override
  bool operator ==(Object other) =>
      other is ErrorHypothesis && other.cause == cause && other.point == point;

  @override
  int get hashCode => Object.hash(cause, point);

  @override
  String toString() => 'ErrorHypothesis(${cause.name}, $point)';
}

/// Come si spiega la penalità di un +2: l'ultima mossa in più o mancante.
enum PlusTwoKind {
  /// Il cubo era risolto e l'utente ha fatto ancora una mossa (o due quarti di
  /// giro): senza le mosse in più sarebbe un successo.
  extraMoves,

  /// L'utente si è fermato una mossa prima di risolvere: con la mossa di
  /// [PlusTwoEvidence.correction] il cubo sarebbe risolto.
  missingMove,
}

/// L'evidenza di un +2: il cubo è a una sola mossa di faccia dal risolto, e
/// l'ultima mossa dell'esecuzione è in più oppure manca.
///
/// Se il cubo era risolto una o due mosse prima della fine, sono le mosse
/// dalla [firstMove] in poi a essere in più ([PlusTwoKind.extraMoves]).
/// Altrimenti manca una mossa, [correction], che andava eseguita dopo
/// l'ultima ([PlusTwoKind.missingMove]).
final class PlusTwoEvidence {
  /// Crea l'evidenza. Lancia un [AssertionError] (solo con le asserzioni
  /// attive) se le mosse non sono in ordine.
  const PlusTwoEvidence({
    required this.kind,
    required this.firstMove,
    required this.endMove,
    required this.correction,
    required this.userCorrection,
  }) : assert(
         firstMove >= 0 && endMove >= firstMove,
         'Le mosse non sono in ordine',
       );

  /// Se le mosse sono in più o se ne manca una.
  final PlusTwoKind kind;

  /// Con [PlusTwoKind.extraMoves] la prima mossa in più; con
  /// [PlusTwoKind.missingMove] il numero delle mosse, cioè il posto in cui
  /// manca quella da fare.
  final int firstMove;

  /// Una dopo l'ultima mossa in più; come [firstMove] se la mossa manca.
  final int endMove;

  /// La mossa di faccia, nella forma del cubo, che dal cubo com'è finito lo
  /// risolve.
  final Move correction;

  /// La stessa mossa nel riferimento dell'utente.
  final FaceMove userCorrection;

  @override
  bool operator ==(Object other) =>
      other is PlusTwoEvidence &&
      other.kind == kind &&
      other.firstMove == firstMove &&
      other.endMove == endMove &&
      other.correction == correction &&
      other.userCorrection == userCorrection;

  @override
  int get hashCode =>
      Object.hash(kind, firstMove, endMove, correction, userCorrection);

  @override
  String toString() =>
      'PlusTwoEvidence(${kind.name}, moves $firstMove..$endMove, '
      'correction $userCorrection)';
}

/// Le cause dell'esito di una solve: ciò che l'analisi ne ricava per la
/// revisione.
///
/// Con un DNF ci sono le [hypotheses], le cause compatibili con gli errori
/// trovati, ognuna con il suo punto: sono ordinate per punto della solve e,
/// a parità, nell'ordine di [ErrorCause]. Con un +2 c'è [plusTwo]. Con un
/// successo non c'è niente. Un DNF senza ipotesi è una solve che l'analisi non
/// riesce a spiegare ([isExplained] falso).
final class SolveDiagnosis {
  /// Crea la diagnosi dell'esito [outcome]. La lista si copia e non si può
  /// modificare.
  SolveDiagnosis({
    required this.outcome,
    Iterable<ErrorHypothesis> hypotheses = const [],
    this.plusTwo,
  }) : hypotheses = List<ErrorHypothesis>.unmodifiable(hypotheses);

  /// L'esito della solve.
  final Outcome outcome;

  /// Le ipotesi sulle cause, solo con un DNF.
  final List<ErrorHypothesis> hypotheses;

  /// L'evidenza dell'ultima mossa in più o mancante, solo con un +2.
  final PlusTwoEvidence? plusTwo;

  /// Le cause che compaiono tra le ipotesi, senza ripetizioni e nell'ordine
  /// di [ErrorCause].
  List<ErrorCause> get causes => [
    for (final cause in ErrorCause.values)
      if (hypotheses.any((hypothesis) => hypothesis.cause == cause)) cause,
  ];

  /// Le ipotesi con la causa [cause].
  List<ErrorHypothesis> hypothesesFor(ErrorCause cause) => [
    for (final hypothesis in hypotheses)
      if (hypothesis.cause == cause) hypothesis,
  ];

  /// Vero se l'analisi ha una spiegazione dell'esito: sempre con un
  /// successo, con un +2 se c'è l'evidenza, con un DNF se c'è almeno
  /// un'ipotesi.
  bool get isExplained => switch (outcome) {
    Outcome.success => true,
    Outcome.plusTwo => plusTwo != null,
    Outcome.dnf => hypotheses.isNotEmpty,
  };

  @override
  String toString() =>
      'SolveDiagnosis(${outcome.name}, ${hypotheses.length} ipotesi'
      '${plusTwo == null ? '' : ', $plusTwo'})';
}

bool _sameLetters(List<String> a, List<String> b) {
  if (a.length != b.length) {
    return false;
  }
  for (var i = 0; i < a.length; i++) {
    if (a[i] != b[i]) {
      return false;
    }
  }
  return true;
}
