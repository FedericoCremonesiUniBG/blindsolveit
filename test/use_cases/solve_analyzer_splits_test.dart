import 'dart:math' show max;

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';

/// Uno scramble di 12 mosse che non capovolge spigoli (solo F2 e B2).
const _flatScrambleA = "R U2 L' D R2 F2 U' B2 R' D2 L U";

/// Un altro scramble di 12 mosse che non capovolge spigoli.
const _flatScrambleB = "D2 L U2 R' B2 D L2 F2 U' R2 D' L'";

/// Un tentativo con lo scramble [scramble], le mosse [moves] (nella forma del
/// cubo) a 100 ms l'una dall'altra dal 2000, la memo da 1300 e il cubo tenuto
/// come dice [orientation]. Senza mosse l'esecuzione non è mai cominciata.
Attempt _attemptOf(
  List<Move> scramble,
  List<Move> moves,
  Orientation orientation, {
  Method? method,
}) => Attempt(
  scramble: scramble,
  preferences: AttemptPreferences(
    method: method ?? Method.oldPochmann,
    scheme: LetterScheme.speffz,
    orientation: orientation,
  ),
  moves: [
    for (var index = 0; index < moves.length; index++)
      TimedMove(moves[index], 2000 + 100 * index),
  ],
  memoStartedAt: 1300,
  executionStartedAt: moves.isEmpty ? null : 2000,
  endedAt: max(5000, 2000 + 100 * moves.length),
);

/// Un blocco eseguito dall'utente: che cosa è, la sua lettera (null per la
/// parità), le sue mosse come le dà il pianificatore e quanti dei suoi passi
/// scritti sono setup e algoritmo (gli altri sono l'annullamento del setup).
typedef _Block = ({
  BlockKind kind,
  String? letter,
  MoveSequence sequence,
  int setupSteps,
  int algorithmSteps,
});

/// Il pianificatore con lo schema Speffz, per un utente che tiene il cubo come
/// dice [held].
SolutionPlanner _planner(Orientation held) =>
    SolutionPlanner(scheme: LetterScheme.speffz, orientation: held);

_Block _edge(SolutionPlanner planner, String letter) => (
  kind: BlockKind.edge,
  letter: letter,
  sequence: planner.edgeSequence(letter),
  setupSteps: planner.setupMoves.edgeSetup(letter)!.moves.length,
  algorithmSteps: planner.setupMoves.edgeAlgorithm.moves.length,
);

_Block _corner(SolutionPlanner planner, String letter) => (
  kind: BlockKind.corner,
  letter: letter,
  sequence: planner.cornerSequence(letter),
  setupSteps: planner.setupMoves.cornerSetup(letter)!.moves.length,
  algorithmSteps: planner.setupMoves.cornerAlgorithm.moves.length,
);

_Block _parity(SolutionPlanner planner, int variant) {
  final sequence = planner.paritySequences()[variant];
  return (
    kind: BlockKind.parity,
    letter: null,
    sequence: sequence,
    setupSteps: 0,
    algorithmSteps: sequence.written.length,
  );
}

/// I blocchi di una solve di [state]: gli spigoli della memo, la parità se
/// serve e gli angoli della memo, nell'ordine in cui si eseguono.
List<_Block> _plannedBlocks(SolutionPlanner planner, CubeState state) => [
  for (final letter in planner.edgeMemo(state)) _edge(planner, letter),
  if (planner.needsParity(state)) _parity(planner, 0),
  for (final letter in planner.cornerMemo(state)) _corner(planner, letter),
];

/// Come si divide il [block] quando l'utente lo esegue con i mezzi giri come
/// due quarti di giro: setup, algoritmo e annullamento si contano in quarti
/// di giro, passo scritto per passo scritto.
BlockSplit _expected(_Block block) {
  final steps = block.sequence.cubeMovesByStep;
  int quarters(int from, int to) =>
      quarterTurns([for (var step = from; step < to; step++) ...steps[step]])
          .length;
  final algorithmEnd = block.setupSteps + block.algorithmSteps;
  return BlockSplit(
    setup: quarters(0, block.setupSteps),
    algorithm: quarters(block.setupSteps, algorithmEnd),
    undo: quarters(algorithmEnd, steps.length),
  );
}

/// Le mosse dei [blocks], una dopo l'altra, come le comunica il cubo.
List<Move> _stream(List<_Block> blocks, {Turn half = Turn.clockwise}) =>
    quarterTurns([
      for (final block in blocks) ...block.sequence.cubeMoves,
    ], half: half);

void main() {
  const analyzer = SolveAnalyzer();
  final scrambles = [_flatScrambleA, _flatScrambleB, scrambleNotation];

  group('SolveAnalyzer: divisione dei blocchi', () {
    for (final scramble in scrambles) {
      test('scramble $scramble: ogni blocco si divide come il suo modello', () {
        final state = CubeState.solved.applyAll(readMoves(scramble));

        for (final held in Orientation.all) {
          final blocks = _plannedBlocks(_planner(held), state);
          for (final half in [Turn.clockwise, Turn.counterclockwise]) {
            final analysis = analyzer.analyze(
              _attemptOf(
                readMoves(scramble),
                _stream(blocks, half: half),
                held,
              ),
            );

            expect(analysis.splits, [
              for (final block in blocks) _expected(block),
            ], reason: 'cubo tenuto come $held, mezzi giri $half');
          }
        }
      });
    }

    test('una scorciatoia e la parità sono solo algoritmo', () {
      final planner = _planner(Orientation.standard);
      final before = _edge(planner, 'F');
      final after = _corner(planner, 'G');
      final alternatives = <(String, MoveSequence)>[];
      for (final letter in ['A', 'C']) {
        final shortcuts = planner.edgeShortcutSequences(letter);
        for (var variant = 0; variant < shortcuts.length; variant++) {
          alternatives.add((
            'scorciatoia $letter $variant',
            shortcuts[variant],
          ));
        }
      }
      final parity = planner.paritySequences();
      for (var variant = 0; variant < parity.length; variant++) {
        alternatives.add(('parità $variant', parity[variant]));
      }

      expect(alternatives.length, greaterThanOrEqualTo(4));
      for (final (label, sequence) in alternatives) {
        final observed = quarterTurns([
          ...before.sequence.cubeMoves,
          ...sequence.cubeMoves,
          ...after.sequence.cubeMoves,
        ]);
        final analysis = analyzer.analyze(
          _attemptOf(readMoves("R U' F2"), observed, Orientation.standard),
        );

        expect(analysis.splits, [
          _expected(before),
          BlockSplit(
            setup: 0,
            algorithm: quarterTurns(sequence.cubeMoves).length,
            undo: 0,
          ),
          _expected(after),
        ], reason: label);
      }
    });

    test("il modello ha setup, algoritmo e un annullamento pari al setup", () {
      final planner = _planner(Orientation.standard);
      final blocks = [_edge(planner, 'F'), _corner(planner, 'G')];

      for (final block in blocks) {
        final split = _expected(block);

        expect(split.setup, greaterThan(0), reason: '${block.letter}');
        expect(split.algorithm, greaterThan(0), reason: '${block.letter}');
        expect(split.undo, split.setup, reason: '${block.letter}');
      }
    });

    test('con le cancellazioni sul confine la somma è quella del tratto', () {
      for (final scramble in scrambles) {
        final state = CubeState.solved.applyAll(readMoves(scramble));
        for (final held in Orientation.all) {
          final blocks = _plannedBlocks(_planner(held), state);
          for (final half in [Turn.clockwise, Turn.counterclockwise]) {
            final observed = cancelledAtSeams([
              for (final block in blocks) block.sequence.cubeMoves,
            ], half: half);
            final analysis = analyzer.analyze(
              _attemptOf(readMoves(scramble), observed, held),
            );
            final reason = '$scramble, cubo tenuto come $held, $half';

            expect(
              analysis.splits,
              hasLength(analysis.segments.length),
              reason: reason,
            );
            for (var index = 0; index < analysis.segments.length; index++) {
              final segment = analysis.segments[index];
              final split = analysis.splits[index];
              if (segment is RecognizedBlock) {
                expect(split, isNotNull, reason: reason);
                expect(split!.total, segment.length, reason: reason);
              } else {
                expect(split, isNull, reason: reason);
              }
            }
          }
        }
      }
    });
  });

  group('SolveAnalyzer: divisione con errori', () {
    final planner = _planner(Orientation.standard);
    final blocks = [
      for (final letter in ['F', 'K', 'P', 'H', 'L']) _edge(planner, letter),
    ];
    final clean = _stream(blocks);
    // L'errore sta nella nona mossa del terzo blocco, dopo F e K.
    final errorAt = _stream([blocks[0], blocks[1]]).length + 8;

    test('un tratto non riconosciuto non ha divisione', () {
      final observed = [
        ...clean.sublist(0, errorAt),
        ...clean.sublist(errorAt + 1),
      ];

      final analysis = analyzer.analyze(
        _attemptOf(readMoves("R U' F2"), observed, Orientation.standard),
      );

      expect(
        [for (final segment in analysis.segments) segment is RecognizedBlock],
        [true, true, false, true],
      );
      expect(analysis.splits[2], isNull);
    });

    test('i blocchi riconosciuti vicini al tratto si dividono lo stesso', () {
      final observed = [
        ...clean.sublist(0, errorAt),
        ...clean.sublist(errorAt + 1),
      ];

      final analysis = analyzer.analyze(
        _attemptOf(readMoves("R U' F2"), observed, Orientation.standard),
      );

      expect(analysis.splits[0], _expected(blocks[0]));
      expect(analysis.splits[1], _expected(blocks[1]));
      expect(analysis.splits[3]!.total, analysis.segments[3].length);
    });

    test('mosse che non sono blocchi non hanno nessuna divisione', () {
      final analysis = analyzer.analyze(
        _attemptOf(
          readMoves("R U' F2"),
          readMoves("U R U'"),
          Orientation.standard,
        ),
      );

      expect(analysis.segments, [const UnrecognizedStretch(start: 0, end: 3)]);
      expect(analysis.splits, [null]);
    });

    test('senza mosse non ci sono divisioni', () {
      final analysis = analyzer.analyze(
        _attemptOf(readMoves("R U' F2"), const [], Orientation.standard),
      );

      expect(analysis.splits, isEmpty);
    });

    test('con un altro metodo non ci sono divisioni', () {
      final other = Method(
        name: 'Altro metodo',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );

      final analysis = analyzer.analyze(
        _attemptOf(
          readMoves("R U' F2"),
          clean,
          Orientation.standard,
          method: other,
        ),
      );

      expect(analysis.segments, isEmpty);
      expect(analysis.splits, isEmpty);
    });

    test('la lista delle divisioni non si può modificare', () {
      final analysis = analyzer.analyze(
        _attemptOf(readMoves("R U' F2"), clean, Orientation.standard),
      );

      expect(() => analysis.splits.add(null), throwsUnsupportedError);
    });
  });
}
