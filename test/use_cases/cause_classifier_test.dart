import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/solve_analysis.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/use_cases/cause_classifier.dart';
import 'package:blindsolveit/use_cases/letter_comparer.dart';

import '../fixtures/memo_states.dart';
import '../fixtures/quarter_turns.dart';
import '../fixtures/solve_segments.dart';

void main() {
  const comparer = LetterComparer();
  const classifier = CauseClassifier();
  final planner = speffzPlanner();

  /// Le ipotesi del classificatore per le [segments] di una solve da [state],
  /// con le [moves] date o, senza, mosse qualunque.
  List<ErrorHypothesis> classify(
    CubeState state,
    List<ExecutionSegment> segments, [
    List<Move>? moves,
  ]) {
    final letters = comparer.compare(
      planner: planner,
      state: state,
      segments: segments,
    );
    return classifier.classify(
      planner: planner,
      state: state,
      letters: letters,
      segments: segments,
      moves: moves ?? fillerMoves(segments.isEmpty ? 0 : segments.last.end),
    );
  }

  /// Le ipotesi per la solve scritta in breve come in [solveFrom], con i
  /// tratti non riconosciuti fatti delle mosse [stretches].
  List<ErrorHypothesis> classifyNotation(
    CubeState state,
    String notation,
    List<List<Move>> stretches,
  ) {
    final solve = solveFrom(notation, stretches);
    return classify(state, solve.segments, solve.moves);
  }

  /// Le mosse del blocco della lettera [letter] di tipo [kind] come quarti di
  /// giro.
  List<Move> blockOf(BlockKind kind, String letter) => quarterTurns(
    kind == BlockKind.edge
        ? planner.edgeSequence(letter).cubeMoves
        : planner.cornerSequence(letter).cubeMoves,
  );

  /// Quanti quarti di giro hanno il setup e l'algoritmo del blocco di
  /// [letter]: lo stesso setup, poi l'algoritmo, poi l'annullamento.
  (int, int) lengthsOf(BlockKind kind, String letter) {
    final manager = planner.setupMoves;
    final setup = kind == BlockKind.edge
        ? manager.edgeSetup(letter)!
        : manager.cornerSetup(letter)!;
    final setupTurns = quarterTurns(setup.toMoveSequence().cubeMoves).length;
    return (setupTurns, blockOf(kind, letter).length - 2 * setupTurns);
  }

  /// Le [moves] con quella al posto [index] sostituita da una di un'altra
  /// faccia.
  List<Move> replaced(List<Move> moves, int index) => [
    ...moves.sublist(0, index),
    Move(moves[index].face.opposite, moves[index].turn),
    ...moves.sublist(index + 1),
  ];

  /// Le ipotesi di [hypotheses] con la causa [cause].
  List<ErrorHypothesis> hypothesesWith(
    List<ErrorHypothesis> hypotheses,
    ErrorCause cause,
  ) => [
    for (final hypothesis in hypotheses)
      if (hypothesis.cause == cause) hypothesis,
  ];

  /// Ogni ipotesi in breve: la causa, il tipo di blocco e le mosse.
  List<String> summary(List<ErrorHypothesis> hypotheses) => [
    for (final hypothesis in hypotheses)
      '${hypothesis.cause.name} ${hypothesis.point.kind?.name} '
          '${hypothesis.point.firstMove}..${hypothesis.point.endMove}',
  ];

  /// Una lettera dello schema che non è in [memo] e ha un blocco di
  /// [kind].
  String otherThan(List<String> memo, BlockKind kind) {
    final manager = planner.setupMoves;
    return LetterScheme.speffz.letters.firstWhere(
      (letter) =>
          !memo.contains(letter) &&
          (kind == BlockKind.edge
              ? manager.edgeSetup(letter) != null
              : manager.cornerSetup(letter) != null),
    );
  }

  group('CauseClassifier: stato con una sola memo', () {
    final state = threeCycles();
    final edgeMemo = planner.edgeMemo(state);
    final cornerMemo = planner.cornerMemo(state);
    final otherEdge = otherThan(edgeMemo, BlockKind.edge);
    final otherCorner = otherThan(cornerMemo, BlockKind.corner);

    test('lo stato di prova ha due lettere per tipo e niente parità', () {
      expect(edgeMemo, hasLength(2));
      expect(cornerMemo, hasLength(2));
      expect(planner.needsParity(state), isFalse);
    });

    test('le lettere giuste non hanno ipotesi', () {
      expect(classify(state, segmentsOf(edgeMemo, cornerMemo)), isEmpty);
    });

    group('un tratto né degli spigoli né degli angoli', () {
      // Dopo i quattro blocchi (0..40) un tratto non ha lettere mancanti a
      // cui andare: non è di nessun tipo e le sue mosse sono 40..50.
      final stretchPoint = ErrorPoint(
        kind: null,
        firstMove: 40,
        endMove: 50,
        segmentIndex: 4,
      );

      test('è un errore di esecuzione, senza sapere la parte', () {
        final segments = [
          ...segmentsOf(edgeMemo, cornerMemo),
          const UnrecognizedStretch(start: 40, end: 50),
        ];

        expect(classify(state, segments), [
          ErrorHypothesis(ErrorCause.setupExecution, stretchPoint),
          ErrorHypothesis(ErrorCause.algorithmExecution, stretchPoint),
        ]);
      });

      test('il punto non ha il tipo di blocco né la lettera', () {
        final segments = [
          ...segmentsOf(edgeMemo, cornerMemo),
          const UnrecognizedStretch(start: 40, end: 50),
        ];

        for (final hypothesis in classify(state, segments)) {
          expect(hypothesis.point.kind, isNull);
          expect(hypothesis.point.letterIndex, isNull);
          expect(hypothesis.point.expected, isEmpty);
          expect(hypothesis.point.observed, isEmpty);
          expect(hypothesis.point.parityFault, isNull);
        }
      });

      test('ogni tratto ha le sue due ipotesi, in ordine di mosse', () {
        final notation = [
          '?',
          for (final letter in edgeMemo) 'e$letter',
          for (final letter in cornerMemo) 'c$letter',
          '?',
        ].join(' ');
        final solve = solveFrom(notation);

        expect(summary(classify(state, solve.segments, solve.moves)), [
          'setupExecution null 0..10',
          'algorithmExecution null 0..10',
          'setupExecution null 50..60',
          'algorithmExecution null 50..60',
        ]);
      });

      test('si aggiunge alle ipotesi delle lettere sbagliate', () {
        final notation = [
          'e$otherEdge',
          for (final letter in edgeMemo.skip(1)) 'e$letter',
          for (final letter in cornerMemo) 'c$letter',
          '?',
        ].join(' ');
        final solve = solveFrom(notation);

        expect(summary(classify(state, solve.segments, solve.moves)), [
          'memo edge 0..10',
          'recall edge 0..10',
          'wrongSetup edge 0..10',
          'setupExecution null 40..50',
          'algorithmExecution null 40..50',
        ]);
      });
    });

    group('un tratto non riconosciuto', () {
      // Il tratto prende il posto di una lettera degli spigoli: la prima con
      // un setup (D, che ha il bersaglio al suo posto, non ne ha).
      final at = edgeMemo.indexWhere(
        (letter) => planner.setupMoves.edgeSetup(letter)!.moves.isNotEmpty,
      );
      final letter = edgeMemo[at];
      final block = blockOf(BlockKind.edge, letter);
      final (setupTurns, algorithmTurns) = lengthsOf(BlockKind.edge, letter);

      /// Le ipotesi di una solve in cui al posto della lettera [at] degli
      /// spigoli c'è il tratto fatto delle mosse [stretch], e gli angoli sono
      /// [corners] (quelli della memo, se mancano).
      List<ErrorHypothesis> classifyStretch(
        List<Move> stretch, {
        List<String>? corners,
      }) {
        final notation = [
          for (var i = 0; i < edgeMemo.length; i++)
            i == at ? '?' : 'e${edgeMemo[i]}',
          for (final corner in corners ?? cornerMemo) 'c$corner',
        ].join(' ');
        return classifyNotation(state, notation, [stretch]);
      }

      /// Il punto del tratto fatto di [moveCount] mosse.
      ErrorPoint pointOfStretch(int moveCount) => ErrorPoint(
        kind: BlockKind.edge,
        firstMove: 10 * at,
        endMove: 10 * at + moveCount,
        letterIndex: at,
        segmentIndex: at,
        expected: [letter],
      );

      test('il blocco di prova ha setup e algoritmo', () {
        expect(setupTurns, greaterThan(0));
        expect(algorithmTurns, 15);
        expect(block, hasLength(2 * setupTurns + algorithmTurns));
      });

      test("un errore nell'algoritmo è di esecuzione dell'algoritmo", () {
        final hypotheses = classifyStretch(replaced(block, setupTurns + 5));

        expect(hypotheses, [
          ErrorHypothesis(
            ErrorCause.algorithmExecution,
            pointOfStretch(block.length),
          ),
        ]);
      });

      test('un errore nel setup è di esecuzione del setup', () {
        final hypotheses = classifyStretch(replaced(block, 0));

        expect(hypotheses, [
          ErrorHypothesis(
            ErrorCause.setupExecution,
            pointOfStretch(block.length),
          ),
        ]);
      });

      test("un errore nell'annullamento è di esecuzione del setup", () {
        final hypotheses = classifyStretch(replaced(block, block.length - 1));

        expect(hypotheses, [
          ErrorHypothesis(
            ErrorCause.setupExecution,
            pointOfStretch(block.length),
          ),
        ]);
      });

      test("errori nel setup e nell'algoritmo danno tutte e due le cause", () {
        final stretch = replaced(replaced(block, 0), setupTurns + 5);
        final point = pointOfStretch(block.length);

        expect(classifyStretch(stretch), [
          ErrorHypothesis(ErrorCause.setupExecution, point),
          ErrorHypothesis(ErrorCause.algorithmExecution, point),
        ]);
      });

      test('uguale al blocco atteso non dice quale parte è sbagliata', () {
        final moves = '${10 * at}..${10 * at + block.length}';

        expect(summary(classifyStretch(block)), [
          'setupExecution edge $moves',
          'algorithmExecution edge $moves',
        ]);
      });

      test('negli angoli il punto è nel blocco degli angoli', () {
        final cornerLetter = cornerMemo[0];
        final cornerBlock = blockOf(BlockKind.corner, cornerLetter);
        final (cornerSetup, _) = lengthsOf(BlockKind.corner, cornerLetter);
        final stretch = replaced(cornerBlock, cornerSetup + 5);
        final hypotheses = classifyNotation(
          state,
          'e${edgeMemo[0]} e${edgeMemo[1]} ? c${cornerMemo[1]}',
          [stretch],
        );

        expect(hypotheses, [
          ErrorHypothesis(
            ErrorCause.algorithmExecution,
            ErrorPoint(
              kind: BlockKind.corner,
              firstMove: 20,
              endMove: 20 + cornerBlock.length,
              letterIndex: 0,
              segmentIndex: 2,
              expected: [cornerLetter],
            ),
          ),
        ]);
      });

      test('che non prende il posto di una lettera non ha parti note', () {
        final hypotheses = classifyNotation(
          state,
          'e${edgeMemo[0]} ? e${edgeMemo[1]} '
          'c${cornerMemo[0]} c${cornerMemo[1]}',
          [replaced(block, 0)],
        );
        final point = ErrorPoint(
          kind: BlockKind.edge,
          firstMove: 10,
          endMove: 10 + block.length,
          segmentIndex: 1,
        );

        expect(hypotheses, [
          ErrorHypothesis(ErrorCause.setupExecution, point),
          ErrorHypothesis(ErrorCause.algorithmExecution, point),
        ]);
      });

      test('le ipotesi seguono il punto con quelle delle lettere', () {
        final hypotheses = classifyStretch(
          replaced(block, setupTurns + 5),
          corners: [cornerMemo[0], otherCorner],
        );
        // Dopo i blocchi degli spigoli (dieci mosse l'uno, tranne il tratto)
        // comincia il primo angolo, e il secondo è quello sbagliato.
        final wrong = 10 * edgeMemo.length + block.length;

        expect(summary(hypotheses), [
          'algorithmExecution edge ${10 * at}..${10 * at + block.length}',
          'memo corner $wrong..${wrong + 10}',
          'recall corner $wrong..${wrong + 10}',
          'wrongSetup corner $wrong..${wrong + 10}',
        ]);
      });
    });

    group('una lettera sbagliata', () {
      test('degli spigoli può venire da memo, richiamo o setup', () {
        final hypotheses = classify(
          state,
          segmentsOf([edgeMemo[0], otherEdge], cornerMemo),
        );
        final point = ErrorPoint(
          kind: BlockKind.edge,
          firstMove: 10,
          endMove: 20,
          letterIndex: 1,
          segmentIndex: 1,
          expected: [edgeMemo[1]],
          observed: [otherEdge],
        );

        expect(hypotheses, [
          ErrorHypothesis(ErrorCause.memo, point),
          ErrorHypothesis(ErrorCause.recall, point),
          ErrorHypothesis(ErrorCause.wrongSetup, point),
        ]);
      });

      test('degli angoli ha il punto nel blocco degli angoli', () {
        final hypotheses = classify(
          state,
          segmentsOf(edgeMemo, [cornerMemo[0], otherCorner]),
        );
        final point = ErrorPoint(
          kind: BlockKind.corner,
          firstMove: 30,
          endMove: 40,
          letterIndex: 1,
          segmentIndex: 3,
          expected: [cornerMemo[1]],
          observed: [otherCorner],
        );

        expect(hypotheses, [
          ErrorHypothesis(ErrorCause.memo, point),
          ErrorHypothesis(ErrorCause.recall, point),
          ErrorHypothesis(ErrorCause.wrongSetup, point),
        ]);
      });

      test('la prima lettera sbagliata ha il posto 0', () {
        final hypotheses = classify(
          state,
          segmentsOf([otherEdge, edgeMemo[1]], cornerMemo),
        );

        expect(summary(hypotheses), [
          'memo edge 0..10',
          'recall edge 0..10',
          'wrongSetup edge 0..10',
        ]);
        expect(hypotheses.first.point.letterIndex, 0);
        expect(hypotheses.first.point.expected, [edgeMemo[0]]);
      });
    });

    group('una lettera in più', () {
      test('può venire da memo o richiamo, e non ha lettera attesa', () {
        final hypotheses = classify(
          state,
          segmentsOf([...edgeMemo, otherEdge], cornerMemo),
        );
        final point = ErrorPoint(
          kind: BlockKind.edge,
          firstMove: 20,
          endMove: 30,
          segmentIndex: 2,
          observed: [otherEdge],
        );

        expect(hypotheses, [
          ErrorHypothesis(ErrorCause.memo, point),
          ErrorHypothesis(ErrorCause.recall, point),
        ]);
        expect(hypotheses.first.point.letterIndex, isNull);
        expect(hypotheses.first.point.expected, isEmpty);
      });

      test('negli angoli il punto è un blocco degli angoli', () {
        final hypotheses = classify(
          state,
          segmentsOf(edgeMemo, [...cornerMemo, otherCorner]),
        );

        expect(summary(hypotheses), [
          'memo corner 40..50',
          'recall corner 40..50',
        ]);
      });
    });

    group('lettere mancanti', () {
      test('tutta la memo degli spigoli è dimenticanza di pezzi', () {
        final hypotheses = classify(state, segmentsOf(const [], cornerMemo));

        expect(hypotheses, [
          ErrorHypothesis(
            ErrorCause.forgottenPieces,
            ErrorPoint(
              kind: BlockKind.edge,
              firstMove: 0,
              endMove: 0,
              letterIndex: 0,
              expected: edgeMemo,
            ),
          ),
        ]);
      });

      test('tutta la memo degli angoli è dimenticanza di pezzi', () {
        final hypotheses = classify(state, segmentsOf(edgeMemo, const []));

        expect(hypotheses, [
          ErrorHypothesis(
            ErrorCause.forgottenPieces,
            ErrorPoint(
              kind: BlockKind.corner,
              firstMove: 20,
              endMove: 20,
              letterIndex: 0,
              expected: cornerMemo,
            ),
          ),
        ]);
      });

      test('senza nessun tratto mancano spigoli e angoli', () {
        final hypotheses = classify(state, const []);

        expect(summary(hypotheses), [
          'forgottenPieces edge 0..0',
          'forgottenPieces corner 0..0',
        ]);
      });

      test("l'ultima lettera di un ciclo è persa, non un pezzo", () {
        final hypotheses = classify(
          state,
          segmentsOf([edgeMemo[0]], cornerMemo),
        );
        final point = ErrorPoint(
          kind: BlockKind.edge,
          firstMove: 10,
          endMove: 10,
          letterIndex: 1,
          expected: [edgeMemo[1]],
        );

        expect(hypotheses, [
          ErrorHypothesis(ErrorCause.memo, point),
          ErrorHypothesis(ErrorCause.recall, point),
        ]);
      });

      test('la prima lettera di un ciclo che manca è persa, non un pezzo', () {
        final hypotheses = classify(
          state,
          segmentsOf([edgeMemo[1]], cornerMemo),
        );
        final point = ErrorPoint(
          kind: BlockKind.edge,
          firstMove: 0,
          endMove: 0,
          letterIndex: 0,
          expected: [edgeMemo[0]],
        );

        expect(hypotheses, [
          ErrorHypothesis(ErrorCause.memo, point),
          ErrorHypothesis(ErrorCause.recall, point),
        ]);
      });

      test("un angolo perso ha il posto dopo l'ultimo angolo fatto", () {
        final hypotheses = classify(
          state,
          segmentsOf(edgeMemo, [cornerMemo[0]]),
        );

        expect(summary(hypotheses), [
          'memo corner 30..30',
          'recall corner 30..30',
        ]);
        expect(hypotheses.first.point.letterIndex, 1);
      });
    });

    group('più errori', () {
      test('le ipotesi seguono il punto della solve, non il tipo', () {
        final hypotheses = classify(
          state,
          segmentsOf([edgeMemo[0], otherEdge], [cornerMemo[0], otherCorner]),
        );

        expect(summary(hypotheses), [
          'memo edge 10..20',
          'recall edge 10..20',
          'wrongSetup edge 10..20',
          'memo corner 30..40',
          'recall corner 30..40',
          'wrongSetup corner 30..40',
        ]);
      });

      test('un errore degli angoli prima di uno degli spigoli viene prima', () {
        // I tratti sono nell'ordine dell'esecuzione: se l'utente fa gli
        // angoli per primi, il loro errore ha le mosse più in alto.
        final hypotheses = classify(
          state,
          segmentsFrom(
            'c${cornerMemo[0]} c$otherCorner e${edgeMemo[0]} e$otherEdge',
          ),
        );

        expect(summary(hypotheses).first, 'memo corner 10..20');
        expect(summary(hypotheses).last, 'wrongSetup edge 30..40');
      });
    });
  });

  group('CauseClassifier: cicli della memo', () {
    final state = twoEdgeCycles();
    final memo = planner.edgeMemo(state);

    test('lo stato di prova ha sei lettere in due cicli e niente angoli', () {
      expect(memo, hasLength(6));
      expect(planner.cornerMemo(state), isEmpty);
      expect(planner.needsParity(state), isFalse);
    });

    test('le lettere giuste non hanno ipotesi', () {
      expect(classify(state, segmentsOf(memo, const [])), isEmpty);
    });

    test('un ciclo intero che manca è dimenticanza di pezzi', () {
      final hypotheses = classify(state, segmentsOf(memo.sublist(0, 2), []));

      // Le sei memo plausibili hanno la stessa distanza: quale lettera apra il
      // ciclo che manca non è dato, e conta solo che le lettere siano quattro.
      expect(summary(hypotheses), ['forgottenPieces edge 20..20']);
      expect(hypotheses.single.point.letterIndex, 2);
      expect(hypotheses.single.point.expected, hasLength(4));
    });

    test('il primo ciclo che manca è dimenticanza di pezzi', () {
      final hypotheses = classify(state, segmentsOf(memo.sublist(2), []));

      expect(hypotheses, [
        ErrorHypothesis(
          ErrorCause.forgottenPieces,
          ErrorPoint(
            kind: BlockKind.edge,
            firstMove: 0,
            endMove: 0,
            letterIndex: 0,
            expected: memo.sublist(0, 2),
          ),
        ),
      ]);
    });

    // Le memo che cominciano da un altro sticker del ciclo hanno la stessa
    // distanza: dove l'allineamento mette le lettere perse (all'inizio del
    // ciclo o alla fine) non è dato, e qui contano le cause e le lettere.
    test('un ciclo a metà è una lettera persa, non un pezzo dimenticato', () {
      final hypotheses = classify(state, segmentsOf(memo.sublist(0, 4), []));

      expect(
        {for (final hypothesis in hypotheses) hypothesis.cause},
        {ErrorCause.memo, ErrorCause.recall},
      );
      final lost = [
        for (final hypothesis in hypothesesWith(hypotheses, ErrorCause.memo))
          ...hypothesis.point.expected,
      ];
      expect(lost, hasLength(2));
    });

    test("una sola lettera dell'ultimo ciclo non è un pezzo dimenticato", () {
      final hypotheses = classify(state, segmentsOf(memo.sublist(0, 5), []));

      expect(
        {for (final hypothesis in hypotheses) hypothesis.cause},
        {ErrorCause.memo, ErrorCause.recall},
      );
      expect(hypotheses, hasLength(2));
      expect(hypotheses.first.point.expected, hasLength(1));
    });

    test('la prima lettera del primo ciclo persa, con il secondo intero', () {
      // Del primo ciclo resta solo la seconda lettera, e il secondo è intero.
      final hypotheses = classify(state, segmentsOf(memo.sublist(1), []));

      expect(summary(hypotheses), ['memo edge 0..0', 'recall edge 0..0']);
      expect(hypotheses.first.point.letterIndex, 0);
    });
  });

  group('CauseClassifier: parità', () {
    final state = swaps();
    final edgeMemo = planner.edgeMemo(state);
    final cornerMemo = planner.cornerMemo(state);

    test('lo stato di prova ha tre lettere per tipo e vuole la parità', () {
      expect(edgeMemo, hasLength(3));
      expect(cornerMemo, hasLength(3));
      expect(planner.needsParity(state), isTrue);
    });

    test('la parità eseguita quando serve non ha ipotesi', () {
      final segments = segmentsOf(edgeMemo, cornerMemo, parity: 1);

      expect(classify(state, segments), isEmpty);
    });

    test('la parità che serve e manca è un errore sulla parità', () {
      final hypotheses = classify(state, segmentsOf(edgeMemo, cornerMemo));

      expect(hypotheses, [
        ErrorHypothesis(
          ErrorCause.parityError,
          ErrorPoint(kind: BlockKind.parity, firstMove: 30, endMove: 30),
        ),
      ]);
    });

    test('la parità dimenticata ha il posto tra spigoli e angoli', () {
      final hypotheses = classify(state, segmentsOf(edgeMemo, cornerMemo));
      final point = hypotheses.single.point;

      expect(point.letterIndex, isNull);
      expect(point.segmentIndex, isNull);
      expect(point.moveCount, 0);
      expect(point.parityFault, ParityFault.forgotten);
    });

    test("con più errori la parità sta al suo posto nell'ordine", () {
      final otherCorner = otherThan(cornerMemo, BlockKind.corner);
      final hypotheses = classify(
        state,
        segmentsOf(edgeMemo, [cornerMemo[0], otherCorner, cornerMemo[2]]),
      );

      expect(summary(hypotheses), [
        'parityError parity 30..30',
        'memo corner 40..50',
        'recall corner 40..50',
        'wrongSetup corner 40..50',
      ]);
    });

    test('senza nessun tratto le lettere mancano e la parità non conta', () {
      // Nessuna lettera degli spigoli: il numero non ha la parità giusta, e
      // la causa sono le lettere.
      final hypotheses = classify(state, const []);

      expect(summary(hypotheses), [
        'forgottenPieces edge 0..0',
        'forgottenPieces corner 0..0',
      ]);
    });

    test('un ciclo intero di spigoli che manca con la parità eseguita', () {
      final hypotheses = classify(
        state,
        segmentsOf(const [], cornerMemo, parity: 1),
      );

      expect(summary(hypotheses), ['forgottenPieces edge 0..0']);
      expect(hypotheses.single.point.expected, hasLength(3));
    });

    test('la parità eseguita senza che serva è un errore sulla parità', () {
      final cycles = threeCycles();
      final edges = planner.edgeMemo(cycles);
      final corners = planner.cornerMemo(cycles);

      final hypotheses = classify(
        cycles,
        segmentsOf(edges, corners, parity: 1),
      );

      expect(planner.needsParity(cycles), isFalse);
      expect(hypotheses, [
        ErrorHypothesis(
          ErrorCause.parityError,
          ErrorPoint(
            kind: BlockKind.parity,
            firstMove: 20,
            endMove: 30,
            segmentIndex: 2,
          ),
        ),
      ]);
      expect(hypotheses.single.point.parityFault, ParityFault.unneeded);
    });

    test('la parità eseguita due volte ha una esecuzione che non serve', () {
      final hypotheses = classify(
        state,
        segmentsOf(edgeMemo, cornerMemo, parity: 2),
      );

      expect(hypotheses, [
        ErrorHypothesis(
          ErrorCause.parityError,
          ErrorPoint(
            kind: BlockKind.parity,
            firstMove: 40,
            endMove: 50,
            segmentIndex: 4,
          ),
        ),
      ]);
    });

    test('con una lettera degli spigoli in più la parità segue quelle', () {
      // Quattro lettere invece di tre: l'utente decide di non fare la
      // parità, o la fa, in base alle sue lettere. L'errore è la lettera.
      final cycles = threeCycles();
      final edges = planner.edgeMemo(cycles);
      final corners = planner.cornerMemo(cycles);
      final other = otherThan(edges, BlockKind.edge);

      final hypotheses = classify(
        cycles,
        segmentsOf([...edges, other], corners, parity: 1),
      );

      expect(summary(hypotheses), ['memo edge 20..30', 'recall edge 20..30']);
    });

    test('con una lettera degli spigoli in meno la parità segue quelle', () {
      // Due lettere invece di tre: l'utente non fa la parità perché le
      // sue lettere sono pari. L'errore è la lettera che manca.
      final hypotheses = classify(
        state,
        segmentsOf(edgeMemo.sublist(0, 2), cornerMemo),
      );

      expect(
        {for (final hypothesis in hypotheses) hypothesis.cause},
        {ErrorCause.memo, ErrorCause.recall},
      );
    });
  });

  group('CauseClassifier: parità nel posto sbagliato', () {
    final state = swaps();
    final edgeMemo = planner.edgeMemo(state);
    final cornerMemo = planner.cornerMemo(state);

    /// Il tratto, in breve, del blocco dello spigolo e dell'angolo in [index]
    /// nella memo.
    String edge(int index) => 'e${edgeMemo[index]}';
    String corner(int index) => 'c${cornerMemo[index]}';

    /// I tratti di una solve con i sei blocchi di lettere, spigoli e poi angoli
    /// (o il contrario con [cornersFirst]), e la parità inserita al [place].
    List<ExecutionSegment> withParityAt(
      int place, {
      required bool cornersFirst,
    }) {
      final edges = [for (var i = 0; i < 3; i++) edge(i)];
      final corners = [for (var i = 0; i < 3; i++) corner(i)];
      final letters = cornersFirst
          ? [...corners, ...edges]
          : [...edges, ...corners];
      letters.insert(place, 'P');
      return segmentsFrom(letters.join(' '));
    }

    /// La sola ipotesi di una parità eseguita nel posto sbagliato, nel blocco
    /// in [index].
    ErrorHypothesis misplaced(int index) => ErrorHypothesis(
      ErrorCause.parityError,
      ErrorPoint(
        kind: BlockKind.parity,
        firstMove: 10 * index,
        endMove: 10 * index + 10,
        segmentIndex: index,
        parityFault: ParityFault.misplaced,
      ),
    );

    test('lo stato di prova ha tre lettere per tipo e vuole la parità', () {
      expect(edgeMemo, hasLength(3));
      expect(cornerMemo, hasLength(3));
      expect(planner.needsParity(state), isTrue);
    });

    for (final place in [0, 1, 2, 4, 5, 6]) {
      test('parità dopo $place blocchi, spigoli prima: posto sbagliato', () {
        final hypotheses = classify(
          state,
          withParityAt(place, cornersFirst: false),
        );

        expect(hypotheses, [misplaced(place)]);
        expect(hypotheses.single.point.parityFault, ParityFault.misplaced);
      });
    }

    for (final place in [0, 1, 2, 4, 5, 6]) {
      test('parità dopo $place blocchi, angoli prima: posto sbagliato', () {
        final hypotheses = classify(
          state,
          withParityAt(place, cornersFirst: true),
        );

        expect(hypotheses, [misplaced(place)]);
      });
    }

    test('con gli angoli prima la parità in mezzo non ha ipotesi', () {
      final segments = withParityAt(3, cornersFirst: true);

      expect(classify(state, segments), isEmpty);
    });

    test('con gli angoli prima la parità dimenticata sta in mezzo', () {
      final segments = segmentsFrom(
        [
          for (var i = 0; i < 3; i++) corner(i),
          for (var i = 0; i < 3; i++) edge(i),
        ].join(' '),
      );

      final hypotheses = classify(state, segments);

      expect(hypotheses, [
        ErrorHypothesis(
          ErrorCause.parityError,
          ErrorPoint(kind: BlockKind.parity, firstMove: 30, endMove: 30),
        ),
      ]);
      expect(hypotheses.single.point.parityFault, ParityFault.forgotten);
    });

    test('con due esecuzioni fuori posto la prima è nel posto sbagliato', () {
      final segments = segmentsFrom(
        'P ${edge(0)} ${edge(1)} ${edge(2)} '
        '${corner(0)} ${corner(1)} ${corner(2)} P',
      );

      final hypotheses = classify(state, segments);

      expect(summary(hypotheses), [
        'parityError parity 0..10',
        'parityError parity 70..80',
      ]);
      expect(
        [for (final hypothesis in hypotheses) hypothesis.point.parityFault],
        [ParityFault.misplaced, ParityFault.unneeded],
      );
    });

    test('con due esecuzioni quella in mezzo è giusta, la fuori posto no', () {
      final segments = segmentsFrom(
        'P ${edge(0)} ${edge(1)} ${edge(2)} P '
        '${corner(0)} ${corner(1)} ${corner(2)}',
      );

      final hypotheses = classify(state, segments);

      expect(summary(hypotheses), ['parityError parity 0..10']);
      expect(hypotheses.single.point.parityFault, ParityFault.unneeded);
    });

    test('la parità che non serve è in più, dovunque sia', () {
      final cycles = threeCycles();
      final edges = planner.edgeMemo(cycles);
      final corners = planner.cornerMemo(cycles);
      final segments = segmentsFrom(
        'P e${edges[0]} e${edges[1]} c${corners[0]} c${corners[1]}',
      );

      final hypotheses = classify(cycles, segments);

      expect(planner.needsParity(cycles), isFalse);
      expect(summary(hypotheses), ['parityError parity 0..10']);
      expect(hypotheses.single.point.parityFault, ParityFault.unneeded);
    });

    test('con le lettere degli spigoli sbagliate la causa non è la parità', () {
      final segments = segmentsFrom(
        'P ${edge(0)} ${edge(1)} ${corner(0)} ${corner(1)} ${corner(2)}',
      );

      final hypotheses = classify(state, segments);

      expect(hypothesesWith(hypotheses, ErrorCause.parityError), isEmpty);
      expect(hypotheses, isNotEmpty);
    });

    test('senza angoli eseguiti il posto della parità non si giudica', () {
      for (final notation in [
        '${edge(0)} ${edge(1)} ${edge(2)} P',
        'P ${edge(0)} ${edge(1)} ${edge(2)}',
      ]) {
        final hypotheses = classify(state, segmentsFrom(notation));

        expect(
          hypothesesWith(hypotheses, ErrorCause.parityError),
          isEmpty,
          reason: notation,
        );
      }
    });
  });
}
