import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/use_cases/block_segmenter.dart';
import 'package:blindsolveit/use_cases/block_splitter.dart';

import '../fixtures/move_text.dart';

/// Un modello di blocco con le mosse scritte in [moves], le prime [setup] di
/// setup e le ultime [undo] di annullamento del setup.
BlockPattern _pattern(String moves, {int setup = 0, int undo = 0}) =>
    BlockPattern(
      kind: BlockKind.edge,
      letter: 'T',
      moves: readMoves(moves),
      setupLength: setup,
      undoLength: undo,
    );

/// Un blocco con un setup di una mossa e il suo annullamento: `F` e `F'`
/// attorno a una sexy move.
const _model = "F R U R' U' F'";

void main() {
  const splitter = BlockSplitter();

  /// Le parti di [observed] riconosciute come il blocco [pattern], che di
  /// solito è [_model] con setup e annullamento di una mossa.
  BlockSplit split(
    String observed, {
    String pattern = _model,
    int setup = 1,
    int undo = 1,
  }) => splitter.split(
    _pattern(pattern, setup: setup, undo: undo),
    readMoves(observed),
  );

  group('BlockPattern: parti', () {
    test('senza setup né annullamento tutte le mosse sono algoritmo', () {
      final pattern = _pattern(_model);

      expect(pattern.setupLength, 0);
      expect(pattern.undoLength, 0);
      expect(pattern.algorithmLength, 6);
    });

    test("l'algoritmo è quello che resta tra il setup e l'annullamento", () {
      final pattern = _pattern(_model, setup: 1, undo: 1);

      expect(pattern.setupLength, 1);
      expect(pattern.undoLength, 1);
      expect(pattern.algorithmLength, 4);
    });

    test('setup e annullamento non hanno un numero negativo di mosse', () {
      expect(() => _pattern(_model, setup: -1), throwsA(isA<AssertionError>()));
      expect(() => _pattern(_model, undo: -1), throwsA(isA<AssertionError>()));
    });
  });

  group('BlockSplitter: mosse come nel modello', () {
    test('le mosse del modello si dividono come il modello', () {
      expect(split(_model), const BlockSplit(setup: 1, algorithm: 4, undo: 1));
    });

    test('senza setup né annullamento tutto è algoritmo', () {
      expect(
        split("R U R' U'", pattern: "R U R' U'", setup: 0, undo: 0),
        const BlockSplit(setup: 0, algorithm: 4, undo: 0),
      );
    });

    test('un setup e un annullamento di più mosse', () {
      expect(
        split(
          "D L F R U R' U' F' L' D'",
          pattern: "D L F R U R' U' F' L' D'",
          setup: 3,
          undo: 3,
        ),
        const BlockSplit(setup: 3, algorithm: 4, undo: 3),
      );
    });

    test('senza mosse osservate le parti sono vuote', () {
      expect(split(''), const BlockSplit(setup: 0, algorithm: 0, undo: 0));
    });

    test('con un modello vuoto tutte le mosse sono algoritmo', () {
      expect(
        split('R U F', pattern: ''),
        const BlockSplit(setup: 0, algorithm: 3, undo: 0),
      );
    });
  });

  group('BlockSplitter: mosse annullate sul confine', () {
    test('senza la prima mossa il setup ne ha una in meno', () {
      expect(
        split("R U R' U' F'"),
        const BlockSplit(setup: 0, algorithm: 4, undo: 1),
      );
    });

    test("senza l'ultima mossa l'annullamento ne ha una in meno", () {
      expect(
        split("F R U R' U'"),
        const BlockSplit(setup: 1, algorithm: 4, undo: 0),
      );
    });

    test("senza la prima e senza l'ultima mossa restano solo le altre", () {
      expect(
        split("R U R' U'"),
        const BlockSplit(setup: 0, algorithm: 4, undo: 0),
      );
    });

    test('un setup di tre mosse può perderne due', () {
      expect(
        split(
          "F R U R' U' F' L' D'",
          pattern: "D L F R U R' U' F' L' D'",
          setup: 3,
          undo: 3,
        ),
        const BlockSplit(setup: 1, algorithm: 4, undo: 3),
      );
    });
  });

  group('BlockSplitter: mosse in più o sbagliate', () {
    test("una mossa in più nell'algoritmo è dell'algoritmo", () {
      expect(
        split("F R U D R' U' F'"),
        const BlockSplit(setup: 1, algorithm: 5, undo: 1),
      );
    });

    test('una mossa in più prima del setup è del setup', () {
      expect(
        split("B F R U R' U' F'"),
        const BlockSplit(setup: 2, algorithm: 4, undo: 1),
      );
    });

    test('una mossa in più dopo il setup è del setup', () {
      expect(
        split("F B R U R' U' F'"),
        const BlockSplit(setup: 2, algorithm: 4, undo: 1),
      );
    });

    test("una mossa in più dopo l'annullamento è dell'annullamento", () {
      expect(
        split("F R U R' U' F' B"),
        const BlockSplit(setup: 1, algorithm: 4, undo: 2),
      );
    });

    test('una mossa sbagliata ha la parte della mossa che sostituisce', () {
      expect(
        split("F R U R U' F'"),
        const BlockSplit(setup: 1, algorithm: 4, undo: 1),
      );
    });
  });

  group('BlockSplitter: mezzi giri', () {
    const half = "F R2 F'";

    test('un mezzo giro del modello arriva come due quarti orari', () {
      expect(
        split("F R R F'", pattern: half),
        const BlockSplit(setup: 1, algorithm: 2, undo: 1),
      );
    });

    test('un mezzo giro del modello arriva come due quarti antiorari', () {
      expect(
        split("F R' R' F'", pattern: half),
        const BlockSplit(setup: 1, algorithm: 2, undo: 1),
      );
    });

    test('un mezzo giro con un solo quarto ha una mossa in meno', () {
      expect(
        split("F R F'", pattern: half),
        const BlockSplit(setup: 1, algorithm: 1, undo: 1),
      );
    });

    test('un setup e un annullamento fatti di mezzi giri', () {
      expect(
        split(
          "F F R U R' U' F F",
          pattern: "F2 R U R' U' F2",
          setup: 1,
          undo: 1,
        ),
        const BlockSplit(setup: 2, algorithm: 4, undo: 2),
      );
    });

    test("i quarti di un'altra faccia prendono la parte del mezzo giro", () {
      expect(
        split("F U U F'", pattern: half),
        const BlockSplit(setup: 1, algorithm: 2, undo: 1),
      );
    });
  });

  group('BlockSplitter: somma delle parti', () {
    test('è sempre il numero delle mosse osservate', () {
      final observed = [
        'U D',
        "F R U R' U' F' F R U R' U' F' B B",
        'L',
        "F R U R' U'",
        "R U R' U' F' L2",
        'B B B B B B B B B B',
      ];

      for (final moves in observed) {
        expect(split(moves).total, readMoves(moves).length, reason: moves);
      }
    });
  });
}
