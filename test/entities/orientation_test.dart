import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// La tabella di [orientation] come sei lettere, nell'ordine delle posizioni
/// U, R, F, D, L, B: per ogni posizione dell'utente, la faccia del cubo che ci
/// sta. In `UBRDFL` l'utente ha in alto U, a destra B, davanti R, in basso D,
/// a sinistra F e dietro L.
String _table(Orientation orientation) {
  return [
    for (final position in Face.values) orientation.cubeFaceAt(position).letter,
  ].join();
}

/// L'orientazione ottenuta partendo dallo standard e facendo, nell'ordine, le
/// rotazioni [turns] del cubo intero.
Orientation _rotatedFromStandard(List<(RotationAxis, Turn)> turns) {
  var orientation = Orientation.standard;
  for (final (axis, turn) in turns) {
    orientation = orientation.rotated(axis, turn);
  }
  return orientation;
}

/// Le 24 orientazioni con la faccia del cubo in alto, quella davanti e la
/// tabella. Vengono da un modello indipendente in Python: rotazioni 3D delle
/// facce, controllate anche con il prodotto vettoriale (destra = alto per
/// davanti) e con una prova fisica sugli sticker del modello della card #18.
const _expected24 = <(Face, Face, String)>[
  (Face.up, Face.right, 'UBRDFL'),
  (Face.up, Face.front, 'URFDLB'),
  (Face.up, Face.left, 'UFLDBR'),
  (Face.up, Face.back, 'ULBDRF'),
  (Face.right, Face.up, 'RFULBD'),
  (Face.right, Face.front, 'RDFLUB'),
  (Face.right, Face.down, 'RBDLFU'),
  (Face.right, Face.back, 'RUBLDF'),
  (Face.front, Face.up, 'FLUBRD'),
  (Face.front, Face.right, 'FURBDL'),
  (Face.front, Face.down, 'FRDBLU'),
  (Face.front, Face.left, 'FDLBUR'),
  (Face.down, Face.right, 'DFRUBL'),
  (Face.down, Face.front, 'DLFURB'),
  (Face.down, Face.left, 'DBLUFR'),
  (Face.down, Face.back, 'DRBULF'),
  (Face.left, Face.up, 'LBURFD'),
  (Face.left, Face.front, 'LUFRDB'),
  (Face.left, Face.down, 'LFDRBU'),
  (Face.left, Face.back, 'LDBRUF'),
  (Face.back, Face.up, 'BRUFLD'),
  (Face.back, Face.right, 'BDRFUL'),
  (Face.back, Face.down, 'BLDFRU'),
  (Face.back, Face.left, 'BULFDR'),
];

/// Una rotazione del cubo intero dallo standard e la tabella che ne risulta.
const _singleRotations = <(RotationAxis, Turn, String)>[
  (RotationAxis.x, Turn.clockwise, 'FRDBLU'),
  (RotationAxis.x, Turn.half, 'DRBULF'),
  (RotationAxis.x, Turn.counterclockwise, 'BRUFLD'),
  (RotationAxis.y, Turn.clockwise, 'UBRDFL'),
  (RotationAxis.y, Turn.half, 'ULBDRF'),
  (RotationAxis.y, Turn.counterclockwise, 'UFLDBR'),
  (RotationAxis.z, Turn.clockwise, 'LUFRDB'),
  (RotationAxis.z, Turn.half, 'DLFURB'),
  (RotationAxis.z, Turn.counterclockwise, 'RDFLUB'),
];

void main() {
  group('Orientation.standard', () {
    test('ogni posizione ha la faccia che porta il suo stesso nome', () {
      expect(_table(Orientation.standard), 'URFDLB');
      for (final face in Face.values) {
        expect(Orientation.standard.cubeFaceAt(face), face);
        expect(Orientation.standard.positionOf(face), face);
      }
    });

    test("in alto c'è U e davanti c'è F", () {
      expect(Orientation.standard.top, Face.up);
      expect(Orientation.standard.front, Face.front);
    });
  });

  group('z2, provata sul cubo vero (#15)', () {
    final z2 = Orientation.fromTopAndFront(top: Face.down, front: Face.front);

    test('con Yellow top e Green front U e D si scambiano, R e L pure', () {
      const expected = {
        Face.up: Face.down,
        Face.down: Face.up,
        Face.right: Face.left,
        Face.left: Face.right,
        Face.front: Face.front,
        Face.back: Face.back,
      };
      expected.forEach((position, cubeFace) {
        expect(
          z2.cubeFaceAt(position),
          cubeFace,
          reason: 'posizione ${position.letter}',
        );
      });
    });

    test('è la rotazione z2 dello standard, anche in due quarti di giro', () {
      expect(Orientation.standard.rotated(RotationAxis.z, Turn.half), z2);
      expect(
        _rotatedFromStandard([
          (RotationAxis.z, Turn.clockwise),
          (RotationAxis.z, Turn.clockwise),
        ]),
        z2,
      );
    });
  });

  group('Orientation.rotated', () {
    test('un giro dallo standard, per ogni asse e ogni giro', () {
      for (final (axis, turn, letters) in _singleRotations) {
        expect(
          _table(Orientation.standard.rotated(axis, turn)),
          letters,
          reason: '${axis.letter}${turn.suffix}',
        );
      }
    });

    test("quattro quarti di giro riportano all'orientazione di partenza", () {
      for (final start in Orientation.all) {
        for (final axis in RotationAxis.values) {
          var turned = start;
          for (var i = 0; i < 4; i++) {
            turned = turned.rotated(axis, Turn.clockwise);
          }

          expect(turned, start, reason: '$start ${axis.letter}');
        }
      }
    });

    test("un giro seguito dal suo inverso non cambia l'orientazione", () {
      for (final start in Orientation.all) {
        for (final axis in RotationAxis.values) {
          for (final turn in Turn.values) {
            final back = start.rotated(axis, turn).rotated(axis, turn.inverse);

            expect(back, start, reason: '$start ${axis.letter}${turn.suffix}');
          }
        }
      }
    });

    test("il mezzo giro e l'antiorario si ottengono ripetendo l'orario", () {
      for (final start in Orientation.all) {
        for (final axis in RotationAxis.values) {
          final once = start.rotated(axis, Turn.clockwise);
          final twice = once.rotated(axis, Turn.clockwise);
          final thrice = twice.rotated(axis, Turn.clockwise);

          expect(start.rotated(axis, Turn.half), twice);
          expect(start.rotated(axis, Turn.counterclockwise), thrice);
        }
      }
    });

    test("l'ordine conta: x poi y è diverso da y poi x", () {
      final xThenY = _rotatedFromStandard([
        (RotationAxis.x, Turn.clockwise),
        (RotationAxis.y, Turn.clockwise),
      ]);
      final yThenX = _rotatedFromStandard([
        (RotationAxis.y, Turn.clockwise),
        (RotationAxis.x, Turn.clockwise),
      ]);

      expect(_table(xThenY), 'FURBDL');
      expect(_table(yThenX), 'RBDLFU');
    });

    test('dopo una y la R scritta è la B del cubo e la F è la R', () {
      // Passo della sequenza Uw R U R' U' Uw' (card #23): Uw è D seguita da
      // y, e da lì in poi la R dell'utente è la faccia B del cubo.
      final afterY = Orientation.standard.rotated(
        RotationAxis.y,
        Turn.clockwise,
      );

      expect(afterY.cubeFaceAt(Face.right), Face.back);
      expect(afterY.cubeFaceAt(Face.front), Face.right);
      expect(afterY.cubeFaceAt(Face.up), Face.up);
    });

    test("ogni rotazione di un'orientazione è una delle 24", () {
      final all = Orientation.all.toSet();
      for (final start in Orientation.all) {
        for (final axis in RotationAxis.values) {
          for (final turn in Turn.values) {
            expect(
              all.contains(start.rotated(axis, turn)),
              isTrue,
              reason: '$start ${axis.letter}${turn.suffix}',
            );
          }
        }
      }
    });
  });

  group('Le 24 orientazioni', () {
    test('sono 24 e tutte diverse', () {
      expect(Orientation.all, hasLength(24));
      expect(Orientation.all.toSet(), hasLength(24));
    });

    test('alto, davanti e tabella coincidono con il modello in Python', () {
      for (final (top, front, letters) in _expected24) {
        final orientation = Orientation.fromTopAndFront(top: top, front: front);

        expect(
          _table(orientation),
          letters,
          reason: '${top.letter} in alto, ${front.letter} davanti',
        );
        expect(orientation.top, top);
        expect(orientation.front, front);
      }
    });

    test('le tabelle attese sono 24 e sono quelle di Orientation.all', () {
      expect(_expected24, hasLength(24));
      expect(
        Orientation.all.map(_table).toSet(),
        _expected24.map((entry) => entry.$3).toSet(),
      );
    });

    test(
      'ogni tabella ha le sei facce, con le opposte in posizioni opposte',
      () {
        for (final orientation in Orientation.all) {
          expect(
            Face.values.map(orientation.cubeFaceAt).toSet(),
            hasLength(6),
            reason: '$orientation',
          );
          for (final position in Face.values) {
            expect(
              orientation.cubeFaceAt(position.opposite),
              orientation.cubeFaceAt(position).opposite,
              reason: '$orientation ${position.letter}',
            );
          }
        }
      },
    );

    test("positionOf e cubeFaceAt sono una l'inverso dell'altra", () {
      for (final orientation in Orientation.all) {
        for (final face in Face.values) {
          expect(
            orientation.positionOf(orientation.cubeFaceAt(face)),
            face,
            reason: '$orientation ${face.letter}',
          );
          expect(
            orientation.cubeFaceAt(orientation.positionOf(face)),
            face,
            reason: '$orientation ${face.letter}',
          );
        }
      }
    });
  });

  group('Orientation.fromTopAndFront', () {
    test('rifiuta facce uguali o opposte', () {
      for (final top in Face.values) {
        for (final front in [top, top.opposite]) {
          expect(
            () => Orientation.fromTopAndFront(top: top, front: front),
            throwsArgumentError,
            reason: '${top.letter} in alto, ${front.letter} davanti',
          );
        }
      }
    });
  });

  group('Uguaglianza e testo', () {
    test('stessa tabella: uguali, con lo stesso hashCode', () {
      final a = Orientation.standard.rotated(RotationAxis.z, Turn.half);
      final b = Orientation.fromTopAndFront(top: Face.down, front: Face.front);

      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect({a, b}, hasLength(1));
      expect(a, isNot(Orientation.standard));
    });

    test('toString dice quale faccia è in alto e quale davanti', () {
      expect(Orientation.standard.toString(), 'Orientation(top: U, front: F)');
      expect(
        Orientation.fromTopAndFront(
          top: Face.down,
          front: Face.front,
        ).toString(),
        'Orientation(top: D, front: F)',
      );
    });
  });
}
