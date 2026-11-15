import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/use_cases/memo_aligner.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

/// Ricostruisce le lettere che l'utente ha eseguito dai blocchi riconosciuti
/// di una solve e le confronta con le memo plausibili dello stato.
///
/// Le lettere degli spigoli e quelle degli angoli si confrontano ognuna con le
/// memo plausibili del proprio tipo (vedi [MemoAligner]); la parità si
/// confronta solo come presenza: serve, oppure no.
final class LetterComparer {
  const LetterComparer({this.aligner = const MemoAligner()});

  /// Il confronto di una lista di lettere con le memo plausibili.
  final MemoAligner aligner;

  /// Il confronto delle lettere dei [segments] di una solve con quelle di
  /// [planner] per [state], lo stato del cubo prima della prima mossa
  /// dell'esecuzione (con i nomi delle facce del cubo).
  ///
  /// Con [segments] vuota non c'è nessuna lettera: tutte quelle attese
  /// risultano mancanti.
  LetterComparison compare({
    required SolutionPlanner planner,
    required CubeState state,
    required List<ExecutionSegment> segments,
  }) {
    final observed = observe(
      segments,
      edgeLength: planner.edgeMemo(state).length,
      cornerLength: planner.cornerMemo(state).length,
    );
    return LetterComparison(
      edges: _compareLetters(planner.edgeTrace(state), observed.edges),
      corners: _compareLetters(planner.cornerTrace(state), observed.corners),
      parityExpected: planner.needsParity(state),
      parityPerformed: observed.parityBlocks,
      unassigned: observed.unassigned,
    );
  }

  /// Le lettere eseguite nei [segments], divise tra spigoli e angoli, con i
  /// blocchi di parità contati.
  ///
  /// Ogni blocco riconosciuto di spigoli o di angoli è una lettera. Un tratto
  /// non riconosciuto occupa il posto di una lettera, ma di quale tipo? Se i
  /// blocchi che lo precedono e lo seguono (senza contare la parità) sono dello
  /// stesso tipo, è di quel tipo. Se sono di tipo diverso, o se ce n'è uno
  /// solo, il tratto va al primo tipo a cui mancano ancora lettere, cioè
  /// quello per cui i blocchi riconosciuti e i tratti già attribuiti sono meno
  /// delle lettere della memo ([edgeLength] per gli spigoli, [cornerLength] per
  /// gli angoli), provando prima quello che precede. Se nessuno dei due ha
  /// lettere mancanti, o se non ci sono blocchi vicini, il tratto non è né
  /// degli spigoli né degli angoli e va in [ObservedLetters.unassigned].
  ObservedLetters observe(
    List<ExecutionSegment> segments, {
    required int edgeLength,
    required int cornerLength,
  }) {
    final kinds = [
      for (final segment in segments)
        segment is RecognizedBlock ? segment.kind : null,
    ];
    final before = _letterKindsBefore(kinds);
    final after = _letterKindsBefore(kinds.reversed.toList()).reversed.toList();
    final missing = {
      BlockKind.edge: edgeLength - kinds.where(_isEdge).length,
      BlockKind.corner: cornerLength - kinds.where(_isCorner).length,
    };

    final edges = <ObservedLetter>[];
    final corners = <ObservedLetter>[];
    final unassigned = <int>[];
    var parityBlocks = 0;
    for (var index = 0; index < segments.length; index++) {
      final segment = segments[index];
      switch (segment) {
        case RecognizedBlock(:final kind, :final letter):
          final item = ObservedLetter(segmentIndex: index, letter: letter);
          switch (kind) {
            case BlockKind.edge:
              edges.add(item);
            case BlockKind.corner:
              corners.add(item);
            case BlockKind.parity:
              parityBlocks++;
          }
        case UnrecognizedStretch():
          final stretchKind = _kindOfStretch(
            before[index],
            after[index],
            missing,
          );
          if (stretchKind == null) {
            unassigned.add(index);
            continue;
          }
          final item = ObservedLetter(segmentIndex: index);
          if (stretchKind == BlockKind.edge) {
            edges.add(item);
          } else {
            corners.add(item);
          }
          missing[stretchKind] = missing[stretchKind]! - 1;
      }
    }
    return ObservedLetters(
      edges: edges,
      corners: corners,
      parityBlocks: parityBlocks,
      unassigned: unassigned,
    );
  }

  /// Per ogni posto di [kinds], il tipo dell'ultimo blocco di spigoli o di
  /// angoli che lo precede (la parità e i tratti non contano), o null se non
  /// ce n'è.
  List<BlockKind?> _letterKindsBefore(List<BlockKind?> kinds) {
    final before = <BlockKind?>[];
    BlockKind? last;
    for (final kind in kinds) {
      before.add(last);
      if (kind == BlockKind.edge || kind == BlockKind.corner) {
        last = kind;
      }
    }
    return before;
  }

  /// Il tipo a cui va un tratto non riconosciuto che ha un blocco di tipo
  /// [previous] prima e uno di tipo [next] dopo, o null se non va a nessuno.
  /// [missing] dice quante lettere mancano ancora a ogni tipo.
  BlockKind? _kindOfStretch(
    BlockKind? previous,
    BlockKind? next,
    Map<BlockKind, int> missing,
  ) {
    if (previous != null && previous == next) {
      return previous;
    }
    if (previous != null && missing[previous]! > 0) {
      return previous;
    }
    if (next != null && missing[next]! > 0) {
      return next;
    }
    return null;
  }

  bool _isEdge(BlockKind? kind) => kind == BlockKind.edge;

  bool _isCorner(BlockKind? kind) => kind == BlockKind.corner;

  /// Il confronto delle lettere [observed] con le memo plausibili che
  /// cominciano da [start].
  MemoComparison _compareLetters(
    MemoTrace start,
    List<ObservedLetter> observed,
  ) {
    return MemoComparison(
      observed: observed,
      alignment: aligner.align(start, [
        for (final item in observed) item.letter,
      ]),
    );
  }
}
