import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/attempt_result.dart';
import 'package:blindsolveit/entities/block_split.dart';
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

import '../fixtures/move_text.dart';

/// Una mossa analizzata: `R'` del cubo, `L'` dell'utente, la terza mossa a
/// 2200, 200 ms dopo l'inizio dell'esecuzione. I valori si possono cambiare.
AnalyzedMove _move({
  int index = 2,
  Move? cubeMove,
  FaceMove? userMove,
  int timestamp = 2200,
  Duration elapsed = const Duration(milliseconds: 200),
}) => AnalyzedMove(
  index: index,
  cubeMove: cubeMove ?? const Move(Face.right, Turn.counterclockwise),
  userMove: userMove ?? const FaceMove(Face.left, Turn.counterclockwise),
  timestamp: timestamp,
  elapsed: elapsed,
);

Attempt _attempt() => Attempt(
  scramble: readMoves("R U' F2"),
  preferences: AttemptPreferences(
    method: Method.oldPochmann,
    scheme: LetterScheme.speffz,
    orientation: Orientation.standard,
  ),
  moves: [
    TimedMove(readMoves('U').single, 2000),
    TimedMove(readMoves('R').single, 2100),
  ],
  memoStartedAt: 1300,
  executionStartedAt: 2000,
  endedAt: 5000,
);

RecognizedBlock _block(
  int start,
  int end, {
  BlockKind kind = BlockKind.edge,
  String? letter = 'E',
  int variant = 0,
  bool isShortcut = false,
}) => RecognizedBlock(
  start: start,
  end: end,
  kind: kind,
  letter: letter,
  variant: variant,
  isShortcut: isShortcut,
);

UnrecognizedStretch _stretch(int start, int end) =>
    UnrecognizedStretch(start: start, end: end);

/// Un confronto delle lettere senza lettere né passi.
LetterComparison _letters() => LetterComparison(
  edges: MemoComparison(observed: const [], alignment: MemoAlignment(const [])),
  corners: MemoComparison(
    observed: const [],
    alignment: MemoAlignment(const []),
  ),
  parityExpected: false,
  parityPerformed: 0,
);

const _result = AttemptResult(
  outcome: Outcome.dnf,
  memoTime: Duration(milliseconds: 700),
  executionTime: Duration(milliseconds: 3000),
  totalTime: Duration(milliseconds: 3700),
);

void main() {
  group('AnalyzedMove', () {
    test('conserva i suoi valori', () {
      final move = _move();

      expect(move.index, 2);
      expect(move.cubeMove, const Move(Face.right, Turn.counterclockwise));
      expect(move.userMove, const FaceMove(Face.left, Turn.counterclockwise));
      expect(move.timestamp, 2200);
      expect(move.elapsed, const Duration(milliseconds: 200));
    });

    test('due mosse con gli stessi valori sono uguali', () {
      expect(_move(), _move());
      expect(_move().hashCode, _move().hashCode);
    });

    test('basta un valore diverso per renderle diverse', () {
      expect(_move(), isNot(_move(index: 3)));
      expect(
        _move(),
        isNot(_move(cubeMove: const Move(Face.right, Turn.clockwise))),
      );
      expect(
        _move(),
        isNot(_move(userMove: const FaceMove(Face.left, Turn.clockwise))),
      );
      expect(_move(), isNot(_move(timestamp: 2201)));
      expect(_move(), isNot(_move(elapsed: const Duration(milliseconds: 201))));
    });

    test("si scrive con il posto, la mossa dell'utente e il tempo", () {
      expect(
        _move(elapsed: const Duration(milliseconds: 100)).toString(),
        "AnalyzedMove(#2, L', 0:00:00.100000)",
      );
    });
  });

  group('ExecutionSegment', () {
    test("conserva l'inizio, la fine e la lunghezza", () {
      final segment = _stretch(3, 11);

      expect(segment.start, 3);
      expect(segment.end, 11);
      expect(segment.length, 8);
    });

    test('un tratto non può finire prima di cominciare', () {
      expect(_stretch(4, 4).length, 0);
      expect(() => _stretch(4, 3), throwsA(isA<AssertionError>()));
      expect(() => _stretch(-1, 3), throwsA(isA<AssertionError>()));
    });
  });

  group('RecognizedBlock', () {
    test('conserva i suoi valori', () {
      final block = _block(2, 10, letter: 'A', variant: 1, isShortcut: true);

      expect(block.start, 2);
      expect(block.end, 10);
      expect(block.length, 8);
      expect(block.kind, BlockKind.edge);
      expect(block.letter, 'A');
      expect(block.variant, 1);
      expect(block.isShortcut, isTrue);
    });

    test('di solito è la variante 0 e non è una scorciatoia', () {
      final block = _block(0, 5, kind: BlockKind.corner, letter: 'G');

      expect(block.variant, 0);
      expect(block.isShortcut, isFalse);
    });

    test('la parità non ha lettera', () {
      expect(_block(0, 5, kind: BlockKind.parity, letter: null).letter, isNull);
    });

    test('due blocchi con gli stessi valori sono uguali', () {
      expect(_block(0, 5), _block(0, 5));
      expect(_block(0, 5).hashCode, _block(0, 5).hashCode);
    });

    test('basta un valore diverso per renderli diversi', () {
      expect(_block(0, 5), isNot(_block(1, 5)));
      expect(_block(0, 5), isNot(_block(0, 6)));
      expect(_block(0, 5), isNot(_block(0, 5, kind: BlockKind.corner)));
      expect(_block(0, 5), isNot(_block(0, 5, letter: 'F')));
      expect(_block(0, 5), isNot(_block(0, 5, variant: 1)));
      expect(_block(0, 5), isNot(_block(0, 5, isShortcut: true)));
    });

    test('non è uguale a un tratto non riconosciuto', () {
      expect(_block(0, 5), isNot(_stretch(0, 5)));
    });

    test('si scrive con il tipo, la lettera e il posto delle mosse', () {
      expect(_block(0, 17).toString(), 'RecognizedBlock(edge E, 0..17)');
      expect(
        _block(0, 10, letter: 'A', variant: 1, isShortcut: true).toString(),
        'RecognizedBlock(edge A #1, 0..10)',
      );
      expect(
        _block(3, 9, kind: BlockKind.parity, letter: null).toString(),
        'RecognizedBlock(parity #0, 3..9)',
      );
    });
  });

  group('UnrecognizedStretch', () {
    test('due tratti con gli stessi valori sono uguali', () {
      expect(_stretch(2, 9), _stretch(2, 9));
      expect(_stretch(2, 9).hashCode, _stretch(2, 9).hashCode);
      expect(_stretch(2, 9), isNot(_stretch(2, 10)));
      expect(_stretch(2, 9), isNot(_stretch(3, 9)));
    });

    test('si scrive con il posto delle mosse', () {
      expect(_stretch(2, 9).toString(), 'UnrecognizedStretch(2..9)');
    });
  });

  group('SolveAnalysis', () {
    test('conserva il tentativo, il risultato e le mosse', () {
      final attempt = _attempt();
      final moves = [_move(index: 0), _move(index: 1)];
      final analysis = SolveAnalysis(
        attempt: attempt,
        result: _result,
        moves: moves,
      );

      expect(analysis.attempt, same(attempt));
      expect(analysis.result, _result);
      expect(analysis.moves, moves);
    });

    test('la lista ricevuta si copia e non si può modificare', () {
      final moves = [_move(index: 0)];
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: moves,
      );

      moves.add(_move(index: 1));

      expect(analysis.moves, hasLength(1));
      expect(() => analysis.moves.add(_move()), throwsUnsupportedError);
    });

    test('senza i tratti la lista è vuota', () {
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: [_move(index: 0), _move(index: 1)],
      );

      expect(analysis.segments, isEmpty);
    });

    test("conserva i tratti, uno dopo l'altro", () {
      final segments = [_block(0, 3), _stretch(3, 5)];
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: [for (var i = 0; i < 5; i++) _move(index: i)],
        segments: segments,
      );

      expect(analysis.segments, segments);
    });

    test('la lista dei tratti si copia e non si può modificare', () {
      final segments = <ExecutionSegment>[_block(0, 2)];
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: [_move(index: 0), _move(index: 1)],
        segments: segments,
      );

      segments.add(_stretch(2, 3));

      expect(analysis.segments, hasLength(1));
      expect(
        () => analysis.segments.add(_stretch(2, 3)),
        throwsUnsupportedError,
      );
    });

    test('senza il confronto delle lettere è null', () {
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: [_move(index: 0)],
      );

      expect(analysis.letters, isNull);
    });

    test('conserva il confronto delle lettere', () {
      final letters = _letters();
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: [_move(index: 0)],
        letters: letters,
      );

      expect(analysis.letters, same(letters));
    });

    test('il confronto delle lettere non dipende dai tratti', () {
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: const [],
        letters: _letters(),
      );

      expect(analysis.segments, isEmpty);
      expect(analysis.letters, isNotNull);
    });

    test('senza la diagnosi è null', () {
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: [_move(index: 0)],
      );

      expect(analysis.diagnosis, isNull);
    });

    test('conserva la diagnosi', () {
      final diagnosis = SolveDiagnosis(outcome: Outcome.success);
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: [_move(index: 0)],
        diagnosis: diagnosis,
      );

      expect(analysis.diagnosis, same(diagnosis));
    });

    test('la diagnosi non dipende dai tratti né dalle lettere', () {
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: const [],
        diagnosis: SolveDiagnosis(outcome: Outcome.dnf),
      );

      expect(analysis.segments, isEmpty);
      expect(analysis.letters, isNull);
      expect(analysis.diagnosis, isNotNull);
    });

    test('i tratti devono coprire tutte le mosse, senza buchi', () {
      final moves = [for (var i = 0; i < 4; i++) _move(index: i)];
      final wrong = [
        // Non cominciano dalla prima mossa.
        [_stretch(1, 4)],
        // Si fermano prima dell'ultima mossa.
        [_block(0, 3)],
        // Vanno oltre l'ultima mossa.
        [_block(0, 5)],
        // Hanno un buco.
        [_block(0, 2), _stretch(3, 4)],
        // Si sovrappongono.
        [_block(0, 3), _stretch(2, 4)],
      ];

      for (final segments in wrong) {
        expect(
          () => SolveAnalysis(
            attempt: _attempt(),
            result: _result,
            moves: moves,
            segments: segments,
          ),
          throwsA(isA<AssertionError>()),
          reason: '$segments',
        );
      }
    });

    test("si scrive con l'esito e il numero di mosse", () {
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: [_move(index: 0), _move(index: 1)],
      );

      expect(analysis.toString(), 'SolveAnalysis(dnf, 2 mosse)');
    });
  });

  group('SolveAnalysis: divisioni dei blocchi', () {
    final moves = [_move(index: 0), _move(index: 1), _move(index: 2)];

    SolveAnalysis analysisWith(
      List<ExecutionSegment> segments,
      List<BlockSplit?> splits,
    ) => SolveAnalysis(
      attempt: _attempt(),
      result: _result,
      moves: moves,
      segments: segments,
      splits: splits,
    );

    test('senza divisioni la lista è vuota', () {
      final analysis = SolveAnalysis(
        attempt: _attempt(),
        result: _result,
        moves: moves,
        segments: [_block(0, 3)],
      );

      expect(analysis.splits, isEmpty);
    });

    test('ogni tratto ha la sua divisione, o null se non è un blocco', () {
      final analysis = analysisWith(
        [_block(0, 2), _stretch(2, 3)],
        const [BlockSplit(setup: 1, algorithm: 1, undo: 0), null],
      );

      expect(analysis.splits, [
        const BlockSplit(setup: 1, algorithm: 1, undo: 0),
        null,
      ]);
    });

    test('la lista delle divisioni non si può modificare', () {
      final analysis = analysisWith(
        [_block(0, 3)],
        const [BlockSplit(setup: 1, algorithm: 1, undo: 1)],
      );

      expect(() => analysis.splits.add(null), throwsUnsupportedError);
    });

    test('le divisioni vanno una per tratto, con le mosse del tratto', () {
      final wrong = <(List<ExecutionSegment>, List<BlockSplit?>)>[
        // Una divisione di meno.
        (
          [_block(0, 2), _block(2, 3)],
          const [BlockSplit(setup: 0, algorithm: 2, undo: 0)],
        ),
        // Un tratto non riconosciuto con una divisione.
        ([_stretch(0, 3)], const [BlockSplit(setup: 0, algorithm: 3, undo: 0)]),
        // Una divisione con più mosse del blocco.
        ([_block(0, 3)], const [BlockSplit(setup: 1, algorithm: 3, undo: 0)]),
        // Una divisione con meno mosse del blocco.
        ([_block(0, 3)], const [BlockSplit(setup: 1, algorithm: 1, undo: 0)]),
      ];

      for (final (segments, splits) in wrong) {
        expect(
          () => analysisWith(segments, splits),
          throwsA(isA<AssertionError>()),
          reason: '$splits',
        );
      }
    });
  });
}
