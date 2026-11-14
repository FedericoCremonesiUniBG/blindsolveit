import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';
import 'package:blindsolveit/use_cases/block_segmenter.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

/// Analizza una solve finita: ne ricava le fasi, le mosse come le vede
/// l'utente e i blocchi di Old Pochmann, per la revisione.
///
/// Lavora su un [Attempt], con le preferenze con cui è stato fatto: non legge
/// le preferenze attuali e non tocca il deposito dei dati. Vale per ogni
/// esito, anche per un successo.
///
/// Per ora dà le fasi, la traduzione delle mosse e la divisione
/// dell'esecuzione in blocchi: la memo, che ha solo il suo tempo, e
/// l'esecuzione, con ogni mossa nella forma del cubo e in quella dell'utente
/// e i tratti riconosciuti come lettere, scorciatoie o parità.
class SolveAnalyzer {
  /// Crea l'analizzatore. [setupMoves] sono le setup moves e gli algoritmi che
  /// l'utente può aver eseguito: senza, quelli di default per lo schema del
  /// tentativo. [maxCancelled] è il numero massimo di sillabe di un blocco che
  /// possono cancellarsi con il blocco vicino (vedi [BlockSegmenter]).
  const SolveAnalyzer({this.setupMoves, this.maxCancelled = 8});

  /// Le setup moves e gli algoritmi con cui si riconoscono i blocchi, o null
  /// per quelli di default.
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
  /// I blocchi si cercano solo per Old Pochmann e solo se ci sono mosse:
  /// altrimenti `SolveAnalysis.segments` è vuota.
  SolveAnalysis analyze(Attempt attempt) {
    final orientation = attempt.preferences.orientation;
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
    return SolveAnalysis(
      attempt: attempt,
      result: const AttemptEvaluator().evaluate(attempt),
      moves: moves,
      segments: _segmentsOf(attempt.preferences, moves),
    );
  }

  /// I blocchi di Old Pochmann nelle [moves], o nessuno se non ci sono mosse
  /// o il metodo delle [preferences] è un altro.
  List<ExecutionSegment> _segmentsOf(
    AttemptPreferences preferences,
    List<AnalyzedMove> moves,
  ) {
    if (moves.isEmpty || preferences.method != Method.oldPochmann) {
      return const [];
    }
    final segmenter = BlockSegmenter(
      _patternsFor(preferences),
      maxCancelled: maxCancelled,
    );
    return segmenter.segment([for (final move in moves) move.cubeMove]);
  }

  /// I blocchi che l'utente può aver eseguito, per lo schema e il modo di
  /// tenere il cubo delle [preferences]: le lettere degli spigoli e degli
  /// angoli con setup, algoritmo e annullamento, le scorciatoie e la parità.
  ///
  /// Le lettere dei buffer non hanno blocco: non si scambiano con se stesse.
  List<BlockPattern> _patternsFor(AttemptPreferences preferences) {
    final scheme = preferences.scheme;
    final planner = SolutionPlanner(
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
      setupMoves: setupMoves,
    );
    final manager = planner.setupMoves;
    final patterns = <BlockPattern>[];
    for (final letter in scheme.letters) {
      if (manager.edgeSetup(letter) != null) {
        patterns.add(
          BlockPattern(
            kind: BlockKind.edge,
            letter: letter,
            moves: planner.edgeSequence(letter).cubeMoves,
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
      if (manager.cornerSetup(letter) != null) {
        patterns.add(
          BlockPattern(
            kind: BlockKind.corner,
            letter: letter,
            moves: planner.cornerSequence(letter).cubeMoves,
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
}
