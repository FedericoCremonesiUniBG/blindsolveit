import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';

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
}
