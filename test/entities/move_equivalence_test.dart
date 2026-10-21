import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_equivalence.dart';

/// Legge le mosse in notazione separate da spazi, per esempio "R U R' U'".
/// La stringa vuota dà la sequenza vuota. Serve solo ai test: la lettura vera
/// della notazione dell'utente è la card #21.
List<Move> _moves(String notation) {
  if (notation.isEmpty) {
    return const [];
  }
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

/// Scrive le mosse in notazione, separate da spazi. Nessuna mossa dà "".
String _text(Iterable<Move> moves) => moves.join(' ');

/// La forma canonica di [notation], scritta in notazione.
String _canonical(String notation) => _text(_moves(notation).canonicalForm);

/// Vero se le due sequenze scritte in notazione sono equivalenti.
bool _equivalent(String a, String b) => _moves(a).isEquivalentTo(_moves(b));

const _sexyMove = "R U R' U'";
const _tPerm = "R U R' U' R' F R2 U' R' U' R U R' F'";
const _scramble = "R U2 F' L D B2 U' R2 F L' D2 B";

/// Coppie equivalenti perché cambia solo l'ordine di mosse su facce opposte.
const _orderPairs = [
  ("R L'", "L' R"),
  ("R L' U", "L' R U"),
  ("U R L' U'", "U L' R U'"),
  ("U D' R", "D' U R"),
  ("F B' U", "B' F U"),
  ("R L' U2 D", "L' R D U2"),
  ("$_tPerm L R'", "$_tPerm R' L"),
];

/// Coppie equivalenti perché i giri della stessa faccia si sommano.
const _turnPairs = [
  ('R2', 'R R'),
  ('R2', "R' R'"),
  ("R'", 'R2 R'),
  ('U2 R', 'U U R'),
  ("R U'", 'R U2 U'),
  ('R2 L2', 'L2 R2'),
  ('R2 L2', "R L' R L'"),
];

void main() {
  group('forma canonica', () {
    test('la sequenza vuota resta vuota', () {
      expect(_canonical(''), '');
    });

    test('una sequenza già in forma canonica non cambia', () {
      for (final notation in [
        _sexyMove,
        _tPerm,
        _scramble,
        'F B U D R L',
        "R L' U",
      ]) {
        expect(_canonical(notation), notation);
      }
    });

    test(
      'due mosse su facce opposte si scrivono sempre nello stesso ordine',
      () {
        const expected = {
          'R L': 'R L',
          'L R': 'R L',
          "L' R": "R L'",
          'L2 R': 'R L2',
          'D U': 'U D',
          "D' U2": "U2 D'",
          'B F': 'F B',
          "B F'": "F' B",
          'U L R': 'U R L',
          'L R U': 'R L U',
        };
        expected.forEach((notation, canonical) {
          expect(_canonical(notation), canonical, reason: notation);
        });
      },
    );

    test('i giri della stessa faccia si sommano', () {
      const expected = {
        'R R': 'R2',
        "R' R'": 'R2',
        'R R2': "R'",
        "R2 R'": 'R',
        'R R R': "R'",
        'R R R R': '',
        'R2 R2': '',
        "R R'": '',
        "R' R": '',
        'R U2 U': "R U'",
      };
      expected.forEach((notation, canonical) {
        expect(_canonical(notation), canonical, reason: notation);
      });
    });

    test('i giri si sommano anche attraverso la faccia opposta', () {
      const expected = {
        'R L R': 'R2 L',
        'R2 L R2': 'L',
        'U D U': 'U2 D',
        "R L' R' L'": 'L2',
        "R L R' L'": '',
      };
      expected.forEach((notation, canonical) {
        expect(_canonical(notation), canonical, reason: notation);
      });
    });

    test('una faccia di un altro asse in mezzo impedisce la somma', () {
      const expected = {
        'R U R': 'R U R',
        "R U R'": "R U R'",
        'R U L R': 'R U R L',
      };
      expected.forEach((notation, canonical) {
        expect(_canonical(notation), canonical, reason: notation);
      });
    });

    test('un gruppo che si annulla unisce le mosse ai suoi lati', () {
      const expected = {
        "U R R' U'": '',
        "F U R R' U' F'": '',
        "U R L R' L' U": 'U2',
        "U R L R' U": 'U L U',
      };
      expected.forEach((notation, canonical) {
        expect(_canonical(notation), canonical, reason: notation);
      });
    });

    test('una fetta a mezzo giro dà la stessa forma in qualunque ordine', () {
      const arrivals = {
        'R2 L2': [
          "R R L' L'",
          "R L' R L'",
          "R L' L' R",
          "L' R R L'",
          "L' R L' R",
          "L' L' R R",
          "R' L R' L",
        ],
        'U2 D2': ["U D' U D'", "D' U D' U", "U U D' D'"],
        'F2 B2': ["F' B F' B", "B F' F' B"],
      };
      arrivals.forEach((canonical, orders) {
        for (final notation in orders) {
          expect(_canonical(notation), canonical, reason: notation);
        }
      });
    });

    test('applicare due volte la forma canonica non cambia nulla', () {
      for (final notation in [
        "L' R",
        'R L R',
        "U R L R' U",
        "R L' R L'",
        'D U B F L R',
        'R R R R',
        _tPerm,
      ]) {
        final once = _moves(notation).canonicalForm;

        expect(once.canonicalForm, once, reason: notation);
      }
    });
  });

  group('equivalenza', () {
    test('mosse su facce opposte in ordine diverso sono equivalenti', () {
      for (final (a, b) in _orderPairs) {
        expect(_equivalent(a, b), isTrue, reason: '$a e $b');
        expect(_equivalent(b, a), isTrue, reason: '$b e $a');
      }
    });

    test(
      'quarti di giro e mezzi giri della stessa faccia sono equivalenti',
      () {
        for (final (a, b) in _turnPairs) {
          expect(_equivalent(a, b), isTrue, reason: '$a e $b');
          expect(_equivalent(b, a), isTrue, reason: '$b e $a');
        }
      },
    );

    test('una sequenza che si annulla è equivalente alla sequenza vuota', () {
      for (final notation in [
        'R R R R',
        "R R'",
        'R2 R2',
        "U D U' D'",
        "R L R' L'",
      ]) {
        expect(_equivalent(notation, ''), isTrue, reason: notation);
      }
    });

    test('direzione o quantità diversa non sono equivalenti', () {
      const pairs = [
        ("R L'", 'R L'),
        ('R', "R'"),
        ('R2', 'R'),
        ("R L'", 'R'),
        ('R U', 'R U2'),
        ('R2 L2', 'R2 L'),
        ('R', ''),
      ];
      for (final (a, b) in pairs) {
        expect(_equivalent(a, b), isFalse, reason: '$a e $b');
        expect(_equivalent(b, a), isFalse, reason: '$b e $a');
      }
    });

    test('mosse su facce adiacenti non si possono scambiare', () {
      const pairs = [
        ('R U', 'U R'),
        ('R F', 'F R'),
        ("U F'", "F' U"),
        ("R U R'", "U R U'"),
      ];
      for (final (a, b) in pairs) {
        expect(_equivalent(a, b), isFalse, reason: '$a e $b');
      }
    });

    test('si scambiano solo mosse su facce opposte consecutive', () {
      const pairs = [
        ("R U L'", "R L' U"),
        ("R U L' U'", "R L' U U'"),
        ("R F B' L", "R L F B'"),
      ];
      for (final (a, b) in pairs) {
        expect(_equivalent(a, b), isFalse, reason: '$a e $b');
      }
    });

    test('due sequenze con lo stesso stato non sono per forza equivalenti', () {
      // Sei volte R U R' U' riporta il cubo allo stato risolto, ma le regole
      // di equivalenza non accorciano la sequenza.
      final sixTimes = List.filled(6, _sexyMove).join(' ');

      expect(CubeState.solved.applyAll(_moves(sixTimes)), CubeState.solved);
      expect(_equivalent(sixTimes, ''), isFalse);
    });

    test('sequenze equivalenti danno lo stesso stato del cubo', () {
      final scrambled = CubeState.solved.applyAll(_moves(_scramble));

      for (final (a, b) in [..._orderPairs, ..._turnPairs]) {
        expect(
          CubeState.solved.applyAll(_moves(a)),
          CubeState.solved.applyAll(_moves(b)),
          reason: '$a e $b dal risolto',
        );
        expect(
          scrambled.applyAll(_moves(a)),
          scrambled.applyAll(_moves(b)),
          reason: '$a e $b dallo scramble',
        );
      }
    });
  });
}
