import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_clock_fit.dart';
import 'package:blindsolveit/entities/cube_clock_window.dart';

import '../fixtures/gan_i4_capture.dart';
import '../fixtures/move_text.dart';

/// Aggiunge alla finestra le coppie (istante del cubo, istante di arrivo sul
/// telefono) e restituisce l'istante calcolato per ognuna.
List<int> _addAll(CubeClockWindow window, List<(int, int)> pairs) {
  return [
    for (final (cube, phone) in pairs)
      window.add(cubeTimestamp: cube, phoneTimestamp: phone),
  ];
}

/// Una mossa ogni secondo dell'orologio del cubo, che è più lento dell'1% di
/// quello del telefono: un secondo del cubo ne dura 1,01 sul telefono. La
/// mossa k arriva con il ritardo `delays[k]` in più, in millisecondi.
List<(int, int)> _slowCubeSession(List<int> delays) {
  return [
    for (var k = 0; k < delays.length; k++)
      (2000000 + 1000 * k, 1000 + 1010 * k + delays[k]),
  ];
}

/// Errore quadratico medio, in millisecondi, degli intervalli tra mosse
/// consecutive di [stamps] rispetto a quelli di [reference].
double _intervalError(List<int> stamps, List<int> reference) {
  var sum = 0.0;
  for (var i = 1; i < stamps.length; i++) {
    final measured = stamps[i] - stamps[i - 1];
    final expected = reference[i] - reference[i - 1];
    sum += (measured - expected) * (measured - expected);
  }
  return sqrt(sum / (stamps.length - 1));
}

void main() {
  group('istante di una mossa', () {
    test("la prima mossa ha l'istante di arrivo", () {
      final window = CubeClockWindow();

      expect(_addAll(window, [(5000, 1000)]), [1000]);
    });

    test("con gli orologi allineati ogni mossa ha l'istante di arrivo", () {
      final window = CubeClockWindow();

      expect(_addAll(window, [(1000, 1000), (1450, 1450)]), [1000, 1450]);
    });

    test("il valore assoluto dell'orologio del cubo non conta", () {
      final window = CubeClockWindow();

      final stamps = _addAll(window, [
        (4000001000, 1000),
        (4000001450, 1450),
        (4000002000, 2000),
      ]);

      expect(stamps, [1000, 1450, 2000]);
    });

    test('il ritardo di una mossa si attenua con la media dei ritardi', () {
      final window = CubeClockWindow();

      // Il cubo esegue una mossa ogni 100 ms. La terza arriva con 36 ms di
      // ritardo, che nella media diventano 12 (36 / 3) e poi 9 (36 / 4).
      final stamps = _addAll(window, [
        (5000, 1000),
        (5100, 1100),
        (5200, 1236),
        (5300, 1300),
      ]);

      expect(stamps, [1000, 1100, 1212, 1309]);
    });

    test('la finestra ricorda solo le ultime mosse', () {
      final window = CubeClockWindow(maxMoves: 2);

      final stamps = _addAll(window, [
        (5000, 1000),
        (5100, 1100),
        (5200, 1230),
      ]);

      // Con tre mosse nella media il terzo istante sarebbe 1210.
      expect(stamps, [1000, 1100, 1215]);
      expect(window.length, 2);
    });
  });

  group("pendenza dell'orologio del cubo", () {
    test('sotto i 10 secondi di mosse la deriva non si corregge', () {
      final window = CubeClockWindow();

      final stamps = _addAll(window, _slowCubeSession(List.filled(10, 0)));

      // Le mosse arrivano a 1000, 2010, 3020, ...: la media dei ritardi
      // lascia un errore che cresce di 5 ms a ogni mossa.
      expect(stamps.last, 10045);
    });

    test('con 10 secondi di mosse la pendenza corregge la deriva', () {
      final window = CubeClockWindow();

      final stamps = _addAll(window, _slowCubeSession(List.filled(12, 0)));

      // Dalla undicesima mossa (10 secondi dalla prima) la retta tra i due
      // orologi riporta gli istanti esattamente su quelli di arrivo.
      expect(stamps.sublist(9), [10045, 11100, 12110]);
    });

    test('il limite di 10 secondi si può cambiare', () {
      final window = CubeClockWindow(minSlopeSpan: 100000);

      final stamps = _addAll(window, _slowCubeSession(List.filled(12, 0)));

      expect(stamps.sublist(9), [10045, 11050, 12055]);
    });

    test('la retta attenua anche il ritardo delle mosse', () {
      final window = CubeClockWindow();
      const delays = [0, 4, 15, 10, 1, -7, -2, 5, 8, 7, -8, 14];

      final stamps = _addAll(window, _slowCubeSession(delays));

      // Gli istanti di arrivo sono 11092 e 12124, i veri 11100 e 12110.
      expect(stamps.sublist(10), [11100, 12114]);
    });
  });

  group('registrazione di un GAN i4', () {
    test('gli intervalli sono più regolari di quelli di arrivo', () {
      final capture = GanI4Capture.load();
      final window = CubeClockWindow();
      final stamps = [
        for (final m in capture.moves)
          window.add(
            cubeTimestamp: m.cubeTimestamp,
            phoneTimestamp: m.localTimestamp,
          ),
      ];
      // Gli istanti di riferimento sono quelli ricavati a sessione finita.
      final recorded = [
        for (final m in capture.moves)
          ClockedMove(
            move: readMoves(m.move).single,
            phoneTimestamp: m.localTimestamp,
            cubeTimestamp: m.cubeTimestamp,
          ),
      ];
      final reference = [
        for (final m in fitCubeTimestamps(recorded)) m.cubeTimestamp!,
      ];
      final arrivals = [for (final m in capture.moves) m.localTimestamp];

      // Gli istanti di arrivo sbagliano gli intervalli di circa 29 ms, la
      // finestra di circa 4.
      expect(_intervalError(arrivals, reference), greaterThan(25));
      expect(_intervalError(stamps, reference), lessThan(6));
    });
  });

  group('ripartenza', () {
    test("se l'orologio del cubo torna indietro la finestra riparte", () {
      final window = CubeClockWindow();

      final stamps = _addAll(window, [(5000, 1000), (100, 2000)]);

      expect(stamps, [1000, 2000]);
      expect(window.length, 1);
    });

    test('clear svuota la finestra', () {
      final window = CubeClockWindow();
      window.add(cubeTimestamp: 5000, phoneTimestamp: 1000);

      window.clear();
      final stamp = window.add(cubeTimestamp: 9000, phoneTimestamp: 2000);

      expect(stamp, 2000);
      expect(window.length, 1);
    });

    test('una finestra nuova è vuota', () {
      expect(CubeClockWindow().length, 0);
    });
  });

  group('parametri', () {
    test('la finestra tiene almeno una mossa', () {
      expect(() => CubeClockWindow(maxMoves: 0), throwsAssertionError);
    });

    test('il limite per usare la retta è almeno 1 ms', () {
      expect(() => CubeClockWindow(minSlopeSpan: 0), throwsAssertionError);
    });
  });
}
