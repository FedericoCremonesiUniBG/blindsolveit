import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';
import 'package:blindsolveit/use_cases/block_segmenter.dart';
import 'package:blindsolveit/use_cases/block_splitter.dart';
import 'package:blindsolveit/use_cases/cause_classifier.dart';
import 'package:blindsolveit/use_cases/letter_comparer.dart';
import 'package:blindsolveit/use_cases/plus_two_inspector.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

/// Analizza una solve finita: ne ricava le fasi, le mosse come le vede
/// l'utente, i blocchi di Old Pochmann e le lettere eseguite, per la
/// revisione.
///
/// Lavora su un [Attempt], con le preferenze con cui è stato fatto: non legge
/// le preferenze attuali e non tocca il deposito dei dati. Vale per ogni
/// esito, anche per un successo.
///
/// Per ora dà le fasi, la traduzione delle mosse, la divisione
/// dell'esecuzione in blocchi, il confronto delle lettere e le cause
/// dell'esito: la memo, che ha solo il suo tempo, e l'esecuzione, con ogni
/// mossa nella forma del cubo e in quella dell'utente e i tratti riconosciuti
/// come lettere, scorciatoie o parità e, per ogni blocco, la divisione in
/// setup, algoritmo e annullamento del setup (vedi [BlockSplitter]), le
/// lettere eseguite confrontate con le memo plausibili dello stato di
/// partenza, e le cause: le ipotesi sugli errori di un DNF (vedi
/// [CauseClassifier]) o l'evidenza di un +2 (vedi [PlusTwoInspector]).
class SolveAnalyzer {
  /// Crea l'analizzatore. [setupMoves] sono le setup moves e gli algoritmi che
  /// l'utente può aver eseguito: senza, quelli salvati nelle preferenze del
  /// tentativo (`AttemptPreferences.setupMoves`), o quelli di default se il
  /// tentativo non li ha. [maxCancelled] è il numero massimo di sillabe di un
  /// blocco che possono cancellarsi con il blocco vicino (vedi
  /// [BlockSegmenter]).
  const SolveAnalyzer({this.setupMoves, this.maxCancelled = 8});

  /// Le setup moves e gli algoritmi con cui si riconoscono i blocchi, per
  /// tutti i tentativi; null per usare quelli di ogni tentativo.
  final SetupMovesManager? setupMoves;

  /// Quante sillabe di un blocco possono cancellarsi con il blocco vicino.
  final int maxCancelled;

  /// L'analisi di [attempt].
  ///
  /// Il cubo comunica le mosse con i nomi delle sue facce (U è quella dal
  /// centro bianco). Per darle nel riferimento dell'utente si usa
  /// l'orientazione salvata nelle preferenze: la stessa per tutte le mosse,
  /// perché l'orientazione si assume fissa da memo in poi (il giroscopio non
  /// è usato).
  ///
  /// I blocchi e le lettere si cercano solo per Old Pochmann, e i blocchi solo
  /// se ci sono mosse: altrimenti `SolveAnalysis.segments` è vuota, e per un
  /// altro metodo anche `SolveAnalysis.letters` è null.
  SolveAnalysis analyze(Attempt attempt) {
    final preferences = attempt.preferences;
    final orientation = preferences.orientation;
    final start = attempt.executionStartedAt;
    final moves = <AnalyzedMove>[];
    // Senza mosse l'inizio dell'esecuzione non c'è: la lista resta vuota.
    if (start != null) {
      for (var index = 0; index < attempt.moves.length; index++) {
        final timed = attempt.moves[index];
        moves.add(
          AnalyzedMove(
            index: index,
            cubeMove: timed.move,
            userMove: orientation.writtenFor(timed.move),
            timestamp: timed.timestamp,
            elapsed: Duration(milliseconds: timed.timestamp - start),
          ),
        );
      }
    }
    if (preferences.method != Method.oldPochmann) {
      return SolveAnalysis(
        attempt: attempt,
        result: const AttemptEvaluator().evaluate(attempt),
        moves: moves,
      );
    }
    final planner = _plannerFor(preferences);
    final patterns = _patternsFor(planner);
    final segments = moves.isEmpty
        ? const <ExecutionSegment>[]
        : BlockSegmenter(
            patterns,
            maxCancelled: maxCancelled,
          ).segment([for (final move in moves) move.cubeMove]);
    final result = const AttemptEvaluator().evaluate(attempt);
    final letters = const LetterComparer().compare(
      planner: planner,
      state: attempt.scrambledState,
      segments: segments,
    );
    return SolveAnalysis(
      attempt: attempt,
      result: result,
      moves: moves,
      segments: segments,
      splits: _splitsOf(patterns, segments, moves),
      letters: letters,
      diagnosis: _diagnose(
        attempt: attempt,
        outcome: result.outcome,
        planner: planner,
        letters: letters,
        segments: segments,
        moves: [for (final move in moves) move.cubeMove],
      ),
    );
  }

  /// Le cause dell'esito: le ipotesi sugli errori con un DNF, l'evidenza
  /// dell'ultima mossa con un +2, niente con un successo.
  SolveDiagnosis _diagnose({
    required Attempt attempt,
    required Outcome outcome,
    required SolutionPlanner planner,
    required LetterComparison letters,
    required List<ExecutionSegment> segments,
    required List<Move> moves,
  }) {
    switch (outcome) {
      case Outcome.success:
        return SolveDiagnosis(outcome: outcome);
      case Outcome.plusTwo:
        return SolveDiagnosis(
          outcome: outcome,
          plusTwo: const PlusTwoInspector().inspect(
            scrambled: attempt.scrambledState,
            moves: [for (final timed in attempt.moves) timed.move],
            orientation: attempt.preferences.orientation,
          ),
        );
      case Outcome.dnf:
        return SolveDiagnosis(
          outcome: outcome,
          hypotheses: const CauseClassifier().classify(
            planner: planner,
            state: attempt.scrambledState,
            letters: letters,
            segments: segments,
            moves: moves,
          ),
        );
    }
  }

  /// Il pianificatore di Old Pochmann per lo schema e il modo di tenere il
  /// cubo delle [preferences]: i buffer sono quelli del metodo.
  SolutionPlanner _plannerFor(AttemptPreferences preferences) {
    final scheme = preferences.scheme;
    return SolutionPlanner(
      scheme: scheme,
      orientation: preferences.orientation,
      edgeBuffer: scheme.letterOfEdge(
        Method.oldPochmann.edgeBuffer,
        Orientation.standard,
      ),
      cornerBuffer: scheme.letterOfCorner(
        Method.oldPochmann.cornerBuffer,
        Orientation.standard,
      ),
      setupMoves:
          setupMoves ??
          SetupMovesManager(scheme: scheme, data: preferences.setupMoves),
    );
  }

  /// I blocchi che l'utente può aver eseguito, per lo schema e il modo di
  /// tenere il cubo di [planner]: le lettere degli spigoli e degli angoli con
  /// setup, algoritmo e annullamento, le scorciatoie e la parità.
  ///
  /// Le lettere dei buffer non hanno blocco: non si scambiano con se stesse.
  List<BlockPattern> _patternsFor(SolutionPlanner planner) {
    final scheme = planner.scheme;
    final manager = planner.setupMoves;
    final patterns = <BlockPattern>[];
    for (final letter in scheme.letters) {
      final edgeSetup = manager.edgeSetup(letter);
      if (edgeSetup != null) {
        patterns.add(
          _patternWithSetup(
            kind: BlockKind.edge,
            letter: letter,
            sequence: planner.edgeSequence(letter),
            setupSteps: edgeSetup.moves.length,
            algorithmSteps: manager.edgeAlgorithm.moves.length,
          ),
        );
      }
      final shortcuts = planner.edgeShortcutSequences(letter);
      for (var variant = 0; variant < shortcuts.length; variant++) {
        patterns.add(
          BlockPattern(
            kind: BlockKind.edge,
            letter: letter,
            variant: variant,
            isShortcut: true,
            moves: shortcuts[variant].cubeMoves,
          ),
        );
      }
    }
    for (final letter in scheme.letters) {
      final cornerSetup = manager.cornerSetup(letter);
      if (cornerSetup != null) {
        patterns.add(
          _patternWithSetup(
            kind: BlockKind.corner,
            letter: letter,
            sequence: planner.cornerSequence(letter),
            setupSteps: cornerSetup.moves.length,
            algorithmSteps: manager.cornerAlgorithm.moves.length,
          ),
        );
      }
    }
    final parity = planner.paritySequences();
    for (var variant = 0; variant < parity.length; variant++) {
      patterns.add(
        BlockPattern(
          kind: BlockKind.parity,
          variant: variant,
          moves: parity[variant].cubeMoves,
        ),
      );
    }
    return patterns;
  }

  /// Il blocco di [kind] e [letter] fatto da [sequence]: i primi
  /// [setupSteps] passi scritti sono il setup, i [algorithmSteps] seguenti
  /// l'algoritmo e gli ultimi l'annullamento del setup.
  ///
  /// Le lunghezze si contano in mosse del cubo: una wide o una slice sono
  /// una o due mosse del cubo e una rotazione nessuna, per cui non coincidono
  /// con i passi scritti.
  BlockPattern _patternWithSetup({
    required BlockKind kind,
    required String letter,
    required MoveSequence sequence,
    required int setupSteps,
    required int algorithmSteps,
  }) {
    final steps = sequence.cubeMovesByStep;
    var setupLength = 0;
    var undoLength = 0;
    for (var step = 0; step < steps.length; step++) {
      if (step < setupSteps) {
        setupLength += steps[step].length;
      } else if (step >= setupSteps + algorithmSteps) {
        undoLength += steps[step].length;
      }
    }
    return BlockPattern(
      kind: kind,
      letter: letter,
      moves: sequence.cubeMoves,
      setupLength: setupLength,
      undoLength: undoLength,
    );
  }

  /// Come si dividono le mosse di ogni blocco riconosciuto di [segments] in
  /// setup, algoritmo e annullamento del setup. Per i tratti non riconosciuti
  /// c'è null.
  List<BlockSplit?> _splitsOf(
    List<BlockPattern> patterns,
    List<ExecutionSegment> segments,
    List<AnalyzedMove> moves,
  ) {
    const splitter = BlockSplitter();
    return [
      for (final segment in segments)
        switch (segment) {
          final RecognizedBlock block => splitter.split(
            _patternOf(patterns, block),
            [
              for (var index = block.start; index < block.end; index++)
                moves[index].cubeMove,
            ],
          ),
          UnrecognizedStretch() => null,
        },
    ];
  }

  /// Il modello da cui il segmentatore ha tratto il [block].
  BlockPattern _patternOf(List<BlockPattern> patterns, RecognizedBlock block) {
    return patterns.firstWhere(
      (pattern) =>
          pattern.kind == block.kind &&
          pattern.letter == block.letter &&
          pattern.variant == block.variant &&
          pattern.isShortcut == block.isShortcut,
    );
  }
}
