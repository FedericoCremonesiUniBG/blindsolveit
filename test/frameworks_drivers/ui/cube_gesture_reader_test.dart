import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/cube_gesture_reader.dart';

const _x = RotationMove(RotationAxis.x, Turn.clockwise);
const _xBack = RotationMove(RotationAxis.x, Turn.counterclockwise);
const _y = RotationMove(RotationAxis.y, Turn.clockwise);
const _yBack = RotationMove(RotationAxis.y, Turn.counterclockwise);
const _z = RotationMove(RotationAxis.z, Turn.clockwise);
const _zBack = RotationMove(RotationAxis.z, Turn.counterclockwise);

/// Il centro delle due dita, quando la prova le fa girare.
const _center = Offset(100, 100);

/// Dove sta un dito a [distance] dal centro, nella direzione [angle] (radianti,
/// positivi in senso orario sullo schermo, perché y cresce verso il basso).
Offset _arm(double angle, [double distance = 50]) =>
    Offset(math.cos(angle), math.sin(angle)) * distance;

/// Un lettore con un dito (numero 1) appoggiato in (100, 100).
CubeGestureReader _oneFinger({double swipe = 24}) {
  final reader = CubeGestureReader(swipeDistance: swipe);
  reader.down(1, const Offset(100, 100));
  return reader;
}

/// Un lettore con due dita appoggiate ai lati di [_center]: la prima a
/// sinistra (numero 1), la seconda a destra (numero 2), con la retta tra loro
/// a [start] radianti.
CubeGestureReader _twoFingers({double twist = 0.3, double start = 0}) {
  final reader = CubeGestureReader(twistAngle: twist);
  reader.down(1, _center - _arm(start));
  reader.down(2, _center + _arm(start));
  return reader;
}

/// Gira le due dita di [reader] fino a [angle] radianti dall'angolo [start],
/// muovendo prima un dito e poi l'altro: dà la prima rotazione che esce.
RotationMove? _twistTo(
  CubeGestureReader reader,
  double angle, {
  double start = 0,
}) {
  final first = reader.move(1, _center - _arm(start + angle));
  final second = reader.move(2, _center + _arm(start + angle));
  return first ?? second;
}

void main() {
  group('CubeGestureReader: scorrimento con un dito', () {
    test("a destra dà y' (la faccia davanti va a destra)", () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(140, 100)), _yBack);
    });

    test('a sinistra dà y (la faccia davanti va a sinistra)', () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(60, 100)), _y);
    });

    test('in alto dà x (la faccia davanti sale)', () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(100, 60)), _x);
    });

    test("in basso dà x' (la faccia davanti scende)", () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(100, 140)), _xBack);
    });

    test('uno spostamento più corto della soglia non dà niente', () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(123, 100)), isNull);
      expect(reader.move(1, const Offset(100, 77)), isNull);
      expect(reader.isDone, isFalse);
    });

    test('uno spostamento di quanto la soglia basta', () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(124, 100)), _yBack);
    });

    test('la soglia si può cambiare', () {
      final reader = _oneFinger(swipe: 60);

      expect(reader.move(1, const Offset(150, 100)), isNull);
      expect(reader.move(1, const Offset(160, 100)), _yBack);
    });

    test("prevale l'asse in cui il dito si è spostato di più", () {
      expect(_oneFinger().move(1, const Offset(140, 110)), _yBack);
      expect(_oneFinger().move(1, const Offset(110, 60)), _x);
      expect(_oneFinger().move(1, const Offset(80, 140)), _xBack);
    });

    test("a parità di spostamento prevale l'orizzontale", () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(130, 70)), _yBack);
    });

    test('lo spostamento si misura da dove si è appoggiato il dito', () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(110, 100)), isNull);
      expect(reader.move(1, const Offset(118, 100)), isNull);
      expect(reader.move(1, const Offset(126, 100)), _yBack);
    });

    test('un dito che non è appoggiato non conta', () {
      final reader = _oneFinger();

      expect(reader.move(7, const Offset(300, 100)), isNull);
      expect(reader.isDone, isFalse);
    });
  });

  group('CubeGestureReader: torsione con due dita', () {
    test('in senso orario dà z', () {
      expect(_twistTo(_twoFingers(), 0.5), _z);
    });

    test("in senso antiorario dà z'", () {
      expect(_twistTo(_twoFingers(), -0.5), _zBack);
    });

    test('una torsione più piccola della soglia non dà niente', () {
      final reader = _twoFingers();

      expect(_twistTo(reader, 0.2), isNull);
      expect(_twistTo(reader, -0.2), isNull);
    });

    test('la torsione si somma a piccoli passi', () {
      final reader = _twoFingers();
      RotationMove? result;
      var steps = 0;

      for (var angle = 0.05; angle <= 0.6 && result == null; angle += 0.05) {
        result = _twistTo(reader, angle);
        steps++;
      }

      expect(result, _z);
      expect(steps, inInclusiveRange(5, 8));
    });

    test('la soglia della torsione si può cambiare', () {
      final reader = _twoFingers(twist: 1.0);

      expect(_twistTo(reader, 0.9), isNull);
      expect(_twistTo(reader, 1.1), _z);
    });

    test('vale da qualunque angolo partano le dita', () {
      for (final start in [0.0, 0.7, 1.5, -0.7, 2.5, -2.5]) {
        expect(_twistTo(_twoFingers(start: start), 0.5, start: start), _z);
        expect(_twistTo(_twoFingers(start: start), -0.5, start: start), _zBack);
      }
    });

    test("vale anche quando la retta passa per l'orizzontale", () {
      // La seconda sta a sinistra della prima: la retta guarda a sinistra e
      // gira attraverso il punto in cui l'angolo salta da pi greco a meno pi
      // greco. È il caso che l'angolo di Flutter sbaglia.
      const start = math.pi;

      expect(_twistTo(_twoFingers(start: start), 0.5, start: start), _z);
      expect(_twistTo(_twoFingers(start: start), -0.5, start: start), _zBack);
    });

    test('con due dita lo spostamento non conta', () {
      final reader = _twoFingers();
      RotationMove? result;

      // Le due dita scendono insieme a piccoli passi, una dopo l'altra.
      for (var step = 1; step <= 40; step++) {
        final down = Offset(0, 5.0 * step);
        result ??= reader.move(1, _center - _arm(0) + down);
        result ??= reader.move(2, _center + _arm(0) + down);
      }

      expect(result, isNull);
      expect(reader.isDone, isFalse);
    });

    test('un terzo dito non cambia la torsione', () {
      final reader = _twoFingers();
      reader.down(3, const Offset(400, 400));

      expect(reader.move(3, const Offset(10, 10)), isNull);
      expect(_twistTo(reader, 0.5), _z);
    });
  });

  group('CubeGestureReader: un gesto, una rotazione', () {
    test('dopo la rotazione il gesto non ne dà altre', () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(140, 100)), _yBack);
      expect(reader.isDone, isTrue);
      expect(reader.move(1, const Offset(200, 100)), isNull);
      expect(reader.move(1, const Offset(100, 20)), isNull);
    });

    test('anche con la torsione', () {
      final reader = _twoFingers();

      expect(_twistTo(reader, 0.5), _z);
      expect(_twistTo(reader, 1.5), isNull);
      expect(_twistTo(reader, 2.5), isNull);
    });

    test('sollevando le dita il gesto nuovo ricomincia da capo', () {
      final reader = _oneFinger();
      reader.move(1, const Offset(140, 100));

      reader.up(1);
      reader.down(1, const Offset(100, 100));

      expect(reader.isDone, isFalse);
      expect(reader.move(1, const Offset(100, 60)), _x);
    });

    test('finché un dito resta appoggiato il gesto non ricomincia', () {
      final reader = _twoFingers();
      expect(_twistTo(reader, 0.5), _z);

      reader.up(2);
      reader.down(2, _center + _arm(0));

      expect(reader.isDone, isTrue);
      expect(_twistTo(reader, 1.5), isNull);
    });

    test('un gesto che non basta resta aperto e può ancora dare', () {
      final reader = _oneFinger();

      expect(reader.move(1, const Offset(110, 100)), isNull);
      expect(reader.isDone, isFalse);
      expect(reader.move(1, const Offset(150, 100)), _yBack);
    });

    test('toccare e sollevare senza muoversi non dà niente', () {
      final reader = _oneFinger();

      reader.up(1);

      expect(reader.isDone, isFalse);
      expect(reader.fingerCount, 0);
    });
  });

  group('CubeGestureReader: cambia il numero di dita', () {
    test("con un dito in più si parte dall'angolo di quel momento", () {
      final reader = _oneFinger();
      reader.move(1, const Offset(110, 100));

      reader.down(2, const Offset(210, 100));

      expect(reader.fingerCount, 2);
      expect(reader.move(2, const Offset(210, 105)), isNull);
    });

    test('dopo due dita uno scorrimento con un dito solo non conta', () {
      final reader = _twoFingers();
      _twistTo(reader, 0.1);

      reader.up(2);

      expect(reader.move(1, const Offset(300, 100)), isNull);
      expect(reader.move(1, const Offset(500, 100)), isNull);
      expect(reader.isDone, isFalse);
    });

    test('dopo una torsione fallita, a dita sollevate, si può scorrere', () {
      final reader = _twoFingers();
      _twistTo(reader, 0.1);
      reader.up(1);
      reader.up(2);

      reader.down(1, const Offset(100, 100));

      expect(reader.move(1, const Offset(100, 140)), _xBack);
    });

    test('con un dito in meno la torsione riparte da zero', () {
      final reader = CubeGestureReader();
      reader.down(1, const Offset(50, 100));
      reader.down(2, const Offset(150, 100));
      reader.down(3, const Offset(100, 200));
      expect(_twistTo(reader, 0.2), isNull);

      reader.up(3);

      // Da zero servono 0,3: i 0,2 di prima e questi 0,2 non si sommano.
      expect(_twistTo(reader, 0.4), isNull);
    });

    test("un dito sollevato che non c'era non cambia niente", () {
      final reader = _oneFinger();

      reader.up(9);

      expect(reader.fingerCount, 1);
      expect(reader.move(1, const Offset(140, 100)), _yBack);
    });
  });

  group('CubeGestureReader: soglie', () {
    test('sono 24 pixel e circa 17 gradi', () {
      final reader = CubeGestureReader();

      expect(reader.swipeDistance, 24);
      expect(reader.twistAngle, closeTo(0.3, 1e-9));
    });

    test('devono essere positive', () {
      expect(() => CubeGestureReader(swipeDistance: 0), throwsAssertionError);
      expect(() => CubeGestureReader(twistAngle: 0), throwsAssertionError);
    });
  });
}
