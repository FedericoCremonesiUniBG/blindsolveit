import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

/// Il presenter della schermata di revisione: traduce una solve salvata nello
/// stato che la schermata mostra.
///
/// Rianalizza il tentativo con [SolveAnalyzer] a ogni apertura: l'analisi non
/// si salva, quindi i miglioramenti dell'analizzatore valgono anche per le
/// solve già salvate. Non tiene stato e non conosce Flutter: la riproduzione
/// sulla scena 3D è di `SolveReplay`.
///
/// **Setup moves.** L'analisi usa di norma le setup moves e gli algoritmi
/// salvati nel tentativo: sono quelli che l'utente aveva quando ha fatto la
/// solve. Se li ha cambiati dopo, con [review] può chiedere di rianalizzare la
/// solve con quelli attuali (card #83). Vale solo per quella revisione: il
/// tentativo salvato e le sue preferenze non cambiano.
///
/// **Punti d'errore.** Una mossa è segnalata ([ReviewMove.isFlagged]) se sta in
/// un punto di un'ipotesi sulle cause o tra le mosse del +2, e lo stesso vale
/// per il blocco che la contiene ([ReviewBlock.hasError]). Un errore senza
/// mosse (una lettera dimenticata, la parità mancante) non segnala niente: lo
/// dice l'ipotesi, e la lettera mancante compare nel confronto delle lettere.
/// Il posto delle lettere mancanti è indicativo, perché l'allineamento con la
/// memo non sa dove l'utente le ha perse.
final class SolveReviewPresenter {
  /// Crea il presenter. [analyzer] è l'analizzatore da usare: quello di
  /// default riconosce i blocchi con le setup moves e gli algoritmi salvati
  /// nelle preferenze di ogni tentativo, o con quelli di default per i
  /// tentativi salvati prima della F8.
  const SolveReviewPresenter({this.analyzer = const SolveAnalyzer()});

  final SolveAnalyzer analyzer;

  /// Lo stato della revisione di [saved].
  ///
  /// Con [currentSetupMoves] i blocchi si riconoscono con quelle setup moves e
  /// quegli algoritmi, con lo schema di lettere del tentativo, al posto di
  /// quelli salvati nel tentativo; senza, valgono quelli del tentativo. Lo
  /// stato dice quali sono stati usati ([SolveReviewState.setupMoves]).
  SolveReviewState review(
    SavedAttempt saved, {
    SetupMovesData? currentSetupMoves,
  }) {
    final chosen = _analyzerFor(saved, currentSetupMoves);
    final analysis = chosen.analyze(saved.attempt);
    final diagnosis = analysis.diagnosis;
    final hypotheses = diagnosis?.hypotheses ?? const [];
    final plusTwo = diagnosis?.plusTwo;
    // Solo i punti con almeno una mossa: gli errori senza mosse (una lettera
    // dimenticata) non segnalano niente.
    final ranges = <(int, int)>[
      for (final hypothesis in hypotheses)
        if (hypothesis.point.moveCount > 0)
          (hypothesis.point.firstMove, hypothesis.point.endMove),
      if (plusTwo != null && plusTwo.endMove > plusTwo.firstMove)
        (plusTwo.firstMove, plusTwo.endMove),
    ];
    bool isFlagged(int index) =>
        ranges.any((range) => index >= range.$1 && index < range.$2);
    bool overlaps(ExecutionSegment segment) => ranges.any(
      (range) => range.$1 < segment.end && range.$2 > segment.start,
    );
    final executionTime = saved.attempt.executionTime;
    Duration elapsedAt(int index) => index < analysis.moves.length
        ? analysis.moves[index].elapsed
        : executionTime;
    final letters = analysis.letters;
    return SolveReviewState(
      id: saved.id,
      savedAt: saved.savedAt,
      result: saved.result,
      moves: [
        for (final move in analysis.moves)
          ReviewMove(
            index: move.index,
            notation: move.userMove.toString(),
            elapsed: move.elapsed,
            isFlagged: isFlagged(move.index),
          ),
      ],
      blocks: [
        for (var index = 0; index < analysis.segments.length; index++)
          _block(
            index,
            analysis.segments[index],
            start: elapsedAt(analysis.segments[index].start),
            end: elapsedAt(analysis.segments[index].end),
            hasError: overlaps(analysis.segments[index]),
            split: index < analysis.splits.length
                ? analysis.splits[index]
                : null,
          ),
      ],
      letters: letters == null
          ? null
          : ReviewLetters(
              edges: _lettersOf(letters.edges, analysis.segments),
              corners: _lettersOf(letters.corners, analysis.segments),
              parityExpected: letters.parityExpected,
              parityPerformed: letters.parityPerformed,
              parityFirstMove: _firstParityMove(analysis.segments),
            ),
      hypotheses: hypotheses,
      plusTwo: plusTwo,
      isExplained: diagnosis?.isExplained ?? true,
      note: saved.note,
      userCauses: saved.userCauses,
      scramble: saved.attempt.scramble.join(' '),
      orientation: saved.attempt.preferences.orientation,
      setupMoves: currentSetupMoves == null
          ? ReviewSetupMoves.attempt
          : ReviewSetupMoves.current,
    );
  }

  /// L'analizzatore da usare per [saved]: [analyzer] se non ci sono setup
  /// moves attuali, altrimenti uno che usa [currentSetupMoves] con lo schema
  /// di lettere del tentativo e gli stessi limiti di [analyzer].
  SolveAnalyzer _analyzerFor(
    SavedAttempt saved,
    SetupMovesData? currentSetupMoves,
  ) {
    if (currentSetupMoves == null) {
      return analyzer;
    }
    return SolveAnalyzer(
      setupMoves: SetupMovesManager(
        scheme: saved.attempt.preferences.scheme,
        data: currentSetupMoves,
      ),
      maxCancelled: analyzer.maxCancelled,
    );
  }

  /// La prima mossa della prima parità riconosciuta, o null se non ce ne
  /// sono.
  int? _firstParityMove(List<ExecutionSegment> segments) {
    for (final segment in segments) {
      if (segment is RecognizedBlock && segment.kind == BlockKind.parity) {
        return segment.start;
      }
    }
    return null;
  }

  ReviewBlock _block(
    int index,
    ExecutionSegment segment, {
    required Duration start,
    required Duration end,
    required bool hasError,
    required BlockSplit? split,
  }) {
    return switch (segment) {
      RecognizedBlock(
        :final kind,
        :final letter,
        :final variant,
        :final isShortcut,
      ) =>
        ReviewBlock(
          index: index,
          kind: kind,
          letter: letter,
          variant: variant,
          isShortcut: isShortcut,
          firstMove: segment.start,
          endMove: segment.end,
          start: start,
          duration: end - start,
          hasError: hasError,
          parts: _partsOf(segment, split),
        ),
      UnrecognizedStretch() => ReviewBlock(
        index: index,
        kind: null,
        firstMove: segment.start,
        endMove: segment.end,
        start: start,
        duration: end - start,
        hasError: hasError,
      ),
    };
  }

  /// Le parti di un blocco riconosciuto, una dopo l'altra, senza quelle che
  /// non hanno mosse. Vuote senza la divisione del blocco.
  List<ReviewBlockPart> _partsOf(ExecutionSegment segment, BlockSplit? split) {
    if (split == null) {
      return const [];
    }
    final parts = <ReviewBlockPart>[];
    var first = segment.start;
    for (final part in BlockPart.values) {
      final count = split.countOf(part);
      if (count > 0) {
        parts.add(
          ReviewBlockPart(part: part, firstMove: first, endMove: first + count),
        );
      }
      first += count;
    }
    return parts;
  }

  /// Le lettere di [comparison], una per passo dell'allineamento con la memo.
  List<ReviewLetter> _lettersOf(
    MemoComparison comparison,
    List<ExecutionSegment> segments,
  ) {
    return [
      for (final edit in comparison.alignment.edits)
        _letter(edit, comparison.observed, segments),
    ];
  }

  ReviewLetter _letter(
    LetterEdit edit,
    List<ObservedLetter> observed,
    List<ExecutionSegment> segments,
  ) {
    final observedIndex = edit.observedIndex;
    final segmentIndex = observedIndex == null
        ? null
        : observed[observedIndex].segmentIndex;
    return ReviewLetter(
      kind: edit.kind,
      expected: edit.expected,
      observed: edit.observed,
      segmentIndex: segmentIndex,
      firstMove: segmentIndex == null ? null : segments[segmentIndex].start,
    );
  }
}
