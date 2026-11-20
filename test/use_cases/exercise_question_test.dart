import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

import '../fixtures/setup_moves_data_of.dart';

SetupAlgorithm _parse(String notation) => SetupAlgorithm.parse(notation);

ExerciseSequence _swap(String setup, String algorithm) =>
    ExerciseSequence.withSetup(_parse(setup), _parse(algorithm));

void main() {
  group('ExerciseSequence: le parti', () {
    test("l'annullamento è l'inversa del setup", () {
      final sequence = _swap("Lw2 D' L2", 'R U');

      expect(sequence.setup, _parse("Lw2 D' L2"));
      expect(sequence.algorithm, _parse('R U'));
      expect(sequence.undo, _parse('L2 D Lw2'));
    });

    test('la forma scritta è setup, algoritmo e annullamento di fila', () {
      final sequence = _swap("Lw2 D' L2", 'R U');

      expect(sequence.written.toString(), "Lw2 D' L2 R U L2 D Lw2");
    });

    test("le parti sono tre, nell'ordine in cui si eseguono", () {
      final sequence = _swap("L'", 'R U');

      expect(sequence.parts, [
        (BlockPart.setup, _parse("L'")),
        (BlockPart.algorithm, _parse('R U')),
        (BlockPart.undo, _parse('L')),
      ]);
    });

    test("un setup vuoto lascia la sola parte dell'algoritmo", () {
      final sequence = _swap('', 'R U');

      expect(sequence.undo.isEmpty, isTrue);
      expect(sequence.parts, [(BlockPart.algorithm, _parse('R U'))]);
    });

    test('un algoritmo da solo non ha setup né annullamento', () {
      final sequence = ExerciseSequence.algorithmOnly(_parse('R U'));

      expect(sequence.setup.isEmpty, isTrue);
      expect(sequence.undo.isEmpty, isTrue);
      expect(sequence.written, _parse('R U'));
      expect(sequence.parts, [(BlockPart.algorithm, _parse('R U'))]);
    });
  });

  group('ExerciseSequence: la convenzione', () {
    test("con sole mosse di faccia non usa un'altra convenzione", () {
      expect(_swap("L'", 'R U').usesOtherConvention, isFalse);
    });

    test("una wide è un'altra convenzione", () {
      expect(_swap("Lw2 D' L2", 'R U').usesOtherConvention, isTrue);
    });

    test("una rotazione è un'altra convenzione", () {
      final sequence = ExerciseSequence.algorithmOnly(_parse("x R U x'"));

      expect(sequence.usesOtherConvention, isTrue);
    });

    test("uno strato centrale è un'altra convenzione", () {
      expect(_swap('M', 'R U').usesOtherConvention, isTrue);
    });

    test("basta una mossa fuori convenzione nell'algoritmo", () {
      final sequence = ExerciseSequence.algorithmOnly(_parse('R U Rw'));

      expect(sequence.usesOtherConvention, isTrue);
    });
  });

  group('ExerciseSequence: la conversione nella forma del cubo', () {
    test('si converte tutta in una volta', () {
      final sequence = _swap("Lw2 D' L2", 'R U');

      final whole = _parse("Lw2 D' L2 R U L2 D Lw2").toMoveSequence();

      expect(
        sequence.moveSequence(Orientation.standard).cubeMoves,
        whole.cubeMoves,
      );
    });

    test('segue come si tiene il cubo', () {
      final sequence = _swap("L'", 'R U');
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );

      final whole = _parse("L' R U L").toMoveSequence(start: yellowTop);

      expect(sequence.moveSequence(yellowTop).cubeMoves, whole.cubeMoves);
    });
  });

  group('ExerciseSequence: il modello per dividere le mosse', () {
    test('le lunghezze contano le mosse del cubo e non quelle scritte', () {
      final sequence = _swap("Lw2 D' L2", 'R U');

      final pattern = sequence.pattern(BlockKind.edge, Orientation.standard);

      expect(pattern.kind, BlockKind.edge);
      expect(pattern.setupLength, 3);
      expect(pattern.undoLength, 3);
      expect(pattern.moves, hasLength(8));
      expect(pattern.algorithmLength, 2);
    });

    test('una rotazione non conta nessuna mossa del cubo', () {
      final sequence = _swap('y R', 'U');

      final pattern = sequence.pattern(BlockKind.corner, Orientation.standard);

      expect(pattern.setupLength, 1);
      expect(pattern.undoLength, 1);
      expect(pattern.moves, hasLength(3));
    });

    test('uno strato centrale conta due mosse del cubo', () {
      final sequence = _swap('M', 'U');

      final pattern = sequence.pattern(BlockKind.edge, Orientation.standard);

      expect(pattern.setupLength, 2);
      expect(pattern.undoLength, 2);
    });

    test('un algoritmo da solo non ha setup né annullamento', () {
      final sequence = ExerciseSequence.algorithmOnly(_parse('R U'));

      final pattern = sequence.pattern(BlockKind.parity, Orientation.standard);

      expect(pattern.kind, BlockKind.parity);
      expect(pattern.setupLength, 0);
      expect(pattern.undoLength, 0);
      expect(pattern.moves, hasLength(2));
    });
  });

  group('ExerciseQuestion: gli spigoli', () {
    final questions = ExerciseQuestion.of(
      defaultSetupMovesData,
      ExerciseCategory.edges,
    );

    ExerciseQuestion of(String letter) => questions.singleWhere(
      (question) => question.entry == SetupMovesEntry.edgeSetup(letter),
    );

    test('una domanda per lettera con setup, in ordine alfabetico', () {
      expect([
        for (final question in questions) question.entry.letter,
      ], defaultEdgeSetups.keys.toList());
    });

    test('le domande sono sugli spigoli', () {
      for (final question in questions) {
        expect(question.kind, BlockKind.edge);
        expect(question.entry.kind, SetupMovesKind.edgeSetup);
      }
    });

    test('le lettere dei buffer non fanno domanda', () {
      final letters = [for (final question in questions) question.entry.letter];

      expect(letters, isNot(contains('B')));
      expect(letters, isNot(contains('M')));
    });

    test('la lettera L ha lo scambio con setup, algoritmo e annullamento', () {
      final alternatives = of('L').alternatives;

      expect(alternatives, hasLength(1));
      expect(alternatives.single.parts, [
        (BlockPart.setup, _parse("L'")),
        (BlockPart.algorithm, _parse(defaultEdgeAlgorithm)),
        (BlockPart.undo, _parse('L')),
      ]);
    });

    test('la lettera D ha il solo algoritmo, perché il setup è vuoto', () {
      final alternatives = of('D').alternatives;

      expect(alternatives, hasLength(1));
      expect(alternatives.single.parts, [
        (BlockPart.algorithm, _parse(defaultEdgeAlgorithm)),
      ]);
    });

    test('la lettera A accetta la sequenza classica e le due Ja', () {
      final alternatives = of('A').alternatives;

      expect(alternatives, hasLength(3));
      expect(alternatives[0].setup, _parse("Lw2 D' L2"));
      expect(alternatives[0].algorithm, _parse(defaultEdgeAlgorithm));
      expect(alternatives[1].parts, [
        (BlockPart.algorithm, _parse(defaultEdgeShortcuts['A']![0])),
      ]);
      expect(alternatives[2].parts, [
        (BlockPart.algorithm, _parse(defaultEdgeShortcuts['A']![1])),
      ]);
    });

    test('la lettera C accetta la sequenza classica e la Jb', () {
      final alternatives = of('C').alternatives;

      expect(alternatives, hasLength(2));
      expect(alternatives[0].setup, _parse('Lw2 D L2'));
      expect(alternatives[1].algorithm, _parse(defaultEdgeShortcuts['C']![0]));
    });

    test('senza algoritmo restano le lettere con una scorciatoia', () {
      final data = setupMovesDataOf(
        edgeSetups: {'L': "L'"},
        edgeShortcuts: {
          'A': ['R U'],
        },
      );

      final only = ExerciseQuestion.of(data, ExerciseCategory.edges);

      expect(only, hasLength(1));
      expect(only.single.entry, const SetupMovesEntry.edgeSetup('A'));
      expect(only.single.alternatives, hasLength(1));
      expect(only.single.alternatives.single.written, _parse('R U'));
    });

    test("una scorciatoia senza mosse non è un'alternativa", () {
      final data = setupMovesDataOf(
        edgeSetups: {'A': "L'"},
        edgeShortcuts: {
          'A': ['', 'R U'],
        },
        edgeAlgorithm: 'F',
      );

      final only = ExerciseQuestion.of(data, ExerciseCategory.edges);

      expect(only.single.alternatives, hasLength(2));
    });

    test('senza nessuna mossa non ci sono domande', () {
      final data = setupMovesDataOf(edgeSetups: {'L': "L'"});

      expect(ExerciseQuestion.of(data, ExerciseCategory.edges), isEmpty);
    });
  });

  group('ExerciseQuestion: gli angoli', () {
    final questions = ExerciseQuestion.of(
      defaultSetupMovesData,
      ExerciseCategory.corners,
    );

    ExerciseQuestion of(String letter) => questions.singleWhere(
      (question) => question.entry == SetupMovesEntry.cornerSetup(letter),
    );

    test('una domanda per lettera con setup, in ordine alfabetico', () {
      expect([
        for (final question in questions) question.entry.letter,
      ], defaultCornerSetups.keys.toList());
    });

    test('le domande sono sugli angoli', () {
      for (final question in questions) {
        expect(question.kind, BlockKind.corner);
        expect(question.entry.kind, SetupMovesKind.cornerSetup);
      }
    });

    test('le lettere dei buffer non fanno domanda', () {
      final letters = [for (final question in questions) question.entry.letter];

      expect(letters, isNot(contains('A')));
      expect(letters, isNot(contains('E')));
      expect(letters, isNot(contains('R')));
    });

    test('la lettera G ha lo scambio con setup, algoritmo e annullamento', () {
      expect(of('G').alternatives.single.parts, [
        (BlockPart.setup, _parse("F'")),
        (BlockPart.algorithm, _parse(defaultCornerAlgorithm)),
        (BlockPart.undo, _parse('F')),
      ]);
    });

    test('la lettera V ha il solo algoritmo, perché il setup è vuoto', () {
      expect(of('V').alternatives.single.parts, [
        (BlockPart.algorithm, _parse(defaultCornerAlgorithm)),
      ]);
    });

    test('senza algoritmo degli angoli non ci sono domande', () {
      final data = setupMovesDataOf(cornerSetups: {'G': "F'"});

      expect(ExerciseQuestion.of(data, ExerciseCategory.corners), isEmpty);
    });
  });

  group('ExerciseQuestion: i soli algoritmi', () {
    final questions = ExerciseQuestion.of(
      defaultSetupMovesData,
      ExerciseCategory.algorithms,
    );

    test('sono tre: spigoli, angoli e parità', () {
      expect(
        [for (final question in questions) question.entry],
        [
          const SetupMovesEntry.edgeAlgorithm(),
          const SetupMovesEntry.cornerAlgorithm(),
          const SetupMovesEntry.parityAlgorithm(0),
        ],
      );
      expect(
        [for (final question in questions) question.kind],
        [BlockKind.edge, BlockKind.corner, BlockKind.parity],
      );
    });

    test('lo scambio degli spigoli e quello degli angoli hanno un modo', () {
      expect(questions[0].alternatives.single.parts, [
        (BlockPart.algorithm, _parse(defaultEdgeAlgorithm)),
      ]);
      expect(questions[1].alternatives.single.parts, [
        (BlockPart.algorithm, _parse(defaultCornerAlgorithm)),
      ]);
    });

    test('la parità accetta tutte le varianti in uso', () {
      final written = [
        for (final alternative in questions[2].alternatives)
          alternative.written,
      ];

      expect(written, [
        for (final notation in defaultParityAlgorithms) _parse(notation),
      ]);
    });

    test('un algoritmo senza mosse non fa domanda', () {
      final data = setupMovesDataOf(cornerAlgorithm: 'R U', parity: ['F']);

      final only = ExerciseQuestion.of(data, ExerciseCategory.algorithms);

      expect(
        [for (final question in only) question.entry],
        [
          const SetupMovesEntry.cornerAlgorithm(),
          const SetupMovesEntry.parityAlgorithm(0),
        ],
      );
    });

    test("una variante di parità senza mosse non è un'alternativa", () {
      final data = setupMovesDataOf(parity: ['', 'R U', '']);

      final only = ExerciseQuestion.of(data, ExerciseCategory.algorithms);

      expect(only.single.alternatives, hasLength(1));
      expect(only.single.alternatives.single.written, _parse('R U'));
    });

    test('con tutte le mosse vuote non ci sono domande', () {
      final data = setupMovesDataOf();

      expect(ExerciseQuestion.of(data, ExerciseCategory.algorithms), isEmpty);
    });

    test('le mosse sono quelle dei dati dati', () {
      final data = setupMovesDataOf(edgeAlgorithm: 'R U');

      final only = ExerciseQuestion.of(data, ExerciseCategory.algorithms);

      expect(only.single.alternatives.single.written, _parse('R U'));
    });
  });
}
