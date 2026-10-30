import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

const _r = Move(Face.right, Turn.clockwise);
const _u = Move(Face.up, Turn.clockwise);

/// I colori delle nove caselle di [face], come lettere.
String _letters(FlatNet net, Face face) =>
    net.colorsOf(face).map((color) => color.letter).join();

void main() {
  group('colorsOf', () {
    test('il cubo risolto ha ogni faccia di un solo colore', () {
      final net = FlatNet.fromState(CubeState.solved);

      for (final face in Face.values) {
        expect(net.colorsOf(face), List.filled(9, face));
      }
    });

    test('dopo R cambiano le caselle vicine alla faccia R', () {
      final net = FlatNet.fromState(CubeState.solved.apply(_r));

      expect(_letters(net, Face.up), 'UUFUUFUUF');
      expect(_letters(net, Face.right), 'RRRRRRRRR');
      expect(_letters(net, Face.front), 'FFDFFDFFD');
      expect(_letters(net, Face.down), 'DDBDDBDDB');
      expect(_letters(net, Face.left), 'LLLLLLLLL');
      expect(_letters(net, Face.back), 'UBBUBBUBB');
    });

    test('dopo R U ogni faccia è in ordine di lettura', () {
      final net = FlatNet.fromState(CubeState.solved.applyAll([_r, _u]));

      expect(_letters(net, Face.up), 'UUUUUUFFF');
      expect(_letters(net, Face.right), 'UBBRRRRRR');
      expect(_letters(net, Face.front), 'RRRFFDFFD');
      expect(_letters(net, Face.down), 'DDBDDBDDB');
      expect(_letters(net, Face.left), 'FFDLLLLLL');
      expect(_letters(net, Face.back), 'LLLUBBUBB');
    });

    test('ogni faccia ha nove caselle e il centro del suo colore', () {
      final state = CubeState.solved.applyAll(const [
        _r,
        _u,
        Move(Face.front, Turn.counterclockwise),
        Move(Face.down, Turn.half),
        Move(Face.left, Turn.clockwise),
      ]);
      final net = FlatNet.fromState(state);

      for (final face in Face.values) {
        expect(net.colorsOf(face), hasLength(9));
        expect(net.colorsOf(face)[4], face);
      }
    });
  });

  group('uguaglianza', () {
    test('due sviluppi dello stesso stato sono uguali', () {
      final net = FlatNet.fromState(CubeState.solved.apply(_r));
      final sameNet = FlatNet.fromState(CubeState.solved.apply(_r));

      expect(net, sameNet);
      expect(net.hashCode, sameNet.hashCode);
    });

    test('due sviluppi di stati diversi sono diversi', () {
      expect(
        FlatNet.fromState(CubeState.solved.apply(_r)),
        isNot(FlatNet.fromState(CubeState.solved)),
      );
    });
  });
}
