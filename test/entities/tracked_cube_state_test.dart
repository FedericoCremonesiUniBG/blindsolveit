import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';

/// Lo stato del cubo dopo un quarto di giro orario di R.
CubeState _afterR() {
  return CubeState.solved.apply(const Move(Face.right, Turn.clockwise));
}

void main() {
  group('UnknownCubeState', () {
    test('non è mai risolto', () {
      expect(const UnknownCubeState().isSolved, isFalse);
    });
  });

  group('KnownCubeState', () {
    test('conserva lo stato del cubo', () {
      expect(KnownCubeState(_afterR()).state, _afterR());
    });

    test('è risolto solo se il cubo è risolto', () {
      expect(const KnownCubeState(CubeState.solved).isSolved, isTrue);
      expect(KnownCubeState(_afterR()).isSolved, isFalse);
    });

    test('due stati noti con lo stesso stato del cubo sono uguali', () {
      final a = KnownCubeState(_afterR());
      final b = KnownCubeState(_afterR());

      expect(a, b);
      expect(a.hashCode, b.hashCode);
    });

    test('stati noti con stati del cubo diversi sono diversi', () {
      expect(
        KnownCubeState(_afterR()),
        isNot(const KnownCubeState(CubeState.solved)),
      );
    });

    test('uno stato noto è diverso da uno sconosciuto', () {
      const known = KnownCubeState(CubeState.solved);
      const unknown = UnknownCubeState();

      expect(known, isNot(unknown));
      expect(unknown, isNot(known));
    });
  });
}
