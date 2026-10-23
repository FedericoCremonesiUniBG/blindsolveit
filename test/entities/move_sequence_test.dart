import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_equivalence.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// Le mosse nella forma del cubo come testo, per esempio "D B U B' U' D'".
String _cube(MoveSequence sequence) => sequence.cubeMoves.join(' ');

/// La tabella di [orientation] come sei lettere, nell'ordine delle posizioni
/// U, R, F, D, L, B: per ogni posizione dell'utente, la faccia del cubo che ci
/// sta (la stessa funzione di `orientation_test.dart`).
String _table(Orientation orientation) {
  return [
    for (final position in Face.values) orientation.cubeFaceAt(position).letter,
  ].join();
}

/// L'orientazione che si ottiene dallo standard con le rotazioni scritte in
/// [rotations], per esempio "x y" (prima x, poi y). Con la stringa vuota è lo
/// standard.
Orientation _held(String rotations) {
  var orientation = Orientation.standard;
  for (final move in WrittenMove.parseAll(rotations)) {
    if (move is! RotationMove) {
      throw ArgumentError('Non è una rotazione: $move');
    }
    orientation = orientation.rotated(move.axis, move.turn);
  }
  return orientation;
}

/// La sequenza che annulla [notation]: le mosse in ordine inverso, ciascuna
/// con il giro opposto (`R` diventa `R'`, `R'` diventa `R`, `R2` resta `R2`).
String _inverseOf(String notation) {
  return [
    for (final token in notation.split(' ').reversed)
      if (token.endsWith("'"))
        token.substring(0, token.length - 1)
      else if (token.endsWith('2'))
        token
      else
        "$token'",
  ].join(' ');
}

/// Uno stato del cubo dalle quattro liste, nell'ordine di Kociemba.
CubeState _state(List<int> cp, List<int> co, List<int> ep, List<int> eo) {
  return CubeState(
    cornerPermutation: cp,
    cornerOrientation: co,
    edgePermutation: ep,
    edgeOrientation: eo,
  );
}

/// Le nove rotazioni del cubo intero dallo standard: la scritta e la tabella
/// dell'orientazione dopo (gli stessi valori di `orientation_test.dart`).
const _rotationCases = <(String, String)>[
  ('x', 'FRDBLU'),
  ("x'", 'BRUFLD'),
  ('x2', 'DRBULF'),
  ('y', 'UBRDFL'),
  ("y'", 'UFLDBR'),
  ('y2', 'ULBDRF'),
  ('z', 'LUFRDB'),
  ("z'", 'RDFLUB'),
  ('z2', 'DLFURB'),
];

/// Mosse di faccia con il cubo tenuto in un altro orientamento: le rotazioni
/// di partenza dallo standard, la sequenza scritta e le mosse del cubo.
const _faceCases = <(String, String, String)>[
  ('z2', "R U R' U'", "L D L' D'"),
  ('z2', "F R2 B' L D2 U", "F L2 B' R U2 D"),
  ('z2', "F2 R' B L2", "F2 L' B R2"),
  ('y', "R U R' U'", "B U B' U'"),
  ('y', "F R2 B' L D2 U", "R B2 L' F D2 U"),
  ('y', "F2 R' B L2", "R2 B' L F2"),
];

/// Una rotazione seguita da una mossa di faccia, dallo standard: la mossa
/// cambia nome.
const _renamedCases = <(String, String)>[
  ('y2 R', 'L'),
  ('x F', 'D'),
  ('z U', 'L'),
  ('y F', 'R'),
];

/// Le diciotto mosse wide dallo standard: la scritta, le mosse del cubo e la
/// tabella dell'orientazione dopo.
const _wideCases = <(String, String, String)>[
  ('Uw', 'D', 'UBRDFL'),
  ("Uw'", "D'", 'UFLDBR'),
  ('Uw2', 'D2', 'ULBDRF'),
  ('Rw', 'L', 'FRDBLU'),
  ("Rw'", "L'", 'BRUFLD'),
  ('Rw2', 'L2', 'DRBULF'),
  ('Fw', 'B', 'LUFRDB'),
  ("Fw'", "B'", 'RDFLUB'),
  ('Fw2', 'B2', 'DLFURB'),
  ('Dw', 'U', 'UFLDBR'),
  ("Dw'", "U'", 'UBRDFL'),
  ('Dw2', 'U2', 'ULBDRF'),
  ('Lw', 'R', 'BRUFLD'),
  ("Lw'", "R'", 'FRDBLU'),
  ('Lw2', 'R2', 'DRBULF'),
  ('Bw', 'F', 'RDFLUB'),
  ("Bw'", "F'", 'LUFRDB'),
  ('Bw2', 'F2', 'DLFURB'),
];

/// Le nove mosse dello strato centrale dallo standard: la scritta, le due
/// mosse del cubo e la tabella dell'orientazione dopo.
const _sliceCases = <(String, String, String)>[
  ('M', "R L'", 'BRUFLD'),
  ("M'", "R' L", 'FRDBLU'),
  ('M2', 'R2 L2', 'DRBULF'),
  ('E', "U D'", 'UFLDBR'),
  ("E'", "U' D", 'UBRDFL'),
  ('E2', 'U2 D2', 'ULBDRF'),
  ('S', "F' B", 'LUFRDB'),
  ("S'", "F B'", 'RDFLUB'),
  ('S2', 'F2 B2', 'DLFURB'),
];

/// Sequenze miste: le rotazioni di partenza dallo standard, la sequenza
/// scritta, le mosse del cubo e la tabella dell'orientazione alla fine.
const _cases = <(String, String, String, String)>[
  ('', "Uw R U R' U' Uw'", "D B U B' U' D'", 'URFDLB'),
  ('', "x R U R' U' x'", "R F R' F'", 'URFDLB'),
  ('', "Rw U Rw' U'", "L F L' U'", 'URFDLB'),
  ('', 'M2 U M2 U2 M2 U M2', 'R2 L2 D R2 L2 U2 R2 L2 D R2 L2', 'URFDLB'),
  (
    '',
    "M' U M' U M' U2 M U M U M U2",
    "R' L F R' L D R' L B2 R L' D R L' F R L' U2",
    'URFDLB',
  ),
  ('y2', 'M E S', "L R' F B' R' L", 'DFRUBL'),
  ('x y', "x U D2 Fw' M2", "R L2 F' L2 R2", 'DLFURB'),
  ('x', "Lw' E' S2 B", "R' D' U R2 L2 L", 'UBRDFL'),
  ('z', "r U R' U' r' F R F'", "D F U' F' D' F U F'", 'LUFRDB'),
  ('z2', "x' F2 d' R M", "D2 B' U U D'", 'RUBLDF'),
  ('', 'x F', 'D', 'FRDBLU'),
  ('y', "E U E' U'", "U D' U U' D U'", 'UBRDFL'),
];

/// Sequenze per la prova "andata e ritorno".
const _roundTrips = <String>[
  "R U2 Rw' M E' S2 x y' F d",
  "Uw R U R' U' Uw'",
  'M2 U M2 U2 M2 U M2',
  "x U D2 Fw' M2",
  "Lw' E' S2 B",
];

void main() {
  group('MoveSequence: mosse e traccia', () {
    test("la sequenza vuota non ha mosse e non cambia l'orientazione", () {
      final sequence = MoveSequence(const []);

      expect(sequence.written, isEmpty);
      expect(sequence.cubeMoves, isEmpty);
      expect(sequence.cubeMovesByStep, isEmpty);
      expect(sequence.trace, [Orientation.standard]);
      expect(sequence.end, Orientation.standard);
      expect(sequence.toString(), '');
    });

    test("senza altra indicazione si parte dall'orientazione standard", () {
      expect(MoveSequence.parse('R U').start, Orientation.standard);
      expect(MoveSequence(const []).start, Orientation.standard);

      final z2 = _held('z2');
      expect(MoveSequence.parse('R U', start: z2).start, z2);
    });

    test('toString riscrive la sequenza nella forma scritta', () {
      expect(
        MoveSequence.parse("Uw R U R' U' Uw'").toString(),
        "Uw R U R' U' Uw'",
      );
      expect(MoveSequence.parse("R2 u M'").toString(), "R2 Uw M'");
    });

    test('una notazione sbagliata dà FormatException', () {
      expect(() => MoveSequence.parse('R U Q'), throwsFormatException);
    });

    test('le liste sono copiate e non modificabili', () {
      final source = WrittenMove.parseAll('R U');
      final sequence = MoveSequence(source);
      source.add(const RotationMove(RotationAxis.x, Turn.clockwise));

      expect(sequence.written, hasLength(2));
      expect(
        () => sequence.written.add(const FaceMove(Face.up, Turn.clockwise)),
        throwsUnsupportedError,
      );
      expect(
        () => sequence.cubeMoves.add(const Move(Face.up, Turn.clockwise)),
        throwsUnsupportedError,
      );
      expect(
        () => sequence.trace.add(Orientation.standard),
        throwsUnsupportedError,
      );
      expect(
        () => sequence.cubeMovesByStep.add(const []),
        throwsUnsupportedError,
      );
      expect(
        () => sequence.cubeMovesByStep.first.add(
          const Move(Face.up, Turn.clockwise),
        ),
        throwsUnsupportedError,
      );
    });

    test("la traccia ha un'orientazione in più delle mosse", () {
      final sequence = MoveSequence.parse("Uw R M' U' x", start: _held('z'));

      expect(sequence.trace, hasLength(sequence.written.length + 1));
      expect(sequence.trace.first, sequence.start);
      expect(sequence.end, sequence.trace.last);
      expect(sequence.cubeMovesByStep, hasLength(sequence.written.length));
      expect([
        for (final step in sequence.cubeMovesByStep) ...step,
      ], sequence.cubeMoves);
    });
  });

  group('Mosse di faccia', () {
    test('dallo standard le mosse di faccia restano le stesse', () {
      const notation = "R U R' U' F2 L D' B2";
      final sequence = MoveSequence.parse(notation);

      expect(_cube(sequence), notation);
      expect(sequence.trace.every((o) => o == Orientation.standard), isTrue);
    });

    test('con un altro orientamento le facce cambiano nome (modello)', () {
      for (final (start, written, cube) in _faceCases) {
        final sequence = MoveSequence.parse(written, start: _held(start));

        expect(_cube(sequence), cube, reason: '[$start] $written');
        expect(sequence.end, _held(start), reason: '[$start] $written');
      }
    });

    test('da ogni orientazione una mossa di faccia segue la tabella', () {
      for (final start in Orientation.all) {
        for (final face in Face.values) {
          for (final turn in Turn.values) {
            final sequence = MoveSequence([FaceMove(face, turn)], start: start);

            expect(sequence.cubeMoves, [
              Move(start.cubeFaceAt(face), turn),
            ], reason: '$start ${face.letter}${turn.suffix}');
            expect(sequence.end, start);
          }
        }
      }
    });
  });

  group('Rotazioni del cubo intero', () {
    test('non comunicano nessuna mossa e cambiano la tabella', () {
      for (final (written, table) in _rotationCases) {
        final sequence = MoveSequence.parse(written);

        expect(sequence.cubeMoves, isEmpty, reason: written);
        expect(_table(sequence.end), table, reason: written);
      }
    });

    test("l'ordine conta: x y è diverso da y x", () {
      expect(_table(MoveSequence.parse('x y').end), 'FURBDL');
      expect(_table(MoveSequence.parse('y x').end), 'RBDLFU');
    });

    test('dopo una rotazione le mosse successive cambiano nome', () {
      for (final (written, cube) in _renamedCases) {
        expect(_cube(MoveSequence.parse(written)), cube, reason: written);
      }
    });
  });

  group('Mosse wide', () {
    test('le diciotto wide dallo standard (modello)', () {
      for (final (written, cube, table) in _wideCases) {
        final sequence = MoveSequence.parse(written);

        expect(_cube(sequence), cube, reason: written);
        expect(_table(sequence.end), table, reason: written);
      }
    });

    test('la lettera minuscola è la stessa mossa wide', () {
      for (final face in Face.values) {
        final lower = MoveSequence.parse(face.letter.toLowerCase());
        final upper = MoveSequence.parse('${face.letter}w');

        expect(_cube(lower), _cube(upper), reason: face.letter);
        expect(lower.end, upper.end, reason: face.letter);
      }
    });
  });

  group('Mosse dello strato centrale', () {
    test('M, E ed S dallo standard (modello)', () {
      for (final (written, cube, table) in _sliceCases) {
        final sequence = MoveSequence.parse(written);

        expect(_cube(sequence), cube, reason: written);
        expect(_table(sequence.end), table, reason: written);
      }
    });

    test("le identità del diario: x = R M' L', y = U E' D', z = F S B'", () {
      const identities = <(String, String)>[
        ('x', "R M' L'"),
        ('y', "U E' D'"),
        ('z', "F S B'"),
      ];
      for (final start in Orientation.all) {
        for (final (rotation, layers) in identities) {
          final byLayers = MoveSequence.parse(layers, start: start);
          final byRotation = MoveSequence.parse(rotation, start: start);

          expect(
            byLayers.cubeMoves.canonicalForm,
            isEmpty,
            reason: '$start $layers',
          );
          expect(byLayers.end, byRotation.end, reason: '$start $layers');
        }
      }
    });

    test("M2 comunicata dal cubo (R L' R L') equivale a quella convertita", () {
      const fromCube = [
        Move(Face.right, Turn.clockwise),
        Move(Face.left, Turn.counterclockwise),
        Move(Face.right, Turn.clockwise),
        Move(Face.left, Turn.counterclockwise),
      ];

      final converted = MoveSequence.parse('M2').cubeMoves;

      expect(converted.isEquivalentTo(fromCube), isTrue);
    });
  });

  group('Sequenze intere', () {
    test("Uw R U R' U' Uw' arriva come D B U B' U' D'", () {
      final sequence = MoveSequence.parse("Uw R U R' U' Uw'");

      expect(_cube(sequence), "D B U B' U' D'");
      expect(
        [for (final step in sequence.cubeMovesByStep) step.join(' ')],
        ['D', 'B', 'U', "B'", "U'", "D'"],
      );
      expect(
        [for (final orientation in sequence.trace) _table(orientation)],
        ['URFDLB', 'UBRDFL', 'UBRDFL', 'UBRDFL', 'UBRDFL', 'UBRDFL', 'URFDLB'],
      );
    });

    test('sei sexy move riportano al risolto, cinque no', () {
      for (final start in Orientation.all) {
        for (var times = 1; times <= 7; times++) {
          final sequence = MoveSequence.parse(
            List.filled(times, "R U R' U'").join(' '),
            start: start,
          );
          final state = CubeState.solved.applyAll(sequence.cubeMoves);

          expect(state.isSolved, times == 6, reason: '$start, $times volte');
        }
      }
    });

    test('sequenze miste da orientazioni diverse (modello)', () {
      for (final (start, written, cube, table) in _cases) {
        final sequence = MoveSequence.parse(written, start: _held(start));

        expect(_cube(sequence), cube, reason: '[$start] $written');
        expect(_table(sequence.end), table, reason: '[$start] $written');
      }
    });

    test('lo stato finale è quello del cubo girato davvero (modello)', () {
      final cases = <(String, String, CubeState)>[
        (
          '',
          "Uw R U R' U' Uw'",
          _state(
            [0, 2, 1, 4, 3, 5, 6, 7],
            [0, 0, 2, 2, 2, 0, 0, 0],
            [0, 1, 3, 11, 4, 5, 6, 7, 8, 9, 10, 2],
            [0, 0, 0, 1, 0, 0, 0, 0, 0, 0, 0, 1],
          ),
        ),
        // H perm: scambia UR con UL e UF con UB, tutto il resto al suo posto.
        (
          '',
          'M2 U M2 U2 M2 U M2',
          _state(
            [0, 1, 2, 3, 4, 5, 6, 7],
            [0, 0, 0, 0, 0, 0, 0, 0],
            [2, 3, 0, 1, 4, 5, 6, 7, 8, 9, 10, 11],
            [0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0],
          ),
        ),
        (
          '',
          "Rw U Rw' U'",
          _state(
            [4, 1, 3, 2, 0, 5, 6, 7],
            [2, 0, 0, 2, 2, 0, 0, 0],
            [2, 5, 3, 0, 4, 8, 6, 7, 1, 9, 10, 11],
            [1, 1, 0, 0, 0, 1, 0, 0, 1, 0, 0, 0],
          ),
        ),
        (
          'y2',
          'M E S',
          _state(
            [6, 5, 4, 7, 2, 1, 0, 3],
            [0, 0, 0, 0, 0, 0, 0, 0],
            [3, 2, 7, 6, 1, 0, 5, 4, 11, 10, 9, 8],
            [1, 1, 1, 1, 1, 1, 1, 1, 0, 0, 0, 0],
          ),
        ),
        (
          'x y',
          "x U D2 Fw' M2",
          _state(
            [3, 1, 6, 2, 0, 5, 4, 7],
            [2, 0, 1, 2, 1, 0, 1, 2],
            [11, 4, 2, 3, 8, 10, 6, 7, 0, 9, 1, 5],
            [0, 1, 0, 0, 0, 1, 0, 0, 0, 0, 1, 1],
          ),
        ),
      ];
      for (final (start, written, expected) in cases) {
        final sequence = MoveSequence.parse(written, start: _held(start));

        expect(
          CubeState.solved.applyAll(sequence.cubeMoves),
          expected,
          reason: '[$start] $written',
        );
      }
    });

    test('una sequenza seguita dalla sua inversa riporta al risolto', () {
      for (final start in Orientation.all) {
        for (final written in _roundTrips) {
          final sequence = MoveSequence.parse(
            '$written ${_inverseOf(written)}',
            start: start,
          );

          expect(
            CubeState.solved.applyAll(sequence.cubeMoves).isSolved,
            isTrue,
            reason: '$start $written',
          );
          expect(sequence.end, start, reason: '$start $written');
        }
      }
    });
  });
}
