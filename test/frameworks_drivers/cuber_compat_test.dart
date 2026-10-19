import 'package:cuber/cuber.dart' show Algorithm, Cube;
import 'package:flutter_test/flutter_test.dart';

/// Stati letti dal GAN i4 di Federico (notazione di Kociemba) nelle prove
/// delle card #14 e #15, con le mosse che li hanno prodotti dal cubo risolto.
const _realStates = <String, String>{
  'R': 'UUFUUFUUFRRRRRRRRRFFDFFDFFDDDBDDBDDBLLLLLLLLLUBBUBBUBB',
  'U': 'UUUUUUUUUBBBRRRRRRRRRFFFFFFDDDDDDDDDFFFLLLLLLLLLBBBBBB',
  'F': 'UUUUUULLLURRURRURRFFFFFFFFFRRRDDDDDDLLDLLDLLDBBBBBBBBB',
  'D': 'UUUUUUUUURRRRRRFFFFFFFFFLLLDDDDDDDDDLLLLLLBBBBBBBBBRRR',
  'B': 'RRRUUUUUURRDRRDRRDFFFFFFFFFDDDDDDLLLULLULLULLBBBBBBBBB',
  "R U R' U'": 'UULUUFUUFRRUBRRURRFFDFFUFFFDDRDDDDDDBLLLLLLLLBRRBBBBBB',
};

void main() {
  group('cuber con Dart e Flutter attuali', () {
    test('gli stati del GAN i4 coincidono con quelli calcolati da cuber', () {
      _realStates.forEach((moves, state) {
        final cube = Algorithm.parse(moves).apply(Cube.solved);

        expect(cube.definition, state, reason: moves);
      });
    });

    test('Cube.from legge lo stato del GAN i4 e lo riconosce valido', () {
      final state = _realStates["R U R' U'"]!;

      final cube = Cube.from(state);

      expect(cube.isOk, isTrue);
      expect(cube.isSolved, isFalse);
      expect(cube.definition, state);
    });

    test("risolve lo stato del GAN i4 dopo R U R' U'", () {
      final cube = Cube.from(_realStates["R U R' U'"]!);

      final solution = cube.solve();

      expect(solution, isNotNull);
      expect(solution!.length, lessThanOrEqualTo(25));
      expect(solution.algorithm.apply(cube).isSolved, isTrue);
    });

    test('trova la soluzione nota di uno stato mescolato', () {
      final cube = Cube.from(
        'BBURUDBFUFFFRRFUUFLULUFUDLRRDBBDBDBLUDDFLLRRBRLLLBRDDF',
      );

      expect(
        cube.solve()?.toString(),
        "B U' L' D' R' D' L2 D' L F' L' D F2 R2 U R2 B2 U2 L2 F2 D'",
      );
    });

    test('risolve un cubo mescolato a caso', () {
      final cube = Cube.scrambled();

      final solution = cube.solve();

      expect(cube.isOk, isTrue);
      expect(solution, isNotNull);
      expect(solution!.algorithm.apply(cube).isSolved, isTrue);
    });
  });
}
