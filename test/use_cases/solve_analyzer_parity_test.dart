import 'dart:math' show max;

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';

/// Uno scramble di 12 mosse che non capovolge spigoli e vuole la parità.
const _scramble = "R U2 L' D R2 F2 U' B2 R' D2 L U";

/// L'algoritmo di parità di Federico, la terza variante: 18 mosse.
const _federicoParity = "R U' R' U' R U R' U R' D' R U' R' D R2 U R' U'";

/// Un tentativo con lo scramble di prova, le mosse [moves] (nella forma del
/// cubo) a 100 ms l'una dall'altra dal 2000 e il cubo tenuto come dice
/// [orientation].
Attempt _attemptOf(List<Move> moves, Orientation orientation) => Attempt(
  scramble: readMoves(_scramble),
  preferences: AttemptPreferences(
    method: Method.oldPochmann,
    scheme: LetterScheme.speffz,
    orientation: orientation,
  ),
  moves: [
    for (var index = 0; index < moves.length; index++)
      TimedMove(moves[index], 2000 + 100 * index),
  ],
  memoStartedAt: 1300,
  executionStartedAt: 2000,
  endedAt: max(5000, 2000 + 100 * moves.length),
);

/// Il pianificatore con lo schema Speffz, per un utente che tiene il cubo come
/// dice [held].
SolutionPlanner _planner(Orientation held) =>
    SolutionPlanner(scheme: LetterScheme.speffz, orientation: held);

/// Le mosse di una solve dello scramble di prova: gli spigoli della memo, la
/// parità con la [variant] data e gli angoli della memo, con i mezzi giri
/// come due quarti di giro.
List<Move> _solve(SolutionPlanner planner, int variant, Turn half) {
  final state = CubeState.solved.applyAll(readMoves(_scramble));
  return quarterTurns([
    for (final letter in planner.edgeMemo(state))
      ...planner.edgeSequence(letter).cubeMoves,
    ...planner.paritySequences()[variant].cubeMoves,
    for (final letter in planner.cornerMemo(state))
      ...planner.cornerSequence(letter).cubeMoves,
  ], half: half);
}

/// I passi di [comparison] che non sono corrispondenze.
List<LetterEdit> _differences(MemoComparison comparison) => [
  for (final edit in comparison.alignment.edits)
    if (edit.isDifference) edit,
];

void main() {
  const analyzer = SolveAnalyzer();

  test('lo scramble di prova vuole la parità', () {
    final state = CubeState.solved.applyAll(readMoves(_scramble));

    expect(_planner(Orientation.standard).needsParity(state), isTrue);
  });

  test('la parità di Federico è la terza variante dei pianificatori', () {
    for (final held in Orientation.all) {
      final sequences = _planner(held).paritySequences();

      expect(sequences, hasLength(3), reason: '$held');
      expect(
        SetupAlgorithm(sequences[2].written),
        SetupAlgorithm.parse(_federicoParity),
        reason: '$held',
      );
    }
  });

  for (final variant in [0, 1, 2]) {
    test('la parità di variante ${variant + 1} si riconosce', () {
      for (final held in Orientation.all) {
        final planner = _planner(held);
        for (final half in [Turn.clockwise, Turn.counterclockwise]) {
          final analysis = analyzer.analyze(
            _attemptOf(_solve(planner, variant, half), held),
          );
          final reason = 'cubo tenuto come $held, mezzi giri $half';

          expect(
            analysis.segments.every((segment) => segment is RecognizedBlock),
            isTrue,
            reason: reason,
          );
          final parity = analysis.segments
              .whereType<RecognizedBlock>()
              .where((block) => block.kind == BlockKind.parity)
              .toList();
          expect(parity, hasLength(1), reason: reason);
          expect(parity.single.variant, variant, reason: reason);
        }
      }
    });

    test('con la variante ${variant + 1} lettere e parità sono giuste', () {
      for (final held in Orientation.all) {
        final planner = _planner(held);
        final analysis = analyzer.analyze(
          _attemptOf(_solve(planner, variant, Turn.clockwise), held),
        );
        final letters = analysis.letters!;
        final reason = 'cubo tenuto come $held';

        expect(analysis.result.outcome, Outcome.success, reason: reason);
        expect(letters.parityExpected, isTrue, reason: reason);
        expect(letters.parityPerformed, 1, reason: reason);
        expect(_differences(letters.edges), isEmpty, reason: reason);
        expect(_differences(letters.corners), isEmpty, reason: reason);
      }
    });
  }
}
