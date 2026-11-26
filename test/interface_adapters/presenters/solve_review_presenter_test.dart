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
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_review_state.dart';
import 'package:blindsolveit/use_cases/attempt_evaluator.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';

/// Uno scramble di 12 mosse che non capovolge spigoli (solo F2 e B2): ha
/// almeno tre spigoli da memorizzare e non vuole la parità.
const _flatScrambleB = "D2 L U2 R' B2 D L2 F2 U' R2 D' L'";

/// Un altro scramble di 12 mosse che non capovolge spigoli: vuole la parità.
const _flatScrambleA = "R U2 L' D R2 F2 U' B2 R' D2 L U";

/// L'istante di salvataggio delle solve di prova.
final _savedAt = DateTime.utc(2026, 11, 12, 10, 30);

/// Un tentativo con lo scramble [scramble], le mosse [moves] (nella forma del
/// cubo) a 100 ms l'una dall'altra dal 2000, la memo da 1300, la fine a 5000
/// (o subito dopo l'ultima mossa, se sono più di 30) e il cubo tenuto come
/// dice [orientation]. Senza mosse l'esecuzione non è mai cominciata.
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
  moves: [
    for (var index = 0; index < moves.length; index++)
      TimedMove(moves[index], 2000 + 100 * index),
  ],
  memoStartedAt: 1300,
  executionStartedAt: moves.isEmpty ? null : 2000,
  endedAt: max(5000, 2000 + 100 * moves.length),
);

/// Il tentativo salvato con l'esito che gli dà `AttemptEvaluator`, come
/// l'orchestratore.
SavedAttempt _saved(
  Attempt attempt, {
  String note = '',
  Set<ErrorCause> userCauses = const {},
}) => SavedAttempt(
  id: 7,
  savedAt: _savedAt,
  attempt: attempt,
  outcome: const AttemptEvaluator().evaluate(attempt).outcome,
  note: note,
  userCauses: userCauses,
);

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

/// Le mosse di [blocks], con ogni mezzo giro in due quarti di giro.
List<Move> _stream(List<_Block> blocks) =>
    quarterTurns([for (final block in blocks) ...block.moves]);

void main() {
  const presenter = SolveReviewPresenter();
  const analyzer = SolveAnalyzer();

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

  /// Il tentativo di [observed] sullo scramble di prova.
  Attempt attemptOf(
    List<Move> observed, [
    Orientation held = Orientation.standard,
  ]) => _attemptOf(scramble, observed, held);

  /// La revisione della solve che esegue [executed], blocco per blocco.
  SolveReviewState reviewBlocks(List<_Block> executed) =>
      presenter.review(_saved(attemptOf(_stream(executed))));

  /// La revisione della solve che esegue le mosse [observed].
  SolveReviewState reviewMoves(List<Move> observed) =>
      presenter.review(_saved(attemptOf(observed)));

  /// Il posto delle mosse segnalate di [review].
  List<int> flagged(SolveReviewState review) => [
    for (final move in review.moves)
      if (move.isFlagged) move.index,
  ];

  /// Le differenze di [letters], cioè le lettere che non corrispondono.
  List<ReviewLetter> differences(List<ReviewLetter> letters) => [
    for (final letter in letters)
      if (letter.isDifference) letter,
  ];

  test('lo stato di prova ha qualche spigolo e non vuole la parità', () {
    expect(edgeMemo.length, greaterThanOrEqualTo(3));
    expect(cornerMemo, isNotEmpty);
    expect(planner.needsParity(state), isFalse);
  });

  group('SolveReviewPresenter: dati del tentativo', () {
    test('riporta id, istante, esito con i tempi e nota', () {
      final saved = _saved(
        attemptOf(_stream(blocks)),
        note: 'Tutto liscio',
        userCauses: {ErrorCause.recall, ErrorCause.memo},
      );

      final review = presenter.review(saved);

      expect(review.id, 7);
      expect(review.savedAt, _savedAt);
      expect(review.result, saved.result);
      expect(review.result.outcome, Outcome.success);
      expect(review.note, 'Tutto liscio');
      expect(review.userCauses, {ErrorCause.recall, ErrorCause.memo});
    });

    test('senza nota il testo è vuoto e le cause non ci sono', () {
      final review = presenter.review(_saved(attemptOf(_stream(blocks))));

      expect(review.note, isEmpty);
      expect(review.userCauses, isEmpty);
    });

    test('ogni mossa ha posto, notazione e tempo dalla prima', () {
      final observed = _stream(blocks);

      final review = presenter.review(_saved(attemptOf(observed)));

      expect(review.moves, hasLength(observed.length));
      for (var index = 0; index < observed.length; index++) {
        final move = review.moves[index];
        expect(move.index, index);
        expect(move.notation, observed[index].toString(), reason: '#$index');
        expect(move.elapsed, Duration(milliseconds: 100 * index));
      }
    });

    test("la notazione è quella dell'utente che tiene il cubo come sa", () {
      final held = Orientation.all.firstWhere(
        (orientation) =>
            orientation.top == Face.down && orientation.front == Face.front,
      );
      final observed = _stream(_plannedBlocks(_planner(held), state));
      final attempt = attemptOf(observed, held);

      final review = presenter.review(_saved(attempt));

      final analysis = analyzer.analyze(attempt);
      expect(
        [for (final move in review.moves) move.notation],
        [for (final move in analysis.moves) move.userMove.toString()],
      );
      final cubeNotation = [for (final move in observed) move.toString()];
      expect([
        for (final move in review.moves) move.notation,
      ], isNot(cubeNotation));
    });

    test('senza mosse non ci sono mosse né blocchi, ma le lettere mancano', () {
      final review = presenter.review(_saved(attemptOf(const [])));

      expect(review.moves, isEmpty);
      expect(review.blocks, isEmpty);
      expect(review.hasAnalysis, isTrue);
      expect(review.result.outcome, Outcome.dnf);
      final edges = review.letters!.edges;
      expect(
        [for (final letter in edges) letter.kind],
        [for (final _ in edgeMemo) LetterEditKind.missing],
      );
      expect([for (final letter in edges) letter.expected], edgeMemo);
      expect(review.hypotheses, isNotEmpty);
    });

    test('con un altro metodo non ci sono blocchi, lettere né ipotesi', () {
      final observed = _stream(blocks);
      final method = Method(
        name: 'Altro metodo',
        edgeBuffer: Method.oldPochmann.edgeBuffer,
        edgeTarget: Method.oldPochmann.edgeTarget,
        cornerBuffer: Method.oldPochmann.cornerBuffer,
        cornerTarget: Method.oldPochmann.cornerTarget,
      );
      final attempt = Attempt(
        scramble: scramble,
        preferences: AttemptPreferences(
          method: method,
          scheme: LetterScheme.speffz,
          orientation: Orientation.standard,
        ),
        moves: [
          for (var index = 0; index < observed.length; index++)
            TimedMove(observed[index], 2000 + 100 * index),
        ],
        memoStartedAt: 1300,
        executionStartedAt: 2000,
        endedAt: 2000 + 100 * observed.length,
      );

      final review = presenter.review(_saved(attempt));

      expect(review.moves, hasLength(observed.length));
      expect(review.blocks, isEmpty);
      expect(review.letters, isNull);
      expect(review.hasAnalysis, isFalse);
      expect(review.hypotheses, isEmpty);
      expect(review.plusTwo, isNull);
      expect(review.isExplained, isTrue);
    });
  });

  group('SolveReviewPresenter: blocchi', () {
    test('sono quelli della memo, nell\'ordine in cui si eseguono', () {
      final review = reviewBlocks(blocks);

      expect(
        [for (final block in review.blocks) block.kind],
        [for (final block in blocks) block.kind],
      );
      expect(
        [for (final block in review.blocks) block.letter],
        [for (final block in blocks) block.letter],
      );
      expect(
        [for (final block in review.blocks) block.index],
        [for (var index = 0; index < blocks.length; index++) index],
      );
    });

    test('coprono tutte le mosse, uno dopo l\'altro', () {
      final review = reviewBlocks(blocks);

      expect(review.blocks.first.firstMove, 0);
      for (var index = 1; index < review.blocks.length; index++) {
        expect(
          review.blocks[index].firstMove,
          review.blocks[index - 1].endMove,
        );
      }
      expect(review.blocks.last.endMove, review.moves.length);
      expect(
        review.blocks.fold<int>(0, (sum, block) => sum + block.moveCount),
        review.moves.length,
      );
    });

    test('un blocco dura dalla sua prima mossa alla prima del successivo', () {
      final review = reviewBlocks(blocks);

      for (final block in review.blocks) {
        expect(block.start, review.moves[block.firstMove].elapsed);
      }
      for (var index = 0; index + 1 < review.blocks.length; index++) {
        expect(
          review.blocks[index].duration,
          review.blocks[index + 1].start - review.blocks[index].start,
        );
      }
    });

    test("l'ultimo blocco dura fino alla fine e la somma è l'esecuzione", () {
      final review = reviewBlocks(blocks);

      final total = review.blocks.fold<Duration>(
        Duration.zero,
        (sum, block) => sum + block.duration,
      );
      expect(total, review.result.executionTime);
      expect(
        review.blocks.last.duration,
        review.result.executionTime - review.blocks.last.start,
      );
    });

    test('mosse che non sono blocchi sono un solo tratto senza tipo', () {
      final review = presenter.review(_saved(attemptOf(readMoves("U R U'"))));

      final block = review.blocks.single;
      expect(block.kind, isNull);
      expect(block.letter, isNull);
      expect((block.firstMove, block.endMove), (0, 3));
    });

    test('la parità è un blocco senza lettera, con la sua variante', () {
      final needing = readMoves(_flatScrambleA);
      final needingState = CubeState.solved.applyAll(needing);
      final needingBlocks = _plannedBlocks(planner, needingState);
      final attempt = _attemptOf(
        needing,
        _stream(needingBlocks),
        Orientation.standard,
      );

      final review = presenter.review(_saved(attempt));

      final analysis = analyzer.analyze(attempt);
      final parity = review.blocks.where(
        (block) => block.kind == BlockKind.parity,
      );
      expect(parity, hasLength(1));
      expect(parity.single.letter, isNull);
      for (final block in review.blocks) {
        final segment = analysis.segments[block.index] as RecognizedBlock;
        expect(block.variant, segment.variant, reason: '#${block.index}');
        expect(block.isShortcut, segment.isShortcut);
      }
    });
  });

  group('SolveReviewPresenter: scramble e orientamento', () {
    test('lo scramble è in notazione, le mosse separate da uno spazio', () {
      final review = reviewBlocks(blocks);

      expect(review.scramble, _flatScrambleB);
    });

    test('senza mosse nello scramble il testo è vuoto', () {
      final attempt = _attemptOf(const [], const [], Orientation.standard);

      expect(presenter.review(_saved(attempt)).scramble, isEmpty);
    });

    test("l'orientamento è quello con cui il cubo era tenuto", () {
      final held = Orientation.all.firstWhere(
        (orientation) =>
            orientation.top == Face.down && orientation.front == Face.front,
      );
      final observed = _stream(_plannedBlocks(_planner(held), state));

      final review = presenter.review(_saved(attemptOf(observed, held)));

      expect(review.orientation, held);
      expect(reviewBlocks(blocks).orientation, Orientation.standard);
    });

    test("lo scramble non cambia con l'orientamento", () {
      final held = Orientation.all.firstWhere(
        (orientation) =>
            orientation.top == Face.down && orientation.front == Face.front,
      );
      final observed = _stream(_plannedBlocks(_planner(held), state));

      final review = presenter.review(_saved(attemptOf(observed, held)));

      expect(review.scramble, _flatScrambleB);
    });
  });

  group('SolveReviewPresenter: parti dei blocchi', () {
    test("le parti coprono le mosse del blocco, una dopo l'altra", () {
      final review = reviewBlocks(blocks);

      for (final block in review.blocks) {
        final parts = block.parts;
        expect(parts, isNotEmpty, reason: '#${block.index}');
        expect(parts.first.firstMove, block.firstMove);
        expect(parts.last.endMove, block.endMove);
        for (var index = 1; index < parts.length; index++) {
          expect(parts[index].firstMove, parts[index - 1].endMove);
        }
        expect(parts.every((part) => part.moveCount > 0), isTrue);
      }
    });

    test("sono quelle della divisione dell'analisi, senza le vuote", () {
      final attempt = attemptOf(_stream(blocks));

      final review = presenter.review(_saved(attempt));

      final analysis = analyzer.analyze(attempt);
      for (final block in review.blocks) {
        final split = analysis.splits[block.index]!;
        expect(
          [for (final part in block.parts) (part.part, part.moveCount)],
          [
            for (final part in BlockPart.values)
              if (split.countOf(part) > 0) (part, split.countOf(part)),
          ],
          reason: '#${block.index}',
        );
      }
    });

    test('un blocco con setup ha setup, algoritmo e annullamento', () {
      final review = reviewBlocks([_edge(planner, other)]);

      expect(
        [for (final part in review.blocks.single.parts) part.part],
        [BlockPart.setup, BlockPart.algorithm, BlockPart.undo],
      );
    });

    test('il setup e il suo annullamento hanno lo stesso numero di mosse', () {
      final review = reviewBlocks([_edge(planner, other)]);

      final parts = review.blocks.single.parts;
      expect(parts.first.moveCount, parts.last.moveCount);
    });

    test("la parità ha solo l'algoritmo", () {
      final needing = readMoves(_flatScrambleA);
      final needingBlocks = _plannedBlocks(
        planner,
        CubeState.solved.applyAll(needing),
      );
      final attempt = _attemptOf(
        needing,
        _stream(needingBlocks),
        Orientation.standard,
      );

      final review = presenter.review(_saved(attempt));

      final parity = review.blocks.singleWhere(
        (block) => block.kind == BlockKind.parity,
      );
      expect(parity.parts, hasLength(1));
      expect(parity.parts.single.part, BlockPart.algorithm);
      expect(parity.parts.single.firstMove, parity.firstMove);
      expect(parity.parts.single.endMove, parity.endMove);
    });

    test('un tratto non riconosciuto non ha parti', () {
      final review = presenter.review(_saved(attemptOf(readMoves("U R U'"))));

      expect(review.blocks.single.kind, isNull);
      expect(review.blocks.single.parts, isEmpty);
    });
  });

  group('SolveReviewPresenter: parità eseguita', () {
    test('è la prima mossa del blocco della parità', () {
      final needing = readMoves(_flatScrambleA);
      final needingBlocks = _plannedBlocks(
        planner,
        CubeState.solved.applyAll(needing),
      );
      final attempt = _attemptOf(
        needing,
        _stream(needingBlocks),
        Orientation.standard,
      );

      final review = presenter.review(_saved(attempt));

      final parity = review.blocks.singleWhere(
        (block) => block.kind == BlockKind.parity,
      );
      expect(review.letters!.parityPerformed, 1);
      expect(review.letters!.parityFirstMove, parity.firstMove);
    });

    test("senza la parità eseguita non c'è", () {
      final review = reviewBlocks(blocks);

      expect(review.letters!.parityPerformed, 0);
      expect(review.letters!.parityFirstMove, isNull);
    });

    test("senza mosse non c'è", () {
      final review = presenter.review(_saved(attemptOf(const [])));

      expect(review.letters!.parityFirstMove, isNull);
    });
  });

  group('SolveReviewPresenter: lettere', () {
    test('una solve come da memo ha tutte le lettere giuste', () {
      final letters = reviewBlocks(blocks).letters!;

      expect(letters.isExact, isTrue);
      expect([for (final letter in letters.edges) letter.expected], edgeMemo);
      expect([for (final letter in letters.edges) letter.observed], edgeMemo);
      expect([
        for (final letter in letters.corners) letter.expected,
      ], cornerMemo);
      expect([
        for (final letter in letters.corners) letter.observed,
      ], cornerMemo);
      expect(differences(letters.edges), isEmpty);
      expect(differences(letters.corners), isEmpty);
      expect(letters.parityExpected, isFalse);
      expect(letters.parityPerformed, 0);
      expect(letters.parityCorrect, isTrue);
    });

    test('ogni lettera punta al blocco che la contiene', () {
      final review = reviewBlocks(blocks);
      final letters = review.letters!;

      for (var index = 0; index < letters.edges.length; index++) {
        expect(letters.edges[index].segmentIndex, index);
        expect(letters.edges[index].firstMove, review.blocks[index].firstMove);
      }
      for (var index = 0; index < letters.corners.length; index++) {
        final block = edgeMemo.length + index;
        expect(letters.corners[index].segmentIndex, block);
        expect(
          letters.corners[index].firstMove,
          review.blocks[block].firstMove,
        );
      }
    });

    test('con la parità i blocchi degli angoli scalano di un posto', () {
      final needing = readMoves(_flatScrambleA);
      final needingState = CubeState.solved.applyAll(needing);
      final needingBlocks = _plannedBlocks(planner, needingState);
      final attempt = _attemptOf(
        needing,
        _stream(needingBlocks),
        Orientation.standard,
      );
      final edgeCount = planner.edgeMemo(needingState).length;

      final letters = presenter.review(_saved(attempt)).letters!;

      expect(letters.parityExpected, isTrue);
      expect(letters.parityPerformed, 1);
      expect(letters.isExact, isTrue);
      expect(letters.corners, isNotEmpty);
      expect(letters.corners.first.segmentIndex, edgeCount + 1);
    });

    test('uno spigolo sbagliato è una sostituzione che punta al blocco', () {
      final review = reviewBlocks([
        ...blocks.sublist(0, lastEdge),
        _edge(planner, other),
        ...blocks.sublist(lastEdge + 1),
      ]);

      final letters = review.letters!;
      final difference = differences(letters.edges).single;
      expect(difference.kind, LetterEditKind.substitution);
      expect(difference.expected, edgeMemo.last);
      expect(difference.observed, other);
      expect(difference.segmentIndex, lastEdge);
      expect(difference.firstMove, review.blocks[lastEdge].firstMove);
      expect(differences(letters.corners), isEmpty);
      expect(letters.isExact, isFalse);
    });

    test('uno spigolo dimenticato è una lettera mancante senza blocco', () {
      final letters = reviewBlocks([
        ...blocks.sublist(0, lastEdge),
        ...blocks.sublist(lastEdge + 1),
      ]).letters!;

      final difference = differences(letters.edges).single;
      expect(difference.kind, LetterEditKind.missing);
      expect(difference.expected, edgeMemo.last);
      expect(difference.observed, isNull);
      expect(difference.segmentIndex, isNull);
      expect(difference.firstMove, isNull);
    });

    test('uno spigolo in più è una lettera in più', () {
      final review = reviewBlocks([
        ...blocks.sublist(0, lastEdge + 1),
        _edge(planner, other),
        ...blocks.sublist(lastEdge + 1),
      ]);

      final difference = differences(review.letters!.edges).single;
      expect(difference.kind, LetterEditKind.extra);
      expect(difference.expected, isNull);
      expect(difference.observed, other);
      expect(review.blocks[difference.segmentIndex!].letter, other);
    });

    test('un angolo dimenticato è una lettera mancante degli angoli', () {
      final executed = blocks.sublist(0, blocks.length - 1);
      final letters = reviewBlocks(executed).letters!;

      expect(differences(letters.edges), isEmpty);
      final difference = differences(letters.corners).single;
      expect(difference.kind, LetterEditKind.missing);
      expect(difference.expected, cornerMemo.last);
    });

    test('la parità che serve e non viene eseguita non è giusta', () {
      final needing = readMoves(_flatScrambleA);
      final needingState = CubeState.solved.applyAll(needing);
      final observed = _stream([
        for (final block in _plannedBlocks(planner, needingState))
          if (block.kind != BlockKind.parity) block,
      ]);
      final attempt = _attemptOf(needing, observed, Orientation.standard);

      final letters = presenter.review(_saved(attempt)).letters!;

      expect(letters.parityExpected, isTrue);
      expect(letters.parityPerformed, 0);
      expect(letters.parityCorrect, isFalse);
      expect(letters.isExact, isFalse);
    });
  });

  group('SolveReviewPresenter: errori', () {
    test('un successo non ha ipotesi né mosse o blocchi segnalati', () {
      final review = reviewBlocks(blocks);

      expect(review.result.outcome, Outcome.success);
      expect(review.hypotheses, isEmpty);
      expect(review.causes, isEmpty);
      expect(review.plusTwo, isNull);
      expect(review.isExplained, isTrue);
      expect(flagged(review), isEmpty);
      expect(review.blocks.where((block) => block.hasError), isEmpty);
    });

    test('le ipotesi sono quelle dell\'analizzatore', () {
      final attempt = attemptOf(
        _stream([
          ...blocks.sublist(0, lastEdge),
          _edge(planner, other),
          ...blocks.sublist(lastEdge + 1),
        ]),
      );

      final review = presenter.review(_saved(attempt));

      final diagnosis = analyzer.analyze(attempt).diagnosis!;
      expect(review.hypotheses, diagnosis.hypotheses);
      expect(review.causes, diagnosis.causes);
      expect(review.isExplained, diagnosis.isExplained);
      expect(review.plusTwo, isNull);
    });

    test('una lettera sbagliata segnala le mosse e il blocco del punto', () {
      final review = reviewBlocks([
        ...blocks.sublist(0, lastEdge),
        _edge(planner, other),
        ...blocks.sublist(lastEdge + 1),
      ]);

      expect(review.result.outcome, Outcome.dnf);
      expect(review.causes, [
        ErrorCause.memo,
        ErrorCause.recall,
        ErrorCause.wrongSetup,
      ]);
      final block = review.blocks[lastEdge];
      expect(flagged(review), [
        for (var index = block.firstMove; index < block.endMove; index++) index,
      ]);
      expect(
        [
          for (final item in review.blocks)
            if (item.hasError) item.index,
        ],
        [lastEdge],
      );
    });

    test('una lettera dimenticata non ha mosse da segnalare', () {
      final review = reviewBlocks([
        ...blocks.sublist(0, lastEdge),
        ...blocks.sublist(lastEdge + 1),
      ]);

      expect(review.causes, [ErrorCause.memo, ErrorCause.recall]);
      expect(review.isExplained, isTrue);
      expect(flagged(review), isEmpty);
      expect(review.blocks.where((block) => block.hasError), isEmpty);
    });

    test('un +2 con una mossa in più la segnala insieme al suo blocco', () {
      final solve = _stream(blocks);
      const extra = Move(Face.down, Turn.clockwise);

      final review = reviewMoves([...solve, extra]);

      expect(review.result.outcome, Outcome.plusTwo);
      expect(review.hypotheses, isEmpty);
      expect(review.plusTwo!.kind, PlusTwoKind.extraMoves);
      expect(flagged(review), [solve.length]);
      final block = review.blockOfMove(solve.length)!;
      expect(review.blocks[block].hasError, isTrue);
      expect(review.isExplained, isTrue);
    });

    test('un +2 con una mossa che manca non ha mosse da segnalare', () {
      final solve = _stream(blocks);

      final review = reviewMoves(solve.sublist(0, solve.length - 1));

      expect(review.result.outcome, Outcome.plusTwo);
      expect(review.plusTwo!.kind, PlusTwoKind.missingMove);
      expect(flagged(review), isEmpty);
      expect(review.blocks.where((block) => block.hasError), isEmpty);
    });

    test('mosse che non sono blocchi segnalano il tratto senza tipo', () {
      final review = presenter.review(_saved(attemptOf(readMoves("U R U'"))));

      final untyped = review.hypotheses.where(
        (hypothesis) => hypothesis.point.kind == null,
      );
      expect(untyped, isNotEmpty);
      expect(
        {for (final hypothesis in untyped) hypothesis.cause},
        {ErrorCause.setupExecution, ErrorCause.algorithmExecution},
      );
      expect(flagged(review), [0, 1, 2]);
      expect(review.blocks.single.hasError, isTrue);
    });
  });
}
