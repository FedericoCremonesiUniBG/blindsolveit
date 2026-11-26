import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';

/// I dati di default con un altro setup per la lettera F degli spigoli. Non è
/// un setup giusto per il cubo, e non serve: qui conta solo che il blocco
/// della lettera F, con questo setup, sia riconosciuto o no.
final SetupMovesData _custom = defaultSetupMovesData.replaced(
  const SetupMovesEntry.edgeSetup('F'),
  SetupAlgorithm.parse('D2 L D2'),
);

/// Un esito qualunque per costruire lo stato.
const _result = AttemptResult(
  outcome: Outcome.dnf,
  memoTime: Duration(seconds: 10),
  executionTime: Duration(seconds: 30),
  totalTime: Duration(seconds: 40),
);

/// Le mosse del blocco della lettera F come le comunica il cubo, per un
/// utente che usa i dati [data] (quelli di default se null).
List<Move> _blockOfF(SetupMovesData? data) {
  final planner = SolutionPlanner(
    scheme: LetterScheme.speffz,
    orientation: Orientation.standard,
    setupMoves: SetupMovesManager(data: data),
  );
  return quarterTurns(planner.edgeSequence('F').cubeMoves);
}

/// Un tentativo che esegue [moves] (la prima a 2000, le altre a 100 ms
/// l'una dall'altra), con le preferenze che hanno [setupMoves] e il metodo
/// [method].
Attempt _attempt(
  List<Move> moves,
  SetupMovesData? setupMoves, {
  Method? method,
}) => Attempt(
  scramble: readMoves("R U' F2"),
  preferences: AttemptPreferences(
    method: method ?? Method.oldPochmann,
    scheme: LetterScheme.speffz,
    orientation: Orientation.standard,
    setupMoves: setupMoves,
  ),
  moves: [
    for (var index = 0; index < moves.length; index++)
      TimedMove(moves[index], 2000 + 100 * index),
  ],
  memoStartedAt: 1300,
  executionStartedAt: 2000,
  endedAt: 2000 + 100 * moves.length + 500,
);

SavedAttempt _saved(Attempt attempt) => SavedAttempt(
  id: 7,
  savedAt: DateTime.utc(2026, 11, 12, 10, 30),
  attempt: attempt,
  outcome: Outcome.dnf,
  note: 'una nota',
);

/// Vero se la revisione ha un blocco degli spigoli con la lettera F.
bool _hasEdgeF(SolveReviewState review) => review.blocks.any(
  (block) => block.kind == BlockKind.edge && block.letter == 'F',
);

/// Come si dividono i blocchi: tipo, lettera e mosse di ognuno.
List<(BlockKind?, String?, int, int)> _shape(SolveReviewState review) => [
  for (final block in review.blocks)
    (block.kind, block.letter, block.firstMove, block.endMove),
];

void main() {
  const presenter = SolveReviewPresenter();

  /// La revisione di una solve che esegue il blocco della lettera F con la
  /// setup di [executedWith], salvata con le setup moves [saved] e rivista
  /// con quelle attuali [current] (se non sono date, con quelle del
  /// tentativo).
  SolveReviewState reviewOf({
    required SetupMovesData? executedWith,
    SetupMovesData? saved,
    SetupMovesData? current,
  }) {
    final attempt = _attempt(_blockOfF(executedWith), saved);
    return presenter.review(_saved(attempt), currentSetupMoves: current);
  }

  group('SolveReviewPresenter: setup moves del tentativo e attuali', () {
    test('senza setup moves attuali si usano quelle del tentativo', () {
      final review = reviewOf(executedWith: _custom, saved: _custom);

      expect(review.setupMoves, ReviewSetupMoves.attempt);
    });

    test('con le setup moves attuali lo stato lo dice', () {
      final review = reviewOf(executedWith: _custom, current: _custom);

      expect(review.setupMoves, ReviewSetupMoves.current);
    });

    test('una setup che il tentativo non ha salvato non fa riconoscere il '
        'blocco', () {
      final review = reviewOf(executedWith: _custom);

      expect(_hasEdgeF(review), isFalse);
    });

    test('con le setup moves attuali lo stesso blocco è riconosciuto', () {
      final review = reviewOf(executedWith: _custom, current: _custom);

      final block = review.blocks.single;
      expect(block.kind, BlockKind.edge);
      expect(block.letter, 'F');
      expect(block.firstMove, 0);
      expect(block.endMove, review.moves.length);
    });

    test('le setup moves attuali vincono su quelle salvate nel tentativo', () {
      final review = reviewOf(
        executedWith: _custom,
        saved: _custom,
        current: defaultSetupMovesData,
      );

      expect(_hasEdgeF(review), isFalse);
    });

    test('con le stesse setup moves del tentativo i blocchi sono quelli '
        'della revisione normale', () {
      final normal = reviewOf(executedWith: _custom, saved: _custom);
      final again = reviewOf(executedWith: _custom, current: _custom);

      expect(_shape(again), _shape(normal));
      expect(
        [for (final block in again.blocks) block.parts.length],
        [for (final block in normal.blocks) block.parts.length],
      );
    });

    test('le lettere eseguite seguono le setup moves scelte', () {
      final withAttempt = reviewOf(executedWith: _custom);
      final withCurrent = reviewOf(executedWith: _custom, current: _custom);

      List<String?> observed(SolveReviewState review) => [
        for (final letter in review.letters!.edges) letter.observed,
      ];
      expect(observed(withAttempt), isNot(contains('F')));
      expect(observed(withCurrent), contains('F'));
    });

    test("cambia solo l'analisi: mosse, esito, nota e scramble restano", () {
      final withAttempt = reviewOf(executedWith: _custom);
      final withCurrent = reviewOf(executedWith: _custom, current: _custom);

      expect(withCurrent.id, withAttempt.id);
      expect(withCurrent.savedAt, withAttempt.savedAt);
      expect(withCurrent.result.outcome, withAttempt.result.outcome);
      expect(withCurrent.note, 'una nota');
      expect(withCurrent.scramble, withAttempt.scramble);
      expect(withCurrent.orientation, withAttempt.orientation);
      expect(
        [for (final move in withCurrent.moves) move.notation],
        [for (final move in withAttempt.moves) move.notation],
      );
      expect(
        [for (final move in withCurrent.moves) move.elapsed],
        [for (final move in withAttempt.moves) move.elapsed],
      );
    });

    test("con un altro metodo non c'è analisi nemmeno con quelle attuali", () {
      final method = Method(
        name: 'Altro metodo',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      final attempt = _attempt(_blockOfF(_custom), null, method: method);

      final review = presenter.review(
        _saved(attempt),
        currentSetupMoves: _custom,
      );

      expect(review.hasAnalysis, isFalse);
      expect(review.blocks, isEmpty);
      expect(review.setupMoves, ReviewSetupMoves.current);
    });
  });

  group('SolveReviewState: setup moves', () {
    test("per default l'analisi usa quelle del tentativo", () {
      final state = SolveReviewState(
        id: 3,
        savedAt: DateTime.utc(2026, 11, 12),
        result: _result,
        moves: const [],
      );

      expect(state.setupMoves, ReviewSetupMoves.attempt);
    });

    test('si può dire che usa quelle attuali', () {
      final state = SolveReviewState(
        id: 3,
        savedAt: DateTime.utc(2026, 11, 12),
        result: _result,
        moves: const [],
        setupMoves: ReviewSetupMoves.current,
      );

      expect(state.setupMoves, ReviewSetupMoves.current);
    });
  });
}
