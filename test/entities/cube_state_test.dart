import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';

const _corners = [0, 1, 2, 3, 4, 5, 6, 7];
const _noTwist = [0, 0, 0, 0, 0, 0, 0, 0];
const _edges = [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11];
const _noFlip = [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0];

/// Uno stato con i pezzi del cubo risolto, a parte le liste indicate.
CubeState _state({
  List<int> cornerPermutation = _corners,
  List<int> cornerOrientation = _noTwist,
  List<int> edgePermutation = _edges,
  List<int> edgeOrientation = _noFlip,
}) {
  return CubeState(
    cornerPermutation: cornerPermutation,
    cornerOrientation: cornerOrientation,
    edgePermutation: edgePermutation,
    edgeOrientation: edgeOrientation,
  );
}

/// Lo stato con le quattro liste indicate.
CubeState _pieces(List<int> cp, List<int> co, List<int> ep, List<int> eo) {
  return CubeState(
    cornerPermutation: cp,
    cornerOrientation: co,
    edgePermutation: ep,
    edgeOrientation: eo,
  );
}

/// Legge le mosse in notazione separate da spazi, per esempio "R U R' U'".
List<Move> _moves(String notation) {
  return [for (final token in notation.split(' ')) _move(token)];
}

Move _move(String token) {
  final face = Face.values.firstWhere((face) => face.letter == token[0]);
  final turn = switch (token.substring(1)) {
    '' => Turn.clockwise,
    '2' => Turn.half,
    "'" => Turn.counterclockwise,
    _ => throw ArgumentError('Mossa non valida: $token'),
  };
  return Move(face, turn);
}

/// La sequenza che annulla [moves]: le inverse, in ordine opposto.
List<Move> _inverseOf(List<Move> moves) {
  return [for (final move in moves.reversed) move.inverse];
}

const _sexyMove = "R U R' U'";
const _tPerm = "R U R' U' R' F R2 U' R' U' R U R' F'";
const _scramble = "R U2 F' L D B2 U' R2 F L' D2 B";

/// Stato dopo una sola mossa oraria dal cubo risolto. Quelli di U, R, F, D e B
/// sono stati letti dal GAN i4 (card #14 e #15). Quello di L viene dal modello
/// a livello di sticker, perché la prova sul cubo non comprendeva L.
final _afterOneMove = <String, CubeState>{
  'U': _pieces(
    [3, 0, 1, 2, 4, 5, 6, 7],
    _noTwist,
    [3, 0, 1, 2, 4, 5, 6, 7, 8, 9, 10, 11],
    _noFlip,
  ),
  'R': _pieces([4, 1, 2, 0, 7, 5, 6, 3], [2, 0, 0, 1, 1, 0, 0, 2], [
    8,
    1,
    2,
    3,
    11,
    5,
    6,
    7,
    4,
    9,
    10,
    0,
  ], _noFlip),
  'F': _pieces(
    [1, 5, 2, 3, 0, 4, 6, 7],
    [1, 2, 0, 0, 2, 1, 0, 0],
    [0, 9, 2, 3, 4, 8, 6, 7, 1, 5, 10, 11],
    [0, 1, 0, 0, 0, 1, 0, 0, 1, 1, 0, 0],
  ),
  'D': _pieces(
    [0, 1, 2, 3, 5, 6, 7, 4],
    _noTwist,
    [0, 1, 2, 3, 5, 6, 7, 4, 8, 9, 10, 11],
    _noFlip,
  ),
  'L': _pieces([0, 2, 6, 3, 4, 1, 5, 7], [0, 1, 2, 0, 0, 2, 1, 0], [
    0,
    1,
    10,
    3,
    4,
    5,
    9,
    7,
    8,
    2,
    6,
    11,
  ], _noFlip),
  'B': _pieces(
    [0, 1, 3, 7, 4, 5, 2, 6],
    [0, 0, 1, 2, 0, 0, 2, 1],
    [0, 1, 2, 11, 4, 5, 6, 10, 8, 9, 3, 7],
    [0, 0, 0, 1, 0, 0, 0, 1, 0, 0, 1, 1],
  ),
};

/// Stato dopo lo scramble di prova, dal modello a livello di sticker.
final _afterScramble = _pieces(
  [5, 7, 2, 1, 3, 4, 0, 6],
  [0, 1, 2, 1, 0, 0, 0, 2],
  [9, 8, 3, 5, 0, 1, 4, 11, 10, 7, 2, 6],
  [1, 1, 0, 0, 0, 0, 1, 1, 1, 0, 1, 0],
);

void main() {
  group('CubeState', () {
    test('il cubo risolto ha ogni pezzo al suo posto e senza rotazioni', () {
      expect(CubeState.solved.cornerPermutation, _corners);
      expect(CubeState.solved.cornerOrientation, _noTwist);
      expect(CubeState.solved.edgePermutation, _edges);
      expect(CubeState.solved.edgeOrientation, _noFlip);
    });

    test('il cubo risolto risulta risolto', () {
      expect(CubeState.solved.isSolved, isTrue);
    });

    test('uno stato costruito con i pezzi al loro posto è il cubo risolto', () {
      final state = _state();

      expect(state, CubeState.solved);
      expect(state.hashCode, CubeState.solved.hashCode);
      expect(state.isSolved, isTrue);
    });

    test('due angoli scambiati non sono il cubo risolto', () {
      final state = _state(cornerPermutation: [1, 0, 2, 3, 4, 5, 6, 7]);

      expect(state.isSolved, isFalse);
      expect(state, isNot(CubeState.solved));
    });

    test('due angoli girati non sono il cubo risolto', () {
      final state = _state(cornerOrientation: [1, 2, 0, 0, 0, 0, 0, 0]);

      expect(state.isSolved, isFalse);
    });

    test('due spigoli scambiati non sono il cubo risolto', () {
      final state = _state(
        edgePermutation: [1, 0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11],
      );

      expect(state.isSolved, isFalse);
    });

    test('due spigoli capovolti non sono il cubo risolto', () {
      final state = _state(
        edgeOrientation: [1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      );

      expect(state.isSolved, isFalse);
    });

    test('uno stato letto dal GAN i4 dopo R è ben formato e non risolto', () {
      // Stato della prova di #14, decodificato dalla stringa di Kociemba.
      final state = _state(
        cornerPermutation: [4, 1, 2, 0, 7, 5, 6, 3],
        cornerOrientation: [2, 0, 0, 1, 1, 0, 0, 2],
        edgePermutation: [8, 1, 2, 3, 11, 5, 6, 7, 4, 9, 10, 0],
      );

      expect(state.isSolved, isFalse);
    });

    group('rifiuta gli stati mal formati', () {
      test('con un numero sbagliato di angoli', () {
        expect(
          () => _state(cornerPermutation: [0, 1, 2, 3, 4, 5, 6]),
          throwsArgumentError,
        );
      });

      test('con un numero sbagliato di spigoli', () {
        expect(
          () => _state(edgePermutation: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]),
          throwsArgumentError,
        );
      });

      test('con un angolo ripetuto', () {
        expect(
          () => _state(cornerPermutation: [0, 0, 2, 3, 4, 5, 6, 7]),
          throwsArgumentError,
        );
      });

      test('con un angolo fuori da 0-7', () {
        expect(
          () => _state(cornerPermutation: [0, 1, 2, 3, 4, 5, 6, 8]),
          throwsArgumentError,
        );
      });

      test('con uno spigolo ripetuto', () {
        expect(
          () => _state(edgePermutation: [0, 0, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11]),
          throwsArgumentError,
        );
      });

      test('con un orientamento di angolo fuori da 0-2', () {
        expect(
          () => _state(cornerOrientation: [3, 0, 0, 0, 0, 0, 0, 0]),
          throwsArgumentError,
        );
      });

      test('con un orientamento di spigolo fuori da 0-1', () {
        expect(
          () => _state(edgeOrientation: [2, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
          throwsArgumentError,
        );
      });

      test('con un solo angolo girato', () {
        expect(
          () => _state(cornerOrientation: [1, 0, 0, 0, 0, 0, 0, 0]),
          throwsArgumentError,
        );
      });

      test('con un solo spigolo capovolto', () {
        expect(
          () => _state(edgeOrientation: [1, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0]),
          throwsArgumentError,
        );
      });
    });

    test('non cambia se si modifica la lista usata per crearlo', () {
      final corners = [0, 1, 2, 3, 4, 5, 6, 7];
      final state = _state(cornerPermutation: corners);

      corners[0] = 5;

      expect(state.cornerPermutation, _corners);
    });

    test('le liste dello stato non si possono modificare', () {
      final state = _state();

      expect(() => state.cornerPermutation[0] = 5, throwsUnsupportedError);
      expect(
        () => CubeState.solved.edgeOrientation[0] = 1,
        throwsUnsupportedError,
      );
    });

    test('toString elenca le quattro liste', () {
      expect(
        CubeState.solved.toString(),
        'CubeState(cornerPermutation: [0, 1, 2, 3, 4, 5, 6, 7], '
        'cornerOrientation: [0, 0, 0, 0, 0, 0, 0, 0], '
        'edgePermutation: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10, 11], '
        'edgeOrientation: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0])',
      );
    });
  });

  group('mosse', () {
    test('ogni mossa oraria dal cubo risolto dà lo stato letto dal cubo', () {
      _afterOneMove.forEach((notation, expected) {
        final state = CubeState.solved.applyAll(_moves(notation));

        expect(state, expected, reason: notation);
      });
    });

    test("R U R' U' dà lo stato letto dal GAN i4", () {
      final state = CubeState.solved.applyAll(_moves(_sexyMove));

      expect(
        state,
        _pieces([4, 1, 3, 2, 0, 5, 6, 7], [2, 0, 0, 2, 2, 0, 0, 0], [
          8,
          1,
          2,
          0,
          4,
          5,
          6,
          7,
          3,
          9,
          10,
          11,
        ], _noFlip),
      );
    });

    test("R', R2 e F2 danno gli stati calcolati dal modello", () {
      expect(
        CubeState.solved.applyAll(_moves("R'")),
        _pieces([3, 1, 2, 7, 0, 5, 6, 4], [2, 0, 0, 1, 1, 0, 0, 2], [
          11,
          1,
          2,
          3,
          8,
          5,
          6,
          7,
          0,
          9,
          10,
          4,
        ], _noFlip),
      );
      expect(
        CubeState.solved.applyAll(_moves('R2')),
        _pieces(
          [7, 1, 2, 4, 3, 5, 6, 0],
          _noTwist,
          [4, 1, 2, 3, 0, 5, 6, 7, 11, 9, 10, 8],
          _noFlip,
        ),
      );
      expect(
        CubeState.solved.applyAll(_moves('F2')),
        _pieces(
          [5, 4, 2, 3, 1, 0, 6, 7],
          _noTwist,
          [0, 5, 2, 3, 4, 1, 6, 7, 9, 8, 10, 11],
          _noFlip,
        ),
      );
    });

    test(
      'quattro quarti di giro della stessa faccia non cambiano lo stato',
      () {
        for (final face in Face.values) {
          final fourTurns = List.filled(4, Move(face, Turn.clockwise));

          expect(
            CubeState.solved.applyAll(fourTurns),
            CubeState.solved,
            reason: face.letter,
          );
          expect(
            _afterScramble.applyAll(fourTurns),
            _afterScramble,
            reason: face.letter,
          );
        }
      },
    );

    test(
      'una mossa seguita dalla sua inversa riporta allo stato di partenza',
      () {
        for (final face in Face.values) {
          for (final turn in Turn.values) {
            final move = Move(face, turn);

            expect(
              _afterScramble.apply(move).apply(move.inverse),
              _afterScramble,
              reason: '$move',
            );
          }
        }
      },
    );

    test("il mezzo giro è due quarti di giro e l'antiorario è tre", () {
      for (final face in Face.values) {
        final quarter = Move(face, Turn.clockwise);

        expect(
          _afterScramble.apply(Move(face, Turn.half)),
          _afterScramble.applyAll([quarter, quarter]),
          reason: face.letter,
        );
        expect(
          _afterScramble.apply(Move(face, Turn.counterclockwise)),
          _afterScramble.applyAll([quarter, quarter, quarter]),
          reason: face.letter,
        );
      }
    });

    test("R U R' U' ripetuto sei volte riporta al risolto, non prima", () {
      for (var times = 1; times <= 6; times++) {
        final moves = _moves(List.filled(times, _sexyMove).join(' '));

        expect(
          CubeState.solved.applyAll(moves).isSolved,
          times == 6,
          reason: '$times volte',
        );
      }
    });

    test('la T-perm scambia solo due angoli e due spigoli', () {
      expect(
        CubeState.solved.applyAll(_moves(_tPerm)),
        _pieces(
          [3, 1, 2, 0, 4, 5, 6, 7],
          _noTwist,
          [2, 1, 0, 3, 4, 5, 6, 7, 8, 9, 10, 11],
          _noFlip,
        ),
      );
    });

    test('due T-perm di fila riportano al risolto', () {
      final moves = _moves('$_tPerm $_tPerm');

      expect(CubeState.solved.applyAll(moves).isSolved, isTrue);
    });

    test('lo scramble di prova dà lo stato calcolato dal modello', () {
      expect(CubeState.solved.applyAll(_moves(_scramble)), _afterScramble);
    });

    test('una sequenza seguita dalla sua inversa riporta al risolto', () {
      final scramble = _moves(_scramble);

      final state = CubeState.solved.applyAll([
        ...scramble,
        ..._inverseOf(scramble),
      ]);

      expect(state.isSolved, isTrue);
    });

    test('senza mosse lo stato resta quello di partenza', () {
      expect(_afterScramble.applyAll(const []), _afterScramble);
    });
  });
}
