import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';
import 'package:blindsolveit/use_cases/stretch_diagnoser.dart';

/// Dalle lettere eseguite e dai blocchi di una solve con DNF ricava le cause
/// compatibili con gli errori, come ipotesi, ognuna con il punto della solve.
///
/// Le regole seguono i requisiti, e quando le sole mosse non distinguono due
/// cause le danno tutte e due:
///
/// - una lettera sbagliata eseguita per intero (il blocco è riconosciuto, ma è
///   di un'altra lettera) può venire dalla **memorizzazione**, dal
///   **richiamo** o dalla **scelta del setup**: le mosse sono quelle di un
///   blocco corretto della lettera sbagliata;
/// - una lettera eseguita in più viene dalla memorizzazione o dal richiamo;
/// - le lettere mancanti sono **dimenticanza di pezzi** se sono uno o più
///   cicli interi della memo, cioè pezzi che la memorizzazione non ha
///   coperto; se sono una parte di un ciclo, la lettera è stata persa dalla
///   memorizzazione o dal richiamo;
/// - l'algoritmo di parità dimenticato (le lettere degli spigoli sono in
///   numero dispari e manca), eseguito senza che serva (sono in numero pari)
///   o eseguito nel posto sbagliato (non in mezzo alle esecuzioni degli
///   spigoli e degli angoli) è l'**errore sulla parità**, ma solo se il
///   numero delle lettere eseguite ha la parità giusta: se è sbagliato è
///   colpa delle lettere, e la parità eseguita o no segue quel numero;
/// - un tratto non riconosciuto al posto di una lettera attesa è un errore di
///   **esecuzione**: [StretchDiagnoser] lo confronta con le mosse della
///   lettera attesa e dice se ha sbagliato il setup (o il suo annullamento),
///   l'algoritmo o tutti e due;
/// - un tratto non riconosciuto che non prende il posto di nessuna lettera
///   attesa è un errore di esecuzione di cui non si sa la parte: si danno
///   tutte e due le cause.
///
/// Un tratto che non è né degli spigoli né degli angoli (vedi
/// `LetterComparer.observe`) è un errore di esecuzione di cui non si sa né la
/// parte né il tipo di blocco: si danno tutte e due le cause, con un punto
/// senza tipo. Se la lettera attesa per un tratto non riconosciuto era
/// un'altra, il tratto si spiega come errore di esecuzione di quella attesa.
final class CauseClassifier {
  const CauseClassifier();

  static const _stretches = StretchDiagnoser();

  /// Le due cause di un errore di esecuzione di cui non si sa la parte.
  static const _executionCauses = [
    ErrorCause.setupExecution,
    ErrorCause.algorithmExecution,
  ];

  /// Le ipotesi sulle cause per le lettere [letters] e i [segments] di una
  /// solve che parte da [state] (il cubo dopo lo scramble) e ha le mosse
  /// [moves] nella forma del cubo, ordinate per punto della solve e, a parità,
  /// nell'ordine di [ErrorCause].
  ///
  /// [planner] è quello con cui sono state confrontate le lettere. Le [moves]
  /// servono per i tratti non riconosciuti. Se le lettere sono esatte, la
  /// parità è giusta e non ci sono tratti non assegnati non ci sono ipotesi.
  List<ErrorHypothesis> classify({
    required SolutionPlanner planner,
    required CubeState state,
    required LetterComparison letters,
    required List<ExecutionSegment> segments,
    required List<Move> moves,
  }) {
    final hypotheses = <ErrorHypothesis>[
      ..._hypothesesOfLetters(
        planner: planner,
        kind: BlockKind.edge,
        start: planner.edgeTrace(state),
        comparison: letters.edges,
        segments: segments,
        moves: moves,
        fallback: 0,
      ),
      ..._hypothesesOfLetters(
        planner: planner,
        kind: BlockKind.corner,
        start: planner.cornerTrace(state),
        comparison: letters.corners,
        segments: segments,
        moves: moves,
        fallback: moves.length,
      ),
      ..._hypothesesOfParity(letters, segments, moves.length),
      ..._hypothesesOfUnassigned(letters, segments),
    ];
    hypotheses.sort(_byPoint);
    return hypotheses;
  }

  /// Le ipotesi sulle lettere di un tipo di pezzi: [start] è il punto di
  /// partenza delle sue memo, [comparison] il confronto, [moves] le mosse
  /// della solve, e [fallback] il posto delle mosse per le lettere mancanti
  /// quando non c'è nessuna lettera eseguita intorno.
  List<ErrorHypothesis> _hypothesesOfLetters({
    required SolutionPlanner planner,
    required BlockKind kind,
    required MemoTrace start,
    required MemoComparison comparison,
    required List<ExecutionSegment> segments,
    required List<Move> moves,
    required int fallback,
  }) {
    final hypotheses = <ErrorHypothesis>[];
    final edits = comparison.alignment.edits;
    final cycleEnds = _cycleEnds(start, comparison.expected);
    var index = 0;
    while (index < edits.length) {
      final edit = edits[index];
      var next = index + 1;
      switch (edit.kind) {
        case LetterEditKind.match:
          break;
        case LetterEditKind.unrecognized:
          hypotheses.addAll(
            _hypothesesOfStretch(
              planner: planner,
              kind: kind,
              comparison: comparison,
              segments: segments,
              moves: moves,
              edit: edit,
            ),
          );
        case LetterEditKind.substitution:
          hypotheses.addAll(
            _hypothesesOfWrongLetter(kind, comparison, segments, edit),
          );
        case LetterEditKind.extra:
          hypotheses.addAll(
            edit.observed == null
                ? _hypothesesOfLooseStretch(kind, comparison, segments, edit)
                : _hypothesesOfExtraLetter(kind, comparison, segments, edit),
          );
        case LetterEditKind.missing:
          while (next < edits.length &&
              edits[next].kind == LetterEditKind.missing) {
            next++;
          }
          hypotheses.addAll(
            _hypothesesOfMissingRun(
              kind: kind,
              comparison: comparison,
              segments: segments,
              from: index,
              to: next,
              cycleEnds: cycleEnds,
              fallback: fallback,
            ),
          );
      }
      index = next;
    }
    return hypotheses;
  }

  /// Un tratto non riconosciuto al posto della lettera attesa di [edit]:
  /// l'utente ha cominciato la lettera ma ha sbagliato delle mosse. Il tratto
  /// si confronta con le mosse della lettera attesa (vedi [StretchDiagnoser]).
  List<ErrorHypothesis> _hypothesesOfStretch({
    required SolutionPlanner planner,
    required BlockKind kind,
    required MemoComparison comparison,
    required List<ExecutionSegment> segments,
    required List<Move> moves,
    required LetterEdit edit,
  }) {
    final item = comparison.observed[edit.observedIndex!];
    final segment = segments[item.segmentIndex];
    final point = _pointOfObserved(
      kind,
      item,
      segments,
      letterIndex: edit.expectedIndex,
      expected: [edit.expected!],
    );
    final causes = _stretches.diagnose(
      planner: planner,
      kind: kind,
      letter: edit.expected!,
      moves: moves.sublist(segment.start, segment.end),
    );
    return [for (final cause in causes) ErrorHypothesis(cause, point)];
  }

  /// Un tratto non riconosciuto che non prende il posto di nessuna lettera
  /// attesa: sono mosse in più e non si sa con quale blocco confrontarle,
  /// quindi non si sa se sbagliano il setup o l'algoritmo.
  List<ErrorHypothesis> _hypothesesOfLooseStretch(
    BlockKind kind,
    MemoComparison comparison,
    List<ExecutionSegment> segments,
    LetterEdit edit,
  ) {
    final point = _pointOfObserved(
      kind,
      comparison.observed[edit.observedIndex!],
      segments,
    );
    return [
      ErrorHypothesis(ErrorCause.setupExecution, point),
      ErrorHypothesis(ErrorCause.algorithmExecution, point),
    ];
  }

  /// Una lettera sbagliata eseguita per intero: memorizzazione, richiamo o
  /// scelta del setup.
  List<ErrorHypothesis> _hypothesesOfWrongLetter(
    BlockKind kind,
    MemoComparison comparison,
    List<ExecutionSegment> segments,
    LetterEdit edit,
  ) {
    final point = _pointOfObserved(
      kind,
      comparison.observed[edit.observedIndex!],
      segments,
      letterIndex: edit.expectedIndex,
      expected: [edit.expected!],
      observed: [edit.observed!],
    );
    return [
      ErrorHypothesis(ErrorCause.memo, point),
      ErrorHypothesis(ErrorCause.recall, point),
      ErrorHypothesis(ErrorCause.wrongSetup, point),
    ];
  }

  /// Una lettera eseguita in più: memorizzazione o richiamo.
  List<ErrorHypothesis> _hypothesesOfExtraLetter(
    BlockKind kind,
    MemoComparison comparison,
    List<ExecutionSegment> segments,
    LetterEdit edit,
  ) {
    final point = _pointOfObserved(
      kind,
      comparison.observed[edit.observedIndex!],
      segments,
      observed: [edit.observed!],
    );
    return [
      ErrorHypothesis(ErrorCause.memo, point),
      ErrorHypothesis(ErrorCause.recall, point),
    ];
  }

  /// Una serie di lettere mancanti, i passi da [from] a [to] (escluso): uno o
  /// più cicli interi sono pezzi dimenticati, una parte di un ciclo è una
  /// lettera persa.
  List<ErrorHypothesis> _hypothesesOfMissingRun({
    required BlockKind kind,
    required MemoComparison comparison,
    required List<ExecutionSegment> segments,
    required int from,
    required int to,
    required Set<int> cycleEnds,
    required int fallback,
  }) {
    final edits = comparison.alignment.edits;
    final first = edits[from].expectedIndex!;
    final last = edits[to - 1].expectedIndex!;
    final startsCycle = first == 0 || cycleEnds.contains(first - 1);
    final wholeCycles = startsCycle && cycleEnds.contains(last);
    final position = _positionOfMissing(
      comparison,
      segments,
      from,
      to,
      fallback,
    );
    final point = ErrorPoint(
      kind: kind,
      firstMove: position,
      endMove: position,
      letterIndex: first,
      expected: [for (var i = from; i < to; i++) edits[i].expected!],
    );
    return [
      if (wholeCycles)
        ErrorHypothesis(ErrorCause.forgottenPieces, point)
      else ...[
        ErrorHypothesis(ErrorCause.memo, point),
        ErrorHypothesis(ErrorCause.recall, point),
      ],
    ];
  }

  /// Gli errori sulla parità: l'algoritmo che serve e manca, nel posto tra gli
  /// spigoli e gli angoli, quello che serve ed è eseguito nel posto sbagliato,
  /// e quelli eseguiti senza che servano, ognuno nel suo blocco.
  ///
  /// Se il numero delle lettere degli spigoli eseguite non ha la parità che
  /// il cubo richiede, è un errore sulle lettere e non sulla parità: l'utente
  /// ha deciso in base alle sue lettere, e il suo errore è già nelle ipotesi.
  ///
  /// L'algoritmo giusto è uno solo, e sta in mezzo alle due esecuzioni: dopo
  /// tutti gli spigoli e prima di tutti gli angoli, o il contrario. Se ci sono
  /// più esecuzioni si tiene come giusta la prima che sta in mezzo (o la prima
  /// in assoluto, se nessuna sta in mezzo) e le altre sono in più.
  List<ErrorHypothesis> _hypothesesOfParity(
    LetterComparison letters,
    List<ExecutionSegment> segments,
    int moveCount,
  ) {
    final needed = letters.parityExpected;
    if (letters.edges.observed.length.isOdd != needed) {
      return const [];
    }
    final performed = [
      for (var index = 0; index < segments.length; index++)
        if (segments[index] case RecognizedBlock(kind: BlockKind.parity)) index,
    ];
    if (needed && performed.isEmpty) {
      final position = _positionOfParity(letters, segments, moveCount);
      return [
        ErrorHypothesis(
          ErrorCause.parityError,
          ErrorPoint(
            kind: BlockKind.parity,
            firstMove: position,
            endMove: position,
          ),
        ),
      ];
    }
    final kept = !needed
        ? null
        : performed.firstWhere(
            (index) => _isBetween(letters, index),
            orElse: () => performed.first,
          );
    return [
      for (final index in performed)
        if (index != kept)
          _parityHypothesis(segments, index, ParityFault.unneeded)
        else if (!_isBetween(letters, index))
          _parityHypothesis(segments, index, ParityFault.misplaced),
    ];
  }

  /// L'ipotesi di errore sulla parità per il blocco di parità di [segments] in
  /// [index].
  ErrorHypothesis _parityHypothesis(
    List<ExecutionSegment> segments,
    int index,
    ParityFault fault,
  ) => ErrorHypothesis(
    ErrorCause.parityError,
    ErrorPoint(
      kind: BlockKind.parity,
      firstMove: segments[index].start,
      endMove: segments[index].end,
      segmentIndex: index,
      parityFault: fault,
    ),
  );

  /// Vero se il blocco di [segments] in [index] sta in mezzo alle due
  /// esecuzioni: dopo tutti gli spigoli e prima di tutti gli angoli, o dopo
  /// tutti gli angoli e prima di tutti gli spigoli. Se mancano gli spigoli o
  /// gli angoli non c'è un in mezzo da controllare e il posto va bene.
  bool _isBetween(LetterComparison letters, int index) {
    final edges = letters.edges.observed;
    final corners = letters.corners.observed;
    if (edges.isEmpty || corners.isEmpty) {
      return true;
    }
    return (edges.last.segmentIndex < index &&
            index < corners.first.segmentIndex) ||
        (corners.last.segmentIndex < index && index < edges.first.segmentIndex);
  }

  /// Il posto dell'algoritmo di parità che manca: tra le due esecuzioni, cioè
  /// la fine dell'ultimo spigolo (o dell'ultimo angolo se gli angoli sono
  /// eseguiti per primi); senza angoli la fine dell'ultimo spigolo, senza
  /// spigoli l'inizio del primo angolo, e la fine delle mosse se non c'è
  /// niente.
  int _positionOfParity(
    LetterComparison letters,
    List<ExecutionSegment> segments,
    int moveCount,
  ) {
    final edges = letters.edges.observed;
    final corners = letters.corners.observed;
    if (edges.isNotEmpty &&
        corners.isNotEmpty &&
        corners.last.segmentIndex < edges.first.segmentIndex) {
      return segments[corners.last.segmentIndex].end;
    }
    if (edges.isNotEmpty) {
      return segments[edges.last.segmentIndex].end;
    }
    if (corners.isNotEmpty) {
      return segments[corners.first.segmentIndex].start;
    }
    return moveCount;
  }

  /// Il punto di una lettera eseguita: le mosse del suo blocco.
  ErrorPoint _pointOfObserved(
    BlockKind kind,
    ObservedLetter item,
    List<ExecutionSegment> segments, {
    int? letterIndex,
    List<String> expected = const [],
    List<String> observed = const [],
  }) {
    final segment = segments[item.segmentIndex];
    return ErrorPoint(
      kind: kind,
      firstMove: segment.start,
      endMove: segment.end,
      letterIndex: letterIndex,
      segmentIndex: item.segmentIndex,
      expected: expected,
      observed: observed,
    );
  }

  /// I tratti non riconosciuti che non sono né degli spigoli né degli angoli
  /// (nemmeno della parità, che ha spigoli prima e angoli dopo): sono mosse
  /// che non si sa con quale blocco confrontare, quindi non si sa se
  /// sbagliano il setup o l'algoritmo. Il punto non ha il tipo di blocco.
  List<ErrorHypothesis> _hypothesesOfUnassigned(
    LetterComparison letters,
    List<ExecutionSegment> segments,
  ) {
    return [
      for (final index in letters.unassigned)
        for (final cause in _executionCauses)
          ErrorHypothesis(
            cause,
            ErrorPoint(
              kind: null,
              firstMove: segments[index].start,
              endMove: segments[index].end,
              segmentIndex: index,
            ),
          ),
    ];
  }

  /// Il posto delle mosse in cui doveva comparire la lettera mancante dei
  /// passi da [from] a [to]: la fine dell'ultima lettera eseguita prima, o
  /// l'inizio della prima dopo, o [fallback] se non ce n'è nessuna.
  int _positionOfMissing(
    MemoComparison comparison,
    List<ExecutionSegment> segments,
    int from,
    int to,
    int fallback,
  ) {
    final edits = comparison.alignment.edits;
    for (var i = from - 1; i >= 0; i--) {
      final observedIndex = edits[i].observedIndex;
      if (observedIndex != null) {
        final item = comparison.observed[observedIndex];
        return segments[item.segmentIndex].end;
      }
    }
    for (var i = to; i < edits.length; i++) {
      final observedIndex = edits[i].observedIndex;
      if (observedIndex != null) {
        final item = comparison.observed[observedIndex];
        return segments[item.segmentIndex].start;
      }
    }
    return fallback;
  }

  /// I posti della [memo] dopo i quali un ciclo è chiuso, cioè dopo i quali il
  /// pezzo del buffer è tornato a posto: la lettera successiva non è più
  /// obbligata. Dentro un ciclo ogni lettera è obbligata dalla precedente, con
  /// un'unica scelta.
  Set<int> _cycleEnds(MemoTrace start, List<String> memo) {
    final ends = <int>{};
    var trace = start;
    for (var index = 0; index < memo.length; index++) {
      trace = trace.after(memo[index]);
      if (trace.nextLetters.length != 1) {
        ends.add(index);
      }
    }
    return ends;
  }

  /// L'ordine delle ipotesi: per punto della solve, poi per tipo di blocco,
  /// posto della lettera e causa.
  static int _byPoint(ErrorHypothesis a, ErrorHypothesis b) {
    final points = [
      a.point.firstMove.compareTo(b.point.firstMove),
      a.point.endMove.compareTo(b.point.endMove),
      (a.point.kind?.index ?? -1).compareTo(b.point.kind?.index ?? -1),
      (a.point.letterIndex ?? -1).compareTo(b.point.letterIndex ?? -1),
      a.cause.index.compareTo(b.cause.index),
    ];
    return points.firstWhere((order) => order != 0, orElse: () => 0);
  }
}
