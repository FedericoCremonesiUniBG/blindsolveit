import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';

/// I dati di default con un altro setup per la lettera F degli spigoli. Non è
/// un setup giusto per il cubo, e non serve: qui conta solo che il blocco
/// della lettera F, con questo setup, sia riconosciuto o no.
final SetupMovesData _custom = defaultSetupMovesData.replaced(
  const SetupMovesEntry.edgeSetup('F'),
  SetupAlgorithm.parse('D2 L D2'),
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
/// l'una dall'altra), con le preferenze che hanno [setupMoves].
Attempt _attempt(List<Move> moves, SetupMovesData? setupMoves) => Attempt(
  scramble: readMoves("R U' F2"),
  preferences: AttemptPreferences(
    method: Method.oldPochmann,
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

/// Il nome di un tratto: tipo e lettera, o "non riconosciuto".
String _label(ExecutionSegment segment) => switch (segment) {
  RecognizedBlock(:final kind, :final letter) => '${kind.name} $letter',
  UnrecognizedStretch() => 'non riconosciuto',
};

List<String> _labels(SolveAnalysis analysis) => [
  for (final segment in analysis.segments) _label(segment),
];

void main() {
  const analyzer = SolveAnalyzer();

  group('SolveAnalyzer con le setup moves del tentativo', () {
    test('i dati del tentativo servono a riconoscere i suoi blocchi', () {
      final moves = _blockOfF(_custom);

      final analysis = analyzer.analyze(_attempt(moves, _custom));

      expect(_labels(analysis), ['edge F']);
      final block = analysis.segments.single as RecognizedBlock;
      expect(block.kind, BlockKind.edge);
      expect((block.start, block.end), (0, moves.length));
    });

    test('senza i dati del tentativo quel blocco non è riconosciuto', () {
      final moves = _blockOfF(_custom);

      final analysis = analyzer.analyze(_attempt(moves, null));

      expect(_labels(analysis), isNot(['edge F']));
    });

    test('un tentativo senza dati usa quelli di default', () {
      final moves = _blockOfF(null);

      final withoutData = analyzer.analyze(_attempt(moves, null));
      final withDefaults = analyzer.analyze(
        _attempt(moves, defaultSetupMovesData),
      );

      expect(_labels(withoutData), ['edge F']);
      expect(_labels(withDefaults), _labels(withoutData));
    });

    test('con i dati di un altro tentativo il blocco non torna', () {
      final moves = _blockOfF(null);

      final analysis = analyzer.analyze(_attempt(moves, _custom));

      expect(_labels(analysis), isNot(['edge F']));
    });

    test("le setup moves dell'analizzatore vincono su quelle salvate", () {
      final moves = _blockOfF(_custom);
      final forced = SolveAnalyzer(setupMoves: SetupMovesManager());

      final analysis = forced.analyze(_attempt(moves, _custom));

      expect(_labels(analysis), isNot(['edge F']));
    });

    test("le setup moves dell'analizzatore valgono per ogni tentativo", () {
      final moves = _blockOfF(_custom);
      final forced = SolveAnalyzer(
        setupMoves: SetupMovesManager(data: _custom),
      );

      final analysis = forced.analyze(_attempt(moves, null));

      expect(_labels(analysis), ['edge F']);
    });
  });
}
