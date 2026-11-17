import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/written_move.dart';

ErrorPoint _point({
  BlockKind? kind = BlockKind.edge,
  int firstMove = 10,
  int endMove = 20,
  int? letterIndex = 1,
  int? segmentIndex = 1,
  List<String> expected = const ['K'],
  List<String> observed = const ['F'],
}) => ErrorPoint(
  kind: kind,
  firstMove: firstMove,
  endMove: endMove,
  letterIndex: letterIndex,
  segmentIndex: segmentIndex,
  expected: expected,
  observed: observed,
);

PlusTwoEvidence _evidence({
  PlusTwoKind kind = PlusTwoKind.missingMove,
  int firstMove = 30,
  int endMove = 30,
}) => PlusTwoEvidence(
  kind: kind,
  firstMove: firstMove,
  endMove: endMove,
  correction: const Move(Face.up, Turn.clockwise),
  userCorrection: const FaceMove(Face.up, Turn.clockwise),
);

void main() {
  group('ErrorCause', () {
    test('ha le sette cause dei requisiti, nel loro ordine', () {
      expect(ErrorCause.values, [
        ErrorCause.memo,
        ErrorCause.forgottenPieces,
        ErrorCause.recall,
        ErrorCause.wrongSetup,
        ErrorCause.parityError,
        ErrorCause.setupExecution,
        ErrorCause.algorithmExecution,
      ]);
    });
  });

  group('ParityFault', () {
    test('ha i tre modi di sbagliare con la parità, nel loro ordine', () {
      expect(ParityFault.values, [
        ParityFault.forgotten,
        ParityFault.unneeded,
        ParityFault.misplaced,
      ]);
    });
  });

  group('ErrorPoint', () {
    test('conserva il tipo, le mosse e le lettere', () {
      final point = _point();

      expect(point.kind, BlockKind.edge);
      expect(point.firstMove, 10);
      expect(point.endMove, 20);
      expect(point.letterIndex, 1);
      expect(point.segmentIndex, 1);
      expect(point.expected, ['K']);
      expect(point.observed, ['F']);
    });

    test('le mosse sono la differenza tra la fine e il principio', () {
      expect(_point(firstMove: 10, endMove: 24).moveCount, 14);
      expect(_point(firstMove: 7, endMove: 7).moveCount, 0);
    });

    test('senza lettere né blocco i campi opzionali sono vuoti', () {
      final point = ErrorPoint(
        kind: BlockKind.parity,
        firstMove: 3,
        endMove: 3,
      );

      expect(point.letterIndex, isNull);
      expect(point.segmentIndex, isNull);
      expect(point.expected, isEmpty);
      expect(point.observed, isEmpty);
    });

    test('la parità senza blocco è dimenticata, con il blocco non serve', () {
      final forgotten = ErrorPoint(
        kind: BlockKind.parity,
        firstMove: 30,
        endMove: 30,
      );
      final unneeded = ErrorPoint(
        kind: BlockKind.parity,
        firstMove: 20,
        endMove: 30,
        segmentIndex: 2,
      );

      expect(forgotten.parityFault, ParityFault.forgotten);
      expect(unneeded.parityFault, ParityFault.unneeded);
    });

    test('la parità nel posto sbagliato ha il blocco e un errore dato', () {
      final misplaced = ErrorPoint(
        kind: BlockKind.parity,
        firstMove: 10,
        endMove: 20,
        segmentIndex: 1,
        parityFault: ParityFault.misplaced,
      );
      final unneeded = ErrorPoint(
        kind: BlockKind.parity,
        firstMove: 10,
        endMove: 20,
        segmentIndex: 1,
      );

      expect(misplaced.parityFault, ParityFault.misplaced);
      expect(unneeded.parityFault, ParityFault.unneeded);
      expect(misplaced, isNot(unneeded));
      expect(misplaced.hashCode, isNot(unneeded.hashCode));
      expect(misplaced.toString(), contains('misplaced'));
    });

    test('due punti di parità con lo stesso errore dato sono uguali', () {
      ErrorPoint point() => ErrorPoint(
        kind: BlockKind.parity,
        firstMove: 10,
        endMove: 20,
        segmentIndex: 1,
        parityFault: ParityFault.misplaced,
      );

      expect(point(), point());
      expect(point().hashCode, point().hashCode);
    });

    test("l'errore di parità si dà solo ai punti di parità", () {
      expect(
        () => ErrorPoint(
          kind: BlockKind.edge,
          firstMove: 0,
          endMove: 0,
          parityFault: ParityFault.misplaced,
        ),
        throwsA(isA<AssertionError>()),
      );
    });

    test('gli altri tipi di blocco non hanno un errore di parità', () {
      expect(_point(kind: BlockKind.edge).parityFault, isNull);
      expect(_point(kind: BlockKind.corner).parityFault, isNull);
      expect(
        _point(kind: BlockKind.edge, segmentIndex: null).parityFault,
        isNull,
      );
    });

    test('un tratto non assegnato non ha il tipo di blocco', () {
      final point = _point(
        kind: null,
        letterIndex: null,
        expected: const [],
        observed: const [],
      );

      expect(point.kind, isNull);
      expect(point.parityFault, isNull);
      expect(point.toString(), contains('no kind'));
    });

    test('un punto senza tipo è diverso da uno con il tipo', () {
      expect(_point(kind: null), _point(kind: null));
      expect(_point(kind: null).hashCode, _point(kind: null).hashCode);
      expect(_point(kind: null), isNot(_point()));
      expect(_point(kind: null), isNot(_point(kind: BlockKind.parity)));
    });

    test('le liste di lettere si copiano e non si possono modificare', () {
      final expected = ['K'];
      final point = _point(expected: expected);
      expected.add('L');

      expect(point.expected, ['K']);
      expect(() => point.expected.add('M'), throwsUnsupportedError);
      expect(() => point.observed.add('M'), throwsUnsupportedError);
    });

    test('le mosse fuori ordine non sono ammesse', () {
      expect(
        () => _point(firstMove: 10, endMove: 9),
        throwsA(isA<AssertionError>()),
      );
      expect(
        () => _point(firstMove: -1, endMove: 5),
        throwsA(isA<AssertionError>()),
      );
    });

    test('due punti uguali in ogni campo sono uguali', () {
      expect(_point(), _point());
      expect(_point().hashCode, _point().hashCode);
    });

    test('basta un campo diverso per non essere uguali', () {
      final others = [
        _point(kind: BlockKind.corner),
        _point(firstMove: 11),
        _point(endMove: 21),
        _point(letterIndex: 2),
        _point(segmentIndex: 2),
        _point(expected: const ['L']),
        _point(observed: const ['G']),
        _point(observed: const []),
      ];

      for (final other in others) {
        expect(other, isNot(_point()), reason: '$other');
      }
    });

    test('il testo dice tipo, mosse e lettere', () {
      expect(
        _point().toString(),
        'ErrorPoint(edge, moves 10..20, letter #1, expected [K], '
        'observed [F])',
      );
    });
  });

  group('ErrorHypothesis', () {
    test('conserva la causa e il punto', () {
      final hypothesis = ErrorHypothesis(ErrorCause.recall, _point());

      expect(hypothesis.cause, ErrorCause.recall);
      expect(hypothesis.point, _point());
    });

    test('due ipotesi con la stessa causa e lo stesso punto sono uguali', () {
      final hypothesis = ErrorHypothesis(ErrorCause.recall, _point());

      expect(hypothesis, ErrorHypothesis(ErrorCause.recall, _point()));
      expect(
        hypothesis.hashCode,
        ErrorHypothesis(ErrorCause.recall, _point()).hashCode,
      );
      expect(hypothesis, isNot(ErrorHypothesis(ErrorCause.memo, _point())));
      expect(
        hypothesis,
        isNot(ErrorHypothesis(ErrorCause.recall, _point(firstMove: 11))),
      );
    });
  });

  group('PlusTwoEvidence', () {
    test('conserva il tipo, le mosse e la correzione', () {
      final evidence = _evidence();

      expect(evidence.kind, PlusTwoKind.missingMove);
      expect(evidence.firstMove, 30);
      expect(evidence.endMove, 30);
      expect(evidence.correction, const Move(Face.up, Turn.clockwise));
      expect(evidence.userCorrection, const FaceMove(Face.up, Turn.clockwise));
    });

    test('due evidenze con gli stessi campi sono uguali', () {
      expect(_evidence(), _evidence());
      expect(_evidence().hashCode, _evidence().hashCode);
      expect(_evidence(), isNot(_evidence(kind: PlusTwoKind.extraMoves)));
      expect(_evidence(), isNot(_evidence(firstMove: 29)));
      expect(_evidence(), isNot(_evidence(endMove: 31)));
    });

    test('le mosse fuori ordine non sono ammesse', () {
      expect(
        () => _evidence(firstMove: 5, endMove: 4),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('SolveDiagnosis', () {
    final memo = ErrorHypothesis(ErrorCause.memo, _point());
    final recall = ErrorHypothesis(ErrorCause.recall, _point());
    final parity = ErrorHypothesis(
      ErrorCause.parityError,
      ErrorPoint(kind: BlockKind.parity, firstMove: 30, endMove: 30),
    );

    test('un successo non ha ipotesi né evidenza, ed è spiegato', () {
      final diagnosis = SolveDiagnosis(outcome: Outcome.success);

      expect(diagnosis.hypotheses, isEmpty);
      expect(diagnosis.plusTwo, isNull);
      expect(diagnosis.causes, isEmpty);
      expect(diagnosis.isExplained, isTrue);
    });

    test('un DNF senza ipotesi non è spiegato', () {
      final diagnosis = SolveDiagnosis(outcome: Outcome.dnf);

      expect(diagnosis.isExplained, isFalse);
    });

    test('un DNF con almeno un ipotesi è spiegato', () {
      final diagnosis = SolveDiagnosis(
        outcome: Outcome.dnf,
        hypotheses: [memo],
      );

      expect(diagnosis.isExplained, isTrue);
    });

    test('un +2 è spiegato se ha la sua evidenza', () {
      final explained = SolveDiagnosis(
        outcome: Outcome.plusTwo,
        plusTwo: _evidence(),
      );
      final unexplained = SolveDiagnosis(outcome: Outcome.plusTwo);

      expect(explained.isExplained, isTrue);
      expect(explained.plusTwo, _evidence());
      expect(unexplained.isExplained, isFalse);
    });

    test('le cause non si ripetono e seguono quello di ErrorCause', () {
      final diagnosis = SolveDiagnosis(
        outcome: Outcome.dnf,
        hypotheses: [parity, recall, memo, recall],
      );

      expect(diagnosis.causes, [
        ErrorCause.memo,
        ErrorCause.recall,
        ErrorCause.parityError,
      ]);
    });

    test('le ipotesi di una causa sono quelle con quella causa', () {
      final diagnosis = SolveDiagnosis(
        outcome: Outcome.dnf,
        hypotheses: [memo, recall, parity],
      );

      expect(diagnosis.hypothesesFor(ErrorCause.recall), [recall]);
      expect(diagnosis.hypothesesFor(ErrorCause.parityError), [parity]);
      expect(diagnosis.hypothesesFor(ErrorCause.wrongSetup), isEmpty);
    });

    test('le ipotesi si copiano e non si possono modificare', () {
      final hypotheses = [memo];
      final diagnosis = SolveDiagnosis(
        outcome: Outcome.dnf,
        hypotheses: hypotheses,
      );
      hypotheses.add(recall);

      expect(diagnosis.hypotheses, [memo]);
      expect(() => diagnosis.hypotheses.add(recall), throwsUnsupportedError);
    });
  });
}
