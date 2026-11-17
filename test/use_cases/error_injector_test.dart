import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/injected_solve.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';
import 'package:blindsolveit/use_cases/error_injector.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

import '../fixtures/memo_states.dart';

/// Quanti quarti di giro sono [moves]: un mezzo giro ne vale due.
int _quarterCount(Iterable<Move> moves) =>
    moves.fold(0, (total, move) => total + (move.turn == Turn.half ? 2 : 1));

/// I quarti di giro del blocco di [kind] con la [letter] (null per la
/// parità), come li dà il pianificatore.
int _blockLength(SolutionPlanner planner, BlockKind kind, String? letter) {
  final sequence = switch (kind) {
    BlockKind.edge => planner.edgeSequence(letter!),
    BlockKind.corner => planner.cornerSequence(letter!),
    BlockKind.parity => planner.paritySequences().first,
  };
  return _quarterCount(sequence.cubeMoves);
}

/// Uno scramble di 25 mosse a caso.
List<Move> _scrambleOf(Random random) {
  final moves = <Move>[];
  Face? last;
  while (moves.length < 25) {
    final face = Face.values[random.nextInt(Face.values.length)];
    if (face != last) {
      moves.add(Move(face, Turn.values[random.nextInt(Turn.values.length)]));
      last = face;
    }
  }
  return moves;
}

void main() {
  final planner = speffzPlanner();

  /// Uno scramble che richiede l'algoritmo di parità e uno che non lo
  /// richiede, scelti tra scramble a caso.
  final random = Random(2026);
  final scrambles = [for (var i = 0; i < 20; i++) _scrambleOf(random)];
  bool needsParity(List<Move> scramble) =>
      planner.needsParity(CubeState.solved.applyAll(scramble));
  final parityScramble = scrambles.firstWhere(needsParity);
  final plainScramble = scrambles.firstWhere((s) => !needsParity(s));
  final anyScramble = scrambles.first;

  /// La prima solve generata per [scenario] su [scramble] con uno dei primi
  /// 40 semi: un'alterazione può lasciare il cubo risolto, e allora si prova
  /// con un altro seme.
  InjectedSolve firstInjected(InjectionScenario scenario, List<Move> scramble) {
    for (var seed = 0; seed < 40; seed++) {
      final solve = ErrorInjector(random: Random(seed))
          .injectInto(scramble, scenario);
      if (solve != null) {
        return solve;
      }
    }
    fail('Nessuna solve per ${scenario.name}');
  }

  group('ErrorInjector: solve corretta', () {
    test('cleanSolve risolve il cubo, con i mezzi giri nei due versi', () {
      final injector = ErrorInjector();

      for (final scramble in scrambles.take(6)) {
        for (final half in [Turn.clockwise, Turn.counterclockwise]) {
          final solve = injector.cleanSolve(scramble, half: half);

          final end = CubeState.solved.applyAll(scramble).applyAll(solve);
          expect(end.isSolved, isTrue);
        }
      }
    });

    test('cleanSolve dà solo quarti di giro', () {
      final solve = ErrorInjector().cleanSolve(parityScramble);

      expect(solve, isNotEmpty);
      expect(solve.any((move) => move.turn == Turn.half), isFalse);
    });

    test('le preferenze sono Old Pochmann con lo schema del pianificatore', () {
      final injector = ErrorInjector();

      expect(injector.preferences.scheme, LetterScheme.speffz);
      expect(injector.preferences.orientation, planner.orientation);
    });
  });

  group('ErrorInjector: ogni scenario', () {
    for (final scenario in InjectionScenario.values) {
      test('${scenario.name}: il cubo finisce con un DNF', () {
        final injector = ErrorInjector(random: Random(scenario.index + 1));

        for (var run = 0; run < 10; run++) {
          final solve = injector.inject(scenario);
          final attempt = solve.toAttempt(injector.preferences);

          expect(solve.scenario, scenario);
          expect(solve.cause, scenario.cause);
          expect(
            const AttemptEvaluator().evaluate(attempt).outcome,
            Outcome.dnf,
            reason: solve.description,
          );
          expect(solve.moves.any((move) => move.turn == Turn.half), isFalse);
          expect(solve.firstMove, lessThanOrEqualTo(solve.endMove));
          expect(solve.endMove, lessThanOrEqualTo(solve.moves.length));
          expect(solve.description, isNotEmpty);
        }
      });
    }

    test('con lo stesso seme le solve sono le stesse', () {
      for (final scenario in InjectionScenario.values) {
        final first = ErrorInjector(random: Random(9)).inject(scenario);
        final second = ErrorInjector(random: Random(9)).inject(scenario);

        expect(second.scramble, first.scramble);
        expect(second.moves, first.moves);
        expect(second.description, first.description);
      }
    });

    test('lo scramble scelto da sé ha la lunghezza data', () {
      final injector = ErrorInjector(random: Random(4), scrambleLength: 18);

      final solve = injector.inject(InjectionScenario.memoWrongLetter);

      expect(solve.scramble, hasLength(18));
    });
  });

  group('ErrorInjector: lettere sostituite', () {
    final clean = ErrorInjector().cleanSolve(anyScramble).length;

    for (final scenario in [
      InjectionScenario.memoWrongLetter,
      InjectionScenario.recallSimilarLetter,
      InjectionScenario.wrongSetupLetter,
    ]) {
      test("${scenario.name}: il blocco è quello di un'altra lettera", () {
        final solve = firstInjected(scenario, anyScramble);

        expect(solve.kind, isNot(BlockKind.parity));
        expect(solve.letter, isNotNull);
        expect(solve.other, isNotNull);
        expect(solve.other, isNot(solve.letter));
        final own = _blockLength(planner, solve.kind, solve.letter);
        final shown = _blockLength(planner, solve.kind, solve.other);
        expect(solve.endMove - solve.firstMove, shown);
        expect(solve.moves, hasLength(clean - own + shown));
      });
    }

    test("la lettera richiamata è vicina nell'alfabeto", () {
      final letters = LetterScheme.speffz.letters;

      for (var seed = 0; seed < 30; seed++) {
        final solve = ErrorInjector(random: Random(seed)).injectInto(
          scrambles[seed % scrambles.length],
          InjectionScenario.recallSimilarLetter,
        );
        if (solve == null) {
          continue;
        }
        final apart =
            letters.indexOf(solve.letter!) - letters.indexOf(solve.other!);
        final distance = apart.abs();
        expect(
          min(distance, letters.length - distance),
          lessThanOrEqualTo(2),
          reason: solve.description,
        );
      }
    });
  });

  group('ErrorInjector: lettere e cicli che mancano', () {
    test('una lettera persa toglie il suo blocco e lascia un punto', () {
      final solve = firstInjected(
        InjectionScenario.recallLostLetter,
        anyScramble,
      );
      final clean = ErrorInjector().cleanSolve(anyScramble).length;

      expect(solve.firstMove, solve.endMove);
      expect(solve.kind, isNot(BlockKind.parity));
      expect(
        solve.moves,
        hasLength(clean - _blockLength(planner, solve.kind, solve.letter)),
      );
    });

    test('un ciclo dimenticato toglie almeno un blocco', () {
      final solve = firstInjected(
        InjectionScenario.forgottenCycle,
        anyScramble,
      );
      final clean = ErrorInjector().cleanSolve(anyScramble).length;

      expect(solve.firstMove, solve.endMove);
      expect(solve.kind, isNot(BlockKind.parity));
      expect(solve.letter, isNotNull);
      expect(solve.moves.length, lessThan(clean));
    });
  });

  group('ErrorInjector: parità', () {
    final state = CubeState.solved.applyAll(parityScramble);
    final edgeMoves = _quarterCount([
      for (final letter in planner.edgeMemo(state))
        ...planner.edgeSequence(letter).cubeMoves,
    ]);
    final parityMoves = _blockLength(planner, BlockKind.parity, null);

    test('la parità dimenticata si toglie tra gli spigoli e gli angoli', () {
      final injector = ErrorInjector(random: Random(1));

      final solve = injector.injectInto(
        parityScramble,
        InjectionScenario.parityForgotten,
      )!;
      final clean = injector.cleanSolve(parityScramble);

      expect(solve.kind, BlockKind.parity);
      expect(solve.letter, isNull);
      expect((solve.firstMove, solve.endMove), (edgeMoves, edgeMoves));
      expect(solve.moves, hasLength(clean.length - parityMoves));
    });

    test('la parità in più si aggiunge dopo gli spigoli', () {
      final injector = ErrorInjector(random: Random(1));

      final solve = injector.injectInto(
        plainScramble,
        InjectionScenario.parityUnneeded,
      )!;
      final clean = injector.cleanSolve(plainScramble);
      final plainState = CubeState.solved.applyAll(plainScramble);
      final plainEdges = _quarterCount([
        for (final letter in planner.edgeMemo(plainState))
          ...planner.edgeSequence(letter).cubeMoves,
      ]);

      expect(solve.kind, BlockKind.parity);
      expect(solve.firstMove, plainEdges);
      expect(solve.endMove - solve.firstMove, parityMoves);
      expect(solve.moves, hasLength(clean.length + parityMoves));
    });

    test('la parità nel posto sbagliato si sposta, non si toglie', () {
      var injected = 0;
      for (var seed = 0; seed < 20; seed++) {
        final injector = ErrorInjector(random: Random(seed));
        final solve = injector.injectInto(
          parityScramble,
          InjectionScenario.parityMisplaced,
        );
        if (solve == null) {
          continue;
        }
        final clean = injector.cleanSolve(parityScramble);
        injected++;

        expect(solve.kind, BlockKind.parity);
        expect(solve.letter, isNull);
        expect(solve.firstMove, isNot(edgeMoves), reason: solve.description);
        expect(solve.endMove - solve.firstMove, parityMoves);
        expect(solve.moves, hasLength(clean.length));
      }
      expect(injected, greaterThan(0));
    });

    test('la parità spostata cade in posti diversi, mai in quello giusto', () {
      final places = <int>{};
      for (var seed = 0; seed < 200; seed++) {
        final solve = ErrorInjector(random: Random(seed))
            .injectInto(parityScramble, InjectionScenario.parityMisplaced);
        if (solve != null) {
          places.add(solve.firstMove);
        }
      }

      expect(places.length, greaterThan(1));
      expect(places, isNot(contains(edgeMoves)));
    });

    test("la parità dimenticata non c'è se la solve non la richiede", () {
      final injector = ErrorInjector(random: Random(1));

      expect(
        injector.injectInto(plainScramble, InjectionScenario.parityForgotten),
        isNull,
      );
    });

    test("la parità in più non c'è se la solve la richiede", () {
      final injector = ErrorInjector(random: Random(1));

      expect(
        injector.injectInto(parityScramble, InjectionScenario.parityUnneeded),
        isNull,
      );
    });

    test("la parità spostata non c'è se la solve non la richiede", () {
      final injector = ErrorInjector(random: Random(1));

      expect(
        injector.injectInto(plainScramble, InjectionScenario.parityMisplaced),
        isNull,
      );
    });
  });

  group('ErrorInjector: errori di esecuzione', () {
    /// Di quanto cambia la lunghezza del blocco con ogni danno.
    final deltas = {
      InjectionScenario.setupWrongMove: 0,
      InjectionScenario.setupMissingMove: -1,
      InjectionScenario.setupExtraMove: 1,
      InjectionScenario.algorithmWrongMove: 0,
      InjectionScenario.algorithmMissingMove: -1,
      InjectionScenario.algorithmExtraMove: 1,
    };

    for (final entry in deltas.entries) {
      test('${entry.key.name}: un solo blocco cambia di una mossa', () {
        final scenario = entry.key;
        final clean = ErrorInjector().cleanSolve(anyScramble).length;
        final solve = firstInjected(scenario, anyScramble);

        final own = _blockLength(planner, solve.kind, solve.letter);
        expect(solve.endMove - solve.firstMove, own + entry.value);
        expect(solve.moves, hasLength(clean + entry.value));
      });
    }

    test('gli errori del setup sono nei blocchi che hanno un setup', () {
      for (var seed = 0; seed < 20; seed++) {
        final solve = ErrorInjector(random: Random(seed)).injectInto(
          scrambles[seed % scrambles.length],
          InjectionScenario.setupWrongMove,
        );
        if (solve == null) {
          continue;
        }

        expect(solve.kind, isNot(BlockKind.parity));
        expect(solve.letter, isNotNull);
      }
    });

    test("gli errori dell'algoritmo possono essere anche nella parità", () {
      final kinds = <BlockKind>{};
      for (var seed = 0; seed < 300; seed++) {
        final solve = ErrorInjector(random: Random(seed))
            .injectInto(parityScramble, InjectionScenario.algorithmWrongMove);
        if (solve != null) {
          kinds.add(solve.kind);
        }
      }

      expect(kinds, contains(BlockKind.parity));
      expect(kinds, contains(BlockKind.edge));
      expect(kinds, contains(BlockKind.corner));
    });
  });

  group('ErrorInjector: parità e SolveAnalyzer', () {
    final expectedFaults = {
      InjectionScenario.parityForgotten: ParityFault.forgotten,
      InjectionScenario.parityUnneeded: ParityFault.unneeded,
      InjectionScenario.parityMisplaced: ParityFault.misplaced,
    };

    /// I punti delle ipotesi di errore sulla parità per la [solve].
    List<ErrorPoint> parityPoints(ErrorInjector injector, InjectedSolve solve) {
      final diagnosis = const SolveAnalyzer()
          .analyze(solve.toAttempt(injector.preferences))
          .diagnosis!;
      return [
        for (final hypothesis in diagnosis.hypotheses)
          if (hypothesis.cause == ErrorCause.parityError) hypothesis.point,
      ];
    }

    for (final entry in expectedFaults.entries) {
      test('${entry.key.name}: ${entry.value.name} è il suo errore', () {
        final injector = ErrorInjector(random: Random(entry.key.index + 50));

        for (var run = 0; run < 10; run++) {
          final solve = injector.inject(entry.key);
          final points = parityPoints(injector, solve);

          expect(points, hasLength(1), reason: solve.description);
          expect(points.single.parityFault, entry.value);
        }
      });
    }

    test('la parità nel posto sbagliato è trovata nel suo blocco', () {
      final injector = ErrorInjector(random: Random(77));

      for (var run = 0; run < 10; run++) {
        final solve = injector.inject(InjectionScenario.parityMisplaced);
        final point = parityPoints(injector, solve).single;

        expect(
          (point.firstMove, point.endMove),
          (solve.firstMove, solve.endMove),
          reason: solve.description,
        );
        expect(solve.isLocatedBy(point), isTrue);
      }
    });
  });

  group('ErrorInjector: con SolveAnalyzer', () {
    // Per le lettere e la parità le mosse del blocco o la sua assenza sono
    // quelle di una solve corretta con qualche blocco in meno, in più o
    // sostituito: l'analisi deve trovare la causa tra le ipotesi.
    for (final scenario in [
      InjectionScenario.memoWrongLetter,
      InjectionScenario.recallSimilarLetter,
      InjectionScenario.recallLostLetter,
      InjectionScenario.wrongSetupLetter,
      InjectionScenario.forgottenCycle,
      InjectionScenario.parityForgotten,
      InjectionScenario.parityUnneeded,
      InjectionScenario.parityMisplaced,
    ]) {
      test('${scenario.name}: la causa è tra le ipotesi', () {
        final injector = ErrorInjector(random: Random(scenario.index + 100));

        for (var run = 0; run < 10; run++) {
          final solve = injector.inject(scenario);
          final analysis = const SolveAnalyzer().analyze(
            solve.toAttempt(injector.preferences),
          );

          final diagnosis = analysis.diagnosis!;
          expect(diagnosis.outcome, Outcome.dnf);
          expect(
            diagnosis.causes,
            contains(solve.cause),
            reason: solve.description,
          );
        }
      });
    }
  });
}
