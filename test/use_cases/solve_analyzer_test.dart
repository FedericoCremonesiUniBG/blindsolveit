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
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';
import 'package:blindsolveit/use_cases/setup_moves_manager.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';

/// Le mosse di [moves] con gli istanti dati: la prima a 2000 e le altre a
/// 100 ms l'una dall'altra.
List<TimedMove> _timed(Iterable<Move> moves) {
  var timestamp = 2000;
  final timed = <TimedMove>[];
  for (final move in moves) {
    timed.add(TimedMove(move, timestamp));
    timestamp += 100;
  }
  return timed;
}

/// Un tentativo con lo scramble [scramble], le mosse [moves] (nella forma del
/// cubo), la memo da 1300, la fine a 5000 (o subito dopo l'ultima mossa, se
/// sono più di 30) e il cubo tenuto come dice [orientation]. Senza mosse
/// l'esecuzione non è mai cominciata.
Attempt _attempt({
  String scramble = "R U' F2",
  String moves = '',
  Orientation orientation = Orientation.standard,
}) => _attemptOf(readMoves(scramble), readMoves(moves), orientation);

Attempt _attemptOf(
  List<Move> scramble,
  List<Move> moves,
  Orientation orientation,
) => Attempt(
  scramble: scramble,
  preferences: AttemptPreferences(
    method: Method.oldPochmann,
    scheme: LetterScheme.speffz,
    orientation: orientation,
  ),
  moves: _timed(moves),
  memoStartedAt: 1300,
  executionStartedAt: moves.isEmpty ? null : 2000,
  endedAt: max(5000, 2000 + 100 * moves.length),
);

/// Le mosse dell'utente di [analysis] in notazione, separate da spazi.
String _userNotation(SolveAnalysis analysis) =>
    analysis.moves.map((move) => move.userMove.toString()).join(' ');

/// Uno scramble di 12 mosse che non capovolge spigoli (solo F2 e B2).
const _flatScrambleA = "R U2 L' D R2 F2 U' B2 R' D2 L U";

/// Un altro scramble di 12 mosse che non capovolge spigoli.
const _flatScrambleB = "D2 L U2 R' B2 D L2 F2 U' R2 D' L'";

/// Un blocco eseguito dall'utente: che cosa è, la sua lettera (null per la
/// parità) e le sue mosse nella forma del cubo, come le dà il pianificatore.
typedef _Block = ({BlockKind kind, String? letter, List<Move> moves});

/// Il pianificatore con lo schema Speffz, per un utente che tiene il cubo come
/// dice [held].
SolutionPlanner _planner(Orientation held) =>
    SolutionPlanner(scheme: LetterScheme.speffz, orientation: held);

_Block _edge(SolutionPlanner planner, String letter) => (
  kind: BlockKind.edge,
  letter: letter,
  moves: planner.edgeSequence(letter).cubeMoves,
);

_Block _corner(SolutionPlanner planner, String letter) => (
  kind: BlockKind.corner,
  letter: letter,
  moves: planner.cornerSequence(letter).cubeMoves,
);

_Block _parity(SolutionPlanner planner, int variant) => (
  kind: BlockKind.parity,
  letter: null,
  moves: planner.paritySequences()[variant].cubeMoves,
);

/// I blocchi di una solve di [state]: gli spigoli della memo, la parità se
/// serve e gli angoli della memo, nell'ordine in cui si eseguono.
List<_Block> _plannedBlocks(SolutionPlanner planner, CubeState state) => [
  for (final letter in planner.edgeMemo(state)) _edge(planner, letter),
  if (planner.needsParity(state)) _parity(planner, 0),
  for (final letter in planner.cornerMemo(state)) _corner(planner, letter),
];

/// Il nome di un tratto per i confronti: tipo, lettera ("-" per la parità) e
/// variante, e "scorciatoia" se lo è.
String _label(ExecutionSegment segment) => switch (segment) {
  RecognizedBlock(
    :final kind,
    :final letter,
    :final variant,
    :final isShortcut,
  ) =>
    '${kind.name} ${letter ?? '-'} $variant${isShortcut ? ' scorciatoia' : ''}',
  UnrecognizedStretch() => 'non riconosciuto',
};

/// Il nome che [_label] dà al blocco pianificato [block].
String _expected(_Block block) => '${block.kind.name} ${block.letter ?? '-'} 0';

/// Il confronto delle lettere dell'analisi di una solve con lo scramble
/// [scramble] che esegue [moves] (nella forma del cubo), con il cubo tenuto
/// come dice [held].
LetterComparison _lettersOf(
  String scramble,
  List<Move> moves, [
  Orientation held = Orientation.standard,
]) => const SolveAnalyzer()
    .analyze(_attemptOf(readMoves(scramble), moves, held))
    .letters!;

/// I tipi dei passi di [comparison] che non sono corrispondenze.
List<LetterEditKind> _differences(MemoComparison comparison) => [
  for (final edit in comparison.alignment.edits)
    if (edit.isDifference) edit.kind,
];

/// Gli utenti che eseguono i blocchi: ognuno comunica solo quarti di giro,
/// con i mezzi giri in un verso o nell'altro, e c'è chi cancella le mosse che
/// si annullano tra un blocco e il successivo.
final _users = <String, List<Move> Function(List<_Block>)>{
  'mezzi giri orari': (blocks) =>
      quarterTurns([for (final block in blocks) ...block.moves]),
  'mezzi giri antiorari': (blocks) => quarterTurns([
    for (final block in blocks) ...block.moves,
  ], half: Turn.counterclockwise),
  'con cancellazioni, mezzi giri orari': (blocks) =>
      cancelledAtSeams([for (final block in blocks) block.moves]),
  'con cancellazioni, mezzi giri antiorari': (blocks) => cancelledAtSeams([
    for (final block in blocks) block.moves,
  ], half: Turn.counterclockwise),
};

void main() {
  const analyzer = SolveAnalyzer();

  group('SolveAnalyzer: fasi', () {
    test("senza mosse non c'è esecuzione e tutto il tempo è di memo", () {
      final analysis = analyzer.analyze(_attempt());

      expect(analysis.moves, isEmpty);
      expect(analysis.result.memoTime, const Duration(milliseconds: 3700));
      expect(analysis.result.executionTime, Duration.zero);
      expect(analysis.result.totalTime, const Duration(milliseconds: 3700));
    });

    test('con le mosse i tempi sono quelli del tentativo', () {
      final attempt = _attempt(moves: "U R U'");
      final analysis = analyzer.analyze(attempt);

      expect(analysis.result.memoTime, const Duration(milliseconds: 700));
      expect(analysis.result.executionTime, const Duration(milliseconds: 3000));
      expect(analysis.result.totalTime, const Duration(milliseconds: 3700));
    });

    test("ogni mossa ha posto, istante e tempo dall'inizio", () {
      final analysis = analyzer.analyze(_attempt(moves: "U R U'"));

      expect([for (final move in analysis.moves) move.index], [0, 1, 2]);
      expect(
        [for (final move in analysis.moves) move.timestamp],
        [2000, 2100, 2200],
      );
      expect(
        [for (final move in analysis.moves) move.elapsed.inMilliseconds],
        [0, 100, 200],
      );
    });

    test('conserva il tentativo analizzato', () {
      final attempt = _attempt(moves: 'U R');

      expect(analyzer.analyze(attempt).attempt, same(attempt));
    });

    test('la lista delle mosse non si può modificare', () {
      final analysis = analyzer.analyze(_attempt(moves: 'U R'));

      expect(
        () => analysis.moves.add(analysis.moves.first),
        throwsUnsupportedError,
      );
    });
  });

  group('SolveAnalyzer: risultato', () {
    test('è quello di AttemptEvaluator', () {
      final attempts = [
        _attempt(),
        _attempt(scramble: 'R'),
        _attempt(moves: "F F U R'"),
        _attempt(moves: "U R U'"),
      ];

      for (final attempt in attempts) {
        expect(
          analyzer.analyze(attempt).result,
          const AttemptEvaluator().evaluate(attempt),
        );
      }
    });

    test("l'esito viene dallo stato finale: Successo, +2 e DNF", () {
      // Le mosse "F F U R'" sono l'inverso dello scramble "R U' F2".
      final success = _attempt(moves: "F F U R'");
      // Dopo lo scramble "R" il cubo è a una mossa di faccia dal risolto.
      final plusTwo = _attempt(scramble: 'R');
      final dnf = _attempt();

      expect(analyzer.analyze(success).result.outcome, Outcome.success);
      expect(analyzer.analyze(plusTwo).result.outcome, Outcome.plusTwo);
      expect(analyzer.analyze(dnf).result.outcome, Outcome.dnf);
    });

    test('un successo ha comunque le sue mosse', () {
      final analysis = analyzer.analyze(_attempt(moves: "F F U R'"));

      expect(_userNotation(analysis), "F F U R'");
    });
  });

  group("SolveAnalyzer: traduzione con l'orientazione salvata", () {
    test('con il bianco in alto e il verde davanti le mosse coincidono', () {
      final analysis = analyzer.analyze(_attempt(moves: "R U R' U'"));

      expect(_userNotation(analysis), "R U R' U'");
      for (final move in analysis.moves) {
        expect(move.userMove.face, move.cubeMove.face);
        expect(move.userMove.turn, move.cubeMove.turn);
      }
    });

    test('giallo in alto e verde davanti: U e D, R e L si scambiano', () {
      // Tabella 'DLFURB': nelle posizioni U, R, F, D, L, B ci sono le facce del
      // cubo D, L, F, U, R, B (vedi orientation_test.dart).
      final orientation = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      final analysis = analyzer.analyze(
        _attempt(moves: "D L' F U' R B D'", orientation: orientation),
      );

      expect(_userNotation(analysis), "U R' F D' L B U'");
    });

    test('con la faccia rossa in alto e la verde davanti', () {
      // Tabella 'RDFLUB': nelle posizioni U, R, F, D, L, B ci sono le facce del
      // cubo R, D, F, L, U, B.
      final orientation = Orientation.fromTopAndFront(
        top: Face.right,
        front: Face.front,
      );
      final analysis = analyzer.analyze(
        _attempt(moves: "R D F L U B'", orientation: orientation),
      );

      expect(_userNotation(analysis), "U R F D L B'");
    });

    test("dalla mossa dell'utente si torna a quella del cubo", () {
      final cubeMoves = [
        for (final face in Face.values)
          for (final turn in [Turn.clockwise, Turn.counterclockwise])
            Move(face, turn),
      ];

      for (final orientation in Orientation.all) {
        final analysis = analyzer.analyze(
          _attemptOf(readMoves("R U' F2"), cubeMoves, orientation),
        );

        expect(analysis.moves, hasLength(cubeMoves.length));
        for (final analyzed in analysis.moves) {
          expect(orientation.cubeMoveFor(analyzed.userMove), analyzed.cubeMove);
          expect(analyzed.cubeMove, cubeMoves[analyzed.index]);
        }
      }
    });

    test('ogni orientazione cambia le facce senza cambiare il verso', () {
      for (final orientation in Orientation.all) {
        final analysis = analyzer.analyze(
          _attempt(moves: "R R' U", orientation: orientation),
        );

        expect(
          [for (final move in analysis.moves) move.userMove.turn],
          [Turn.clockwise, Turn.counterclockwise, Turn.clockwise],
        );
      }
    });
  });

  group('SolveAnalyzer: blocchi di Old Pochmann', () {
    final scrambles = [_flatScrambleA, _flatScrambleB, scrambleNotation];
    for (final scramble in scrambles) {
      test('scramble $scramble: un blocco per ogni lettera della memo', () {
        final state = CubeState.solved.applyAll(readMoves(scramble));

        for (final held in Orientation.all) {
          final blocks = _plannedBlocks(_planner(held), state);
          for (final MapEntry(key: user, value: execute) in _users.entries) {
            final observed = execute(blocks);
            final analysis = analyzer.analyze(
              _attemptOf(readMoves(scramble), observed, held),
            );

            expect(
              analysis.segments.map(_label).toList(),
              blocks.map(_expected).toList(),
              reason: 'cubo tenuto come $held, $user',
            );
            expect(analysis.segments.first.start, 0);
            expect(analysis.segments.last.end, observed.length);
          }
        }
      });
    }

    test('le scorciatoie e la parità si riconoscono con la loro variante', () {
      final planner = _planner(Orientation.standard);
      final before = _edge(planner, 'F');
      final after = _corner(planner, 'G');
      final alternatives = <(String, List<Move>)>[];
      for (final letter in ['A', 'C']) {
        final shortcuts = planner.edgeShortcutSequences(letter);
        for (var variant = 0; variant < shortcuts.length; variant++) {
          alternatives.add((
            'edge $letter $variant scorciatoia',
            shortcuts[variant].cubeMoves,
          ));
        }
      }
      final parity = planner.paritySequences();
      for (var variant = 0; variant < parity.length; variant++) {
        alternatives.add(('parity - $variant', parity[variant].cubeMoves));
      }

      // Due varianti della scorciatoia di A, una per quella di C, e le
      // varianti della parità: sono almeno quattro.
      expect(alternatives.length, greaterThanOrEqualTo(4));
      for (final (label, moves) in alternatives) {
        for (final half in [Turn.clockwise, Turn.counterclockwise]) {
          final observed = quarterTurns([
            ...before.moves,
            ...moves,
            ...after.moves,
          ], half: half);
          final analysis = analyzer.analyze(
            _attemptOf(readMoves("R U' F2"), observed, Orientation.standard),
          );

          expect(analysis.segments.map(_label).toList(), [
            'edge F 0',
            label,
            'corner G 0',
          ], reason: label);
        }
      }
    });

    test('il tipo e la lettera del blocco sono quelli della memo', () {
      final planner = _planner(Orientation.standard);
      final observed = quarterTurns([
        ..._edge(planner, 'F').moves,
        ..._corner(planner, 'G').moves,
      ]);
      final analysis = analyzer.analyze(
        _attemptOf(readMoves("R U' F2"), observed, Orientation.standard),
      );
      final first = analysis.segments.first as RecognizedBlock;
      final second = analysis.segments.last as RecognizedBlock;

      expect((first.kind, first.letter), (BlockKind.edge, 'F'));
      expect((second.kind, second.letter), (BlockKind.corner, 'G'));
      expect(first.end, second.start);
    });

    test('le setup moves date si usano al posto di quelle di default', () {
      final planner = _planner(Orientation.standard);
      final observed = quarterTurns([
        ..._edge(planner, 'F').moves,
        ..._corner(planner, 'G').moves,
      ]);
      final custom = SolveAnalyzer(
        setupMoves: SetupMovesManager(scheme: LetterScheme.speffz),
      );
      final attempt = _attemptOf(
        readMoves("R U' F2"),
        observed,
        Orientation.standard,
      );

      expect(
        custom.analyze(attempt).segments,
        analyzer.analyze(attempt).segments,
      );
    });

    group('con un errore', () {
      final planner = _planner(Orientation.standard);
      final blocks = [
        for (final letter in ['F', 'K', 'P', 'H', 'L']) _edge(planner, letter),
      ];
      final clean = quarterTurns([for (final block in blocks) ...block.moves]);
      // L'errore sta nella nona mossa del terzo blocco, dopo F e K.
      final errorAt =
          quarterTurns([...blocks[0].moves, ...blocks[1].moves]).length + 8;
      final expected = ['edge F 0', 'edge K 0', 'non riconosciuto', 'edge L 0'];

      void expectOnlyTheStretchLost(String name, List<Move> observed) {
        test(name, () {
          final analysis = analyzer.analyze(
            _attemptOf(readMoves("R U' F2"), observed, Orientation.standard),
          );
          final stretch = analysis.segments[2];

          expect(analysis.segments.map(_label).toList(), expected);
          expect(stretch.start, lessThanOrEqualTo(errorAt));
          expect(stretch.end, greaterThan(errorAt));
        });
      }

      test('senza errori sono riconosciuti tutti i blocchi', () {
        final analysis = analyzer.analyze(
          _attemptOf(readMoves("R U' F2"), clean, Orientation.standard),
        );

        expect(analysis.segments.map(_label).toList(), [
          for (final block in blocks) _expected(block),
        ]);
      });

      expectOnlyTheStretchLost('con una mossa in meno', [
        ...clean.sublist(0, errorAt),
        ...clean.sublist(errorAt + 1),
      ]);
      expectOnlyTheStretchLost('con una mossa in più', [
        ...clean.sublist(0, errorAt),
        const Move(Face.up, Turn.clockwise),
        ...clean.sublist(errorAt),
      ]);
      expectOnlyTheStretchLost('con una mossa sbagliata', [
        ...clean.sublist(0, errorAt),
        Move(clean[errorAt].face.opposite, clean[errorAt].turn),
        ...clean.sublist(errorAt + 1),
      ]);
    });

    test('mosse che non sono blocchi sono un solo tratto non riconosciuto', () {
      final analysis = analyzer.analyze(_attempt(moves: "U R U'"));

      expect(analysis.segments, [const UnrecognizedStretch(start: 0, end: 3)]);
    });

    test('senza mosse non ci sono tratti', () {
      expect(analyzer.analyze(_attempt()).segments, isEmpty);
    });

    test('con un altro metodo non si cercano i blocchi', () {
      final planner = _planner(Orientation.standard);
      final observed = quarterTurns(_edge(planner, 'F').moves);
      final other = Method(
        name: 'Altro metodo',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      final attempt = Attempt(
        scramble: readMoves("R U' F2"),
        preferences: AttemptPreferences(
          method: other,
          scheme: LetterScheme.speffz,
          orientation: Orientation.standard,
        ),
        moves: _timed(observed),
        memoStartedAt: 1300,
        executionStartedAt: 2000,
        endedAt: 5000,
      );

      final analysis = analyzer.analyze(attempt);

      expect(analysis.moves, hasLength(observed.length));
      expect(analysis.segments, isEmpty);
      expect(analysis.letters, isNull);
      expect(analysis.diagnosis, isNull);
    });
  });

  group('SolveAnalyzer: lettere', () {
    test('senza mosse tutte le lettere attese mancano', () {
      final planner = _planner(Orientation.standard);
      final state = CubeState.solved.applyAll(readMoves("R U' F2"));

      final letters = analyzer.analyze(_attempt()).letters!;

      expect(letters.edges.observed, isEmpty);
      expect(letters.corners.observed, isEmpty);
      expect(letters.edges.distance, planner.edgeMemo(state).length);
      expect(letters.corners.distance, planner.cornerMemo(state).length);
      expect(letters.parityPerformed, 0);
      expect(letters.isExact, isFalse);
    });

    test('una solve eseguita come da memo ha tutte le lettere giuste', () {
      final scrambles = [_flatScrambleA, _flatScrambleB, scrambleNotation];
      final styles = [
        'mezzi giri orari',
        'con cancellazioni, mezzi giri antiorari',
      ];
      for (final scramble in scrambles) {
        final state = CubeState.solved.applyAll(readMoves(scramble));
        for (final held in Orientation.all) {
          final planner = _planner(held);
          final blocks = _plannedBlocks(planner, state);
          for (final style in styles) {
            final observed = _users[style]!(blocks);
            final letters = _lettersOf(scramble, observed, held);
            final reason = '$scramble, cubo tenuto come $held, $style';

            expect(letters.isExact, isTrue, reason: reason);
            expect(letters.edges.expected, planner.edgeMemo(state));
            expect(letters.corners.expected, planner.cornerMemo(state));
            expect(
              [for (final item in letters.edges.observed) item.letter],
              planner.edgeMemo(state),
              reason: reason,
            );
            expect(
              [for (final item in letters.corners.observed) item.letter],
              planner.cornerMemo(state),
              reason: reason,
            );
            expect(letters.parityExpected, planner.needsParity(state));
            expect(letters.unassigned, isEmpty, reason: reason);
          }
        }
      }
    });

    test('ogni lettera osservata punta al blocco che la contiene', () {
      final state = CubeState.solved.applyAll(readMoves(_flatScrambleA));
      final planner = _planner(Orientation.standard);
      final observed = quarterTurns([
        for (final block in _plannedBlocks(planner, state)) ...block.moves,
      ]);

      final analysis = analyzer.analyze(
        _attemptOf(readMoves(_flatScrambleA), observed, Orientation.standard),
      );
      final letters = analysis.letters!;

      for (final item in letters.edges.observed) {
        final block = analysis.segments[item.segmentIndex] as RecognizedBlock;
        expect((block.kind, block.letter), (BlockKind.edge, item.letter));
      }
      for (final item in letters.corners.observed) {
        final block = analysis.segments[item.segmentIndex] as RecognizedBlock;
        expect((block.kind, block.letter), (BlockKind.corner, item.letter));
      }
      expect(
        letters.edges.observed.length + letters.corners.observed.length,
        analysis.segments.length - 1,
        reason: 'tutti i blocchi sono lettere, tranne la parità',
      );
    });

    test('la parità si riconosce quando serve e quando non serve', () {
      // Con un numero dispari di quarti di giro gli spigoli hanno parità
      // dispari: lo scramble A ne ha sette, il B sei.
      final cases = [(_flatScrambleA, true), (_flatScrambleB, false)];
      for (final (scramble, needed) in cases) {
        final state = CubeState.solved.applyAll(readMoves(scramble));
        final planner = _planner(Orientation.standard);
        final observed = quarterTurns([
          for (final block in _plannedBlocks(planner, state)) ...block.moves,
        ]);

        final letters = _lettersOf(scramble, observed);

        expect(letters.parityExpected, needed, reason: scramble);
        expect(letters.parityPerformed, needed ? 1 : 0, reason: scramble);
        expect(letters.parityCorrect, isTrue, reason: scramble);
      }
    });

    test('la parità che serve e non viene eseguita è un errore', () {
      final state = CubeState.solved.applyAll(readMoves(_flatScrambleA));
      final planner = _planner(Orientation.standard);
      final blocks = [
        for (final block in _plannedBlocks(planner, state))
          if (block.kind != BlockKind.parity) block,
      ];
      final observed = quarterTurns([for (final b in blocks) ...b.moves]);

      final letters = _lettersOf(_flatScrambleA, observed);

      expect(letters.parityExpected, isTrue);
      expect(letters.parityPerformed, 0);
      expect(letters.parityCorrect, isFalse);
      expect(letters.edges.isExact, isTrue);
      expect(letters.corners.isExact, isTrue);
      expect(letters.isExact, isFalse);
    });

    test('la parità che non serve e viene eseguita è un errore', () {
      final state = CubeState.solved.applyAll(readMoves(_flatScrambleB));
      final planner = _planner(Orientation.standard);
      final planned = _plannedBlocks(planner, state);
      final edgeCount = planned.where((b) => b.kind == BlockKind.edge).length;
      final blocks = [
        ...planned.sublist(0, edgeCount),
        _parity(planner, 0),
        ...planned.sublist(edgeCount),
      ];
      final observed = quarterTurns([for (final b in blocks) ...b.moves]);

      final letters = _lettersOf(_flatScrambleB, observed);

      expect(letters.parityExpected, isFalse);
      expect(letters.parityPerformed, 1);
      expect(letters.parityCorrect, isFalse);
      expect(letters.isExact, isFalse);
    });

    test('una memo plausibile diversa da quella canonica è giusta', () {
      // Con il cubo in orientazione standard il buffer degli angoli è a
      // posto dopo la T-perm, che scambia due altri angoli: la memo si apre da
      // uno qualunque dei sei sticker e l'utente può aver scelto una memo
      // diversa da quella del pianificatore. In altri modi di tenere il cubo
      // il buffer è un altro pezzo, e può essere uno di quelli scambiati: la
      // memo allora è una sola, e non c'è nessuna alternativa da provare.
      final state = CubeState.solved.applyAll(readMoves(tPermNotation));
      var tried = 0;
      for (final held in Orientation.all) {
        final planner = _planner(held);
        final canonical = planner.cornerMemo(state);
        final alternatives = planner
            .plausibleCornerMemos(state)
            .where((memo) => memo.join() != canonical.join())
            .toList();

        if (held == Orientation.standard) {
          expect(alternatives, isNotEmpty);
        }
        for (final corners in alternatives) {
          final blocks = [
            for (final letter in planner.edgeMemo(state))
              _edge(planner, letter),
            if (planner.needsParity(state)) _parity(planner, 0),
            for (final letter in corners) _corner(planner, letter),
          ];
          final observed = quarterTurns([for (final b in blocks) ...b.moves]);

          final letters = _lettersOf(tPermNotation, observed, held);

          expect(letters.isExact, isTrue, reason: '$held, $corners');
          expect(letters.corners.expected, corners, reason: '$held');
          tried++;
        }
      }

      expect(tried, greaterThanOrEqualTo(5));
    });

    group('con un errore', () {
      final scramble = readMoves(_flatScrambleB);
      final state = CubeState.solved.applyAll(scramble);
      final planner = _planner(Orientation.standard);
      final blocks = _plannedBlocks(planner, state);
      final edgeMemo = planner.edgeMemo(state);
      final lastEdge = edgeMemo.length - 1;
      // Una lettera degli spigoli diversa dall'ultima, con un blocco intero.
      final other = [
        'F',
        'K',
        'P',
        'H',
        'L',
      ].firstWhere((letter) => letter != edgeMemo.last);

      LetterComparison analyze(List<Move> observed) => analyzer
          .analyze(_attemptOf(scramble, observed, Orientation.standard))
          .letters!;

      List<Move> stream(List<_Block> executed) =>
          quarterTurns([for (final block in executed) ...block.moves]);

      test('lo stato di prova ha qualche spigolo e non vuole la parità', () {
        expect(edgeMemo.length, greaterThanOrEqualTo(3));
        expect(planner.needsParity(state), isFalse);
      });

      test('una lettera degli spigoli sbagliata è una sostituzione', () {
        final letters = analyze(
          stream([
            ...blocks.sublist(0, lastEdge),
            _edge(planner, other),
            ...blocks.sublist(lastEdge + 1),
          ]),
        );

        expect(letters.edges.distance, 1);
        expect(_differences(letters.edges), [LetterEditKind.substitution]);
        expect(letters.corners.isExact, isTrue);
        expect(letters.isExact, isFalse);
      });

      test('uno spigolo dimenticato è una lettera mancante', () {
        final letters = analyze(
          stream([
            ...blocks.sublist(0, lastEdge),
            ...blocks.sublist(lastEdge + 1),
          ]),
        );

        expect(letters.edges.distance, 1);
        expect(_differences(letters.edges), [LetterEditKind.missing]);
        expect(letters.corners.isExact, isTrue);
      });

      test('uno spigolo in più è una lettera in più', () {
        final letters = analyze(
          stream([
            ...blocks.sublist(0, lastEdge + 1),
            _edge(planner, other),
            ...blocks.sublist(lastEdge + 1),
          ]),
        );

        expect(letters.edges.distance, 1);
        expect(_differences(letters.edges), [LetterEditKind.extra]);
        expect(letters.corners.isExact, isTrue);
      });

      test('un angolo dimenticato è una lettera mancante degli angoli', () {
        final letters = analyze(stream(blocks.sublist(0, blocks.length - 1)));

        expect(letters.edges.isExact, isTrue);
        expect(letters.corners.distance, 1);
        expect(_differences(letters.corners), [LetterEditKind.missing]);
      });

      test('una mossa sbagliata in uno spigolo lo rende non riconosciuto', () {
        final clean = stream(blocks);
        final errorAt = stream(blocks.sublist(0, lastEdge)).length + 8;
        final observed = [
          ...clean.sublist(0, errorAt),
          Move(clean[errorAt].face.opposite, clean[errorAt].turn),
          ...clean.sublist(errorAt + 1),
        ];

        final letters = analyze(observed);

        expect(letters.edges.distance, 1);
        expect(_differences(letters.edges), [LetterEditKind.unrecognized]);
        expect(letters.edges.observed.last.isUnrecognized, isTrue);
        expect(letters.corners.isExact, isTrue);
        expect(letters.unassigned, isEmpty);
      });

      test('mosse che non sono blocchi non sono di nessuno dei due tipi', () {
        final letters = analyze(readMoves("U R U'"));

        expect(letters.edges.observed, isEmpty);
        expect(letters.corners.observed, isEmpty);
        expect(letters.unassigned, [0]);
        expect(letters.isExact, isFalse);
      });
    });
  });
  group('SolveAnalyzer: diagnosi', () {
    final scramble = readMoves(_flatScrambleB);
    final state = CubeState.solved.applyAll(scramble);
    final planner = _planner(Orientation.standard);
    final blocks = _plannedBlocks(planner, state);
    final edgeMemo = planner.edgeMemo(state);
    final cornerMemo = planner.cornerMemo(state);
    final lastEdge = edgeMemo.length - 1;
    // Una lettera degli spigoli diversa dall'ultima, con un blocco intero.
    final other = [
      'F',
      'K',
      'P',
      'H',
      'L',
    ].firstWhere((letter) => letter != edgeMemo.last);

    SolveAnalysis analyze(List<Move> observed, [String? from]) =>
        analyzer.analyze(
          _attemptOf(
            from == null ? scramble : readMoves(from),
            observed,
            Orientation.standard,
          ),
        );

    List<Move> stream(List<_Block> executed) =>
        quarterTurns([for (final block in executed) ...block.moves]);

    /// Le cause delle ipotesi di [analysis], senza ripetizioni.
    List<ErrorCause> causesOf(SolveAnalysis analysis) =>
        analysis.diagnosis!.causes;

    group('con un successo', () {
      test('non ci sono ipotesi né evidenza', () {
        final diagnosis = analyze(stream(blocks)).diagnosis!;

        expect(diagnosis.outcome, Outcome.success);
        expect(diagnosis.hypotheses, isEmpty);
        expect(diagnosis.plusTwo, isNull);
        expect(diagnosis.isExplained, isTrue);
      });

      test('vale anche per una solve con le mosse cancellate', () {
        final observed = cancelledAtSeams([
          for (final block in blocks) block.moves,
        ]);

        final diagnosis = analyze(observed).diagnosis!;

        expect(diagnosis.outcome, Outcome.success);
        expect(diagnosis.hypotheses, isEmpty);
      });
    });

    group('con un +2', () {
      test('senza mosse manca la mossa che risolve il cubo', () {
        final diagnosis = analyzer.analyze(_attempt(scramble: 'R')).diagnosis!;

        expect(diagnosis.outcome, Outcome.plusTwo);
        expect(diagnosis.hypotheses, isEmpty);
        expect(diagnosis.isExplained, isTrue);
        final evidence = diagnosis.plusTwo!;
        expect(evidence.kind, PlusTwoKind.missingMove);
        expect(evidence.firstMove, 0);
        expect(evidence.endMove, 0);
        expect(
          evidence.correction,
          const Move(Face.right, Turn.counterclockwise),
        );
      });

      test("una solve che si ferma un'ultima mossa prima manca di quella", () {
        final solve = stream(blocks);

        final diagnosis = analyze(solve.sublist(0, solve.length - 1))
            .diagnosis!;

        expect(diagnosis.outcome, Outcome.plusTwo);
        final evidence = diagnosis.plusTwo!;
        expect(evidence.kind, PlusTwoKind.missingMove);
        expect(evidence.firstMove, solve.length - 1);
        expect(evidence.correction, solve.last);
      });

      test('una mossa dopo il cubo risolto è in più', () {
        final solve = stream(blocks);
        final observed = [...solve, const Move(Face.down, Turn.clockwise)];

        final diagnosis = analyze(observed).diagnosis!;

        expect(diagnosis.outcome, Outcome.plusTwo);
        final evidence = diagnosis.plusTwo!;
        expect(evidence.kind, PlusTwoKind.extraMoves);
        expect(evidence.firstMove, solve.length);
        expect(evidence.endMove, observed.length);
        expect(
          evidence.correction,
          const Move(Face.down, Turn.counterclockwise),
        );
      });

      test("la mossa da fare è anche nel riferimento dell'utente", () {
        final held = Orientation.all.firstWhere(
          (orientation) =>
              orientation.top == Face.down && orientation.front == Face.front,
        );
        final attempt = _attemptOf(readMoves('R'), const [], held);

        final evidence = analyzer.analyze(attempt).diagnosis!.plusTwo!;

        expect(
          evidence.userCorrection,
          const FaceMove(Face.left, Turn.counterclockwise),
        );
      });
    });

    group('con un DNF', () {
      test('senza mosse mancano tutti i pezzi, spigoli e angoli', () {
        final diagnosis = analyzer.analyze(_attempt()).diagnosis!;

        final pieces = diagnosis.hypothesesFor(ErrorCause.forgottenPieces);

        expect(diagnosis.outcome, Outcome.dnf);
        expect(diagnosis.plusTwo, isNull);
        expect(diagnosis.causes, [ErrorCause.forgottenPieces]);
        expect(
          {for (final h in pieces) h.point.kind},
          {BlockKind.edge, BlockKind.corner},
        );
        for (final hypothesis in pieces) {
          expect(hypothesis.point.moveCount, 0);
          expect(hypothesis.point.firstMove, 0);
        }
      });

      test('una lettera degli spigoli sbagliata ha tre cause possibili', () {
        final analysis = analyze(
          stream([
            ...blocks.sublist(0, lastEdge),
            _edge(planner, other),
            ...blocks.sublist(lastEdge + 1),
          ]),
        );
        final diagnosis = analysis.diagnosis!;

        expect(diagnosis.outcome, Outcome.dnf);
        expect(diagnosis.causes, [
          ErrorCause.memo,
          ErrorCause.recall,
          ErrorCause.wrongSetup,
        ]);
        for (final hypothesis in diagnosis.hypotheses) {
          final point = hypothesis.point;
          final block = analysis.segments[point.segmentIndex!];
          expect(point.kind, BlockKind.edge);
          expect(point.letterIndex, lastEdge);
          expect(point.expected, [edgeMemo.last]);
          expect(point.observed, [other]);
          expect((point.firstMove, point.endMove), (block.start, block.end));
        }
      });

      test('uno spigolo dimenticato è una lettera persa', () {
        final analysis = analyze(
          stream([
            ...blocks.sublist(0, lastEdge),
            ...blocks.sublist(lastEdge + 1),
          ]),
        );

        expect(causesOf(analysis), [ErrorCause.memo, ErrorCause.recall]);
        final point = analysis.diagnosis!.hypotheses.first.point;
        expect(point.kind, BlockKind.edge);
        expect(point.expected, hasLength(1));
        expect(point.moveCount, 0);
      });

      test('uno spigolo in più è memo o richiamo', () {
        final analysis = analyze(
          stream([
            ...blocks.sublist(0, lastEdge + 1),
            _edge(planner, other),
            ...blocks.sublist(lastEdge + 1),
          ]),
        );

        expect(causesOf(analysis), [ErrorCause.memo, ErrorCause.recall]);
        final point = analysis.diagnosis!.hypotheses.first.point;
        final block = analysis.segments[point.segmentIndex!];
        expect(point.observed, [other]);
        expect(point.letterIndex, isNull);
        expect((point.firstMove, point.endMove), (block.start, block.end));
      });

      test('un angolo dimenticato è una lettera persa degli angoli', () {
        final analysis = analyze(stream(blocks.sublist(0, blocks.length - 1)));

        expect(causesOf(analysis), [ErrorCause.memo, ErrorCause.recall]);
        final point = analysis.diagnosis!.hypotheses.first.point;
        expect(point.kind, BlockKind.corner);
      });

      test('la parità che serve e non viene eseguita è un errore', () {
        final needing = readMoves(_flatScrambleA);
        final needingState = CubeState.solved.applyAll(needing);
        final needingBlocks = _plannedBlocks(planner, needingState);
        final observed = stream([
          for (final block in needingBlocks)
            if (block.kind != BlockKind.parity) block,
        ]);

        final analysis = analyze(observed, _flatScrambleA);
        final diagnosis = analysis.diagnosis!;

        expect(diagnosis.outcome, Outcome.dnf);
        expect(diagnosis.causes, [ErrorCause.parityError]);
        final point = diagnosis.hypotheses.single.point;
        expect(point.kind, BlockKind.parity);
        expect(point.parityFault, ParityFault.forgotten);
        expect(point.moveCount, 0);
        final edgeBlocks = analysis.segments.whereType<RecognizedBlock>().where(
          (block) => block.kind == BlockKind.edge,
        );
        expect(point.firstMove, edgeBlocks.last.end);
      });

      test('un errore dentro la parità è anche di esecuzione', () {
        final needing = readMoves(_flatScrambleA);
        final needingBlocks = _plannedBlocks(
          planner,
          CubeState.solved.applyAll(needing),
        );
        final clean = stream(needingBlocks);
        final edgesLength = stream([
          for (final block in needingBlocks)
            if (block.kind == BlockKind.edge) block,
        ]).length;
        final parityLength = stream([
          needingBlocks.firstWhere((block) => block.kind == BlockKind.parity),
        ]).length;
        final at = edgesLength + parityLength ~/ 2;
        final observed = [
          ...clean.sublist(0, at),
          Move(clean[at].face.opposite, clean[at].turn),
          ...clean.sublist(at + 1),
        ];

        final diagnosis = analyze(observed, _flatScrambleA).diagnosis!;

        expect(diagnosis.outcome, Outcome.dnf);
        expect(
          diagnosis.causes,
          containsAll([ErrorCause.parityError, ErrorCause.algorithmExecution]),
        );
        expect(diagnosis.isExplained, isTrue);
      });

      test('una parità eseguita quando non serve è un errore', () {
        final planned = _plannedBlocks(planner, state);
        final edgeCount = planned
            .where((block) => block.kind == BlockKind.edge)
            .length;
        final analysis = analyze(
          stream([
            ...planned.sublist(0, edgeCount),
            _parity(planner, 0),
            ...planned.sublist(edgeCount),
          ]),
        );

        final diagnosis = analysis.diagnosis!;

        expect(analysis.letters!.parityCorrect, isFalse);
        expect(diagnosis.outcome, Outcome.dnf);
        expect(diagnosis.causes, [ErrorCause.parityError]);
        final point = diagnosis.hypotheses.single.point;
        final block = analysis.segments[point.segmentIndex!];
        expect(point.kind, BlockKind.parity);
        expect(point.parityFault, ParityFault.unneeded);
        expect(block, isA<RecognizedBlock>());
        expect((point.firstMove, point.endMove), (block.start, block.end));
        expect(diagnosis.isExplained, isTrue);
      });

      test('le ipotesi seguono il punto della solve', () {
        final analysis = analyze(
          stream([
            ...blocks.sublist(0, lastEdge),
            _edge(planner, other),
            ...blocks.sublist(lastEdge + 1, blocks.length - 1),
          ]),
        );

        final firstMoves = [
          for (final hypothesis in analysis.diagnosis!.hypotheses)
            hypothesis.point.firstMove,
        ];
        expect(firstMoves, orderedEquals([...firstMoves]..sort()));
        expect(analysis.diagnosis!.causes, contains(ErrorCause.wrongSetup));
      });

      group('con una mossa sbagliata in un blocco', () {
        /// Le mosse della solve di prova con quella al posto [offset] del
        /// blocco [index] sostituita da una di un'altra faccia. Gli errori
        /// sono a metà blocco: l'algoritmo ha quindici quarti di giro, il
        /// setup al massimo cinque.
        List<Move> damaged(int index, int offset) {
          final clean = stream(blocks);
          final at = stream(blocks.sublist(0, index)).length + offset;
          return [
            ...clean.sublist(0, at),
            Move(clean[at].face.opposite, clean[at].turn),
            ...clean.sublist(at + 1),
          ];
        }

        test("negli spigoli è un errore di esecuzione dell'algoritmo", () {
          final analysis = analyze(damaged(lastEdge, 8));
          final diagnosis = analysis.diagnosis!;
          final point = diagnosis.hypotheses.single.point;
          final stretch = analysis.segments[point.segmentIndex!];

          expect(diagnosis.outcome, Outcome.dnf);
          expect(diagnosis.causes, [ErrorCause.algorithmExecution]);
          expect(diagnosis.isExplained, isTrue);
          expect(stretch, isA<UnrecognizedStretch>());
          expect(point.kind, BlockKind.edge);
          expect(point.letterIndex, lastEdge);
          expect(point.expected, [edgeMemo.last]);
          expect(point.observed, isEmpty);
          expect(
            (point.firstMove, point.endMove),
            (stretch.start, stretch.end),
          );
        });

        test("negli angoli è un errore di esecuzione dell'algoritmo", () {
          final analysis = analyze(damaged(blocks.length - 1, 8));
          final diagnosis = analysis.diagnosis!;
          final point = diagnosis.hypotheses.single.point;
          final stretch = analysis.segments[point.segmentIndex!];

          expect(diagnosis.causes, [ErrorCause.algorithmExecution]);
          expect(stretch, isA<UnrecognizedStretch>());
          expect(point.kind, BlockKind.corner);
          expect(point.letterIndex, cornerMemo.length - 1);
          expect(point.expected, [cornerMemo.last]);
          expect(
            (point.firstMove, point.endMove),
            (stretch.start, stretch.end),
          );
        });
      });
    });
  });
}
