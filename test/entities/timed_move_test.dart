import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/timed_move.dart';

const _r = Move(Face.right, Turn.clockwise);
const _u = Move(Face.up, Turn.clockwise);

/// Una mossa con il suo istante. Creata a tempo di esecuzione, così il
/// confronto tra due mosse non dipende dalle costanti condivise.
TimedMove _timed(Move move, int timestamp) => TimedMove(move, timestamp);

void main() {
  group('TimedMove', () {
    test('conserva la mossa e il suo istante', () {
      final timed = _timed(_r, 1200);

      expect(timed.move, _r);
      expect(timed.timestamp, 1200);
    });

    test('due mosse uguali nello stesso istante sono uguali', () {
      expect(_timed(_r, 1200), _timed(_r, 1200));
      expect(_timed(_r, 1200).hashCode, _timed(_r, 1200).hashCode);
    });

    test("cambiando la mossa o l'istante le mosse sono diverse", () {
      expect(_timed(_r, 1200), isNot(_timed(_u, 1200)));
      expect(_timed(_r, 1200), isNot(_timed(_r, 1300)));
    });
  });
}
