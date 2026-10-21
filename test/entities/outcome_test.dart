import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/outcome.dart';

/// Legge le mosse in notazione separate da spazi, per esempio "R U R' U'".
/// Serve solo ai test: la lettura vera della notazione dell'utente è la
/// card #21.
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

/// Lo stato del cubo dopo le mosse [notation], partendo dal cubo risolto.
CubeState _after(String notation) {
  return CubeState.solved.applyAll(_moves(notation));
}

const _sexyMove = "R U R' U'";
const _tPerm = "R U R' U' R' F R2 U' R' U' R U R' F'";
const _scramble = "R U2 F' L D B2 U' R2 F L' D2 B";

/// Le 18 mosse di faccia: 6 facce per 3 giri.
final _faceMoves = [
  for (final face in Face.values)
    for (final turn in Turn.values) Move(face, turn),
];

/// L'esito atteso dopo due mosse di faccia dal cubo risolto: su facce diverse
/// il cubo è a due mosse dal risolto, sulla stessa faccia i quarti di giro si
/// sommano.
Outcome _expectedAfterTwo(Move a, Move b) {
  if (a.face != b.face) {
    return Outcome.dnf;
  }
  final quarters = (a.turn.quarters + b.turn.quarters) % 4;
  return quarters == 0 ? Outcome.success : Outcome.plusTwo;
}

void main() {
  group('Outcome.fromState', () {
    test('il cubo risolto è un successo', () {
      expect(Outcome.fromState(CubeState.solved), Outcome.success);
    });

    test('una sequenza che riporta al risolto è un successo', () {
      for (final notation in [
        "R R'",
        "R U U' R'",
        'R2 R2',
        "U D U' D'",
        List.filled(6, _sexyMove).join(' '),
        '$_tPerm $_tPerm',
      ]) {
        expect(
          Outcome.fromState(_after(notation)),
          Outcome.success,
          reason: notation,
        );
      }
    });

    test('ognuna delle 18 mosse di faccia dal risolto è un +2', () {
      for (final move in _faceMoves) {
        final state = CubeState.solved.apply(move);

        expect(Outcome.fromState(state), Outcome.plusTwo, reason: '$move');
      }
    });

    test('lo stato letto dal GAN i4 dopo R è un +2', () {
      final state = CubeState(
        cornerPermutation: [4, 1, 2, 0, 7, 5, 6, 3],
        cornerOrientation: [2, 0, 0, 1, 1, 0, 0, 2],
        edgePermutation: [8, 1, 2, 3, 11, 5, 6, 7, 4, 9, 10, 0],
        edgeOrientation: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      );

      expect(Outcome.fromState(state), Outcome.plusTwo);
    });

    test('una sequenza che si riduce a una mossa di faccia è un +2', () {
      for (final notation in ['R R', "R U U'", 'R2 R', "U R R'", "R L L'"]) {
        expect(
          Outcome.fromState(_after(notation)),
          Outcome.plusTwo,
          reason: notation,
        );
      }
    });

    test(
      'dopo due mosse di faccia: DNF su facce diverse, somma sulla stessa',
      () {
        for (final a in _faceMoves) {
          for (final b in _faceMoves) {
            final state = CubeState.solved.apply(a).apply(b);

            expect(
              Outcome.fromState(state),
              _expectedAfterTwo(a, b),
              reason: '$a $b',
            );
          }
        }
      },
    );

    test('una mossa dello strato centrale è un DNF', () {
      for (final notation in [
        "R L'",
        "R' L",
        "U D'",
        "U' D",
        "F' B",
        "F B'",
        'R2 L2',
        'U2 D2',
        'F2 B2',
      ]) {
        expect(
          Outcome.fromState(_after(notation)),
          Outcome.dnf,
          reason: notation,
        );
      }
    });

    test("lo stato letto dal GAN i4 dopo R U R' U' è un DNF", () {
      final state = CubeState(
        cornerPermutation: [4, 1, 3, 2, 0, 5, 6, 7],
        cornerOrientation: [2, 0, 0, 2, 2, 0, 0, 0],
        edgePermutation: [8, 1, 2, 0, 4, 5, 6, 7, 3, 9, 10, 11],
        edgeOrientation: [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
      );

      expect(Outcome.fromState(state), Outcome.dnf);
    });

    test('sequenze lontane dal risolto sono un DNF', () {
      for (final notation in ['R U', "R U R'", _tPerm, _scramble]) {
        expect(
          Outcome.fromState(_after(notation)),
          Outcome.dnf,
          reason: notation,
        );
      }
    });
  });
}
