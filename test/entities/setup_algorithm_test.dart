import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/written_move.dart';

import '../fixtures/move_text.dart';

/// La Y-perm senza la prima e l'ultima mossa, la Ra-perm di parità e le loro
/// inverse: gli inversi vengono da un modello indipendente in Python (si
/// rovesciano le mosse e si inverte ogni giro).
const _yPerm = "R U' R' U' R U R' F' R U R' U' R' F R";
const _yPermInverse = "R' F' R U R U' R' F R U' R' U R U R'";
const _raPerm = "R U' R' U' R U R D R' U' R D' R' U2 R' U'";
const _raPermInverse = "U R U2 R D R' U R D' R' U' R' U R U R'";
const _tPermInverse = "F R U' R' U R U R2 F' R U R U' R'";

void main() {
  group('SetupAlgorithm.parse', () {
    test('la stringa vuota è la sequenza vuota', () {
      final algorithm = SetupAlgorithm.parse('');
      expect(algorithm.isEmpty, isTrue);
      expect(algorithm.moves, isEmpty);
      expect(algorithm.toString(), '');
    });

    test('le mosse stanno nell\'ordine in cui sono scritte', () {
      final algorithm = SetupAlgorithm.parse("D2 L'");
      expect(algorithm.isEmpty, isFalse);
      expect(algorithm.moves, [
        const FaceMove(Face.down, Turn.half),
        const FaceMove(Face.left, Turn.counterclockwise),
      ]);
    });

    test('legge wide, strato centrale e rotazioni', () {
      final algorithm = SetupAlgorithm.parse("Uw M' z2");
      expect(algorithm.moves, [
        const WideMove(Face.up, Turn.clockwise),
        const SliceMove(Slice.middle, Turn.counterclockwise),
        const RotationMove(RotationAxis.z, Turn.half),
      ]);
    });

    test('spazi in più e a capo non contano', () {
      expect(
        SetupAlgorithm.parse("R   U\nR'  U'"),
        SetupAlgorithm.parse(sexyMoveNotation),
      );
    });

    test('una mossa non valida lancia FormatException', () {
      expect(() => SetupAlgorithm.parse('R Q U'), throwsFormatException);
    });
  });

  group('SetupAlgorithm.toString', () {
    test('scrive le mosse separate da uno spazio', () {
      expect(
        SetupAlgorithm.parse(sexyMoveNotation).toString(),
        sexyMoveNotation,
      );
      expect(SetupAlgorithm.parse(tPermNotation).toString(), tPermNotation);
    });

    test('una wide letta con la minuscola si scrive con la w', () {
      expect(SetupAlgorithm.parse("u L' r2").toString(), "Uw L' Rw2");
    });
  });

  group('SetupAlgorithm.inverse', () {
    // Ogni coppia è (sequenza, inversa): si rovesciano le mosse e si inverte
    // ogni giro, il mezzo giro resta mezzo giro.
    const pairs = [
      ('', ''),
      ("L'", 'L'),
      ('D2 L2', 'L2 D2'),
      (sexyMoveNotation, "U R U' R'"),
      ("Uw R2 Fw'", "Fw R2 Uw'"),
      ("M x2 E'", "E x2 M'"),
      ("u L' Rw2 S", "S' Rw2 L Uw'"),
      (tPermNotation, _tPermInverse),
      (_yPerm, _yPermInverse),
      (_raPerm, _raPermInverse),
    ];

    for (final (notation, expected) in pairs) {
      test('l\'inversa di "$notation" è "$expected"', () {
        expect(SetupAlgorithm.parse(notation).inverse.toString(), expected);
      });
    }

    test('l\'inversa dell\'inversa è la sequenza di partenza', () {
      for (final (notation, _) in pairs) {
        final algorithm = SetupAlgorithm.parse(notation);
        expect(algorithm.inverse.inverse, algorithm);
      }
    });
  });

  group('SetupAlgorithm.toMoveSequence', () {
    test('con il cubo in orientazione standard le mosse di faccia restano', () {
      final sequence = SetupAlgorithm.parse('D2 L2').toMoveSequence();
      expect(sequence.cubeMoves, readMoves('D2 L2'));
      expect(sequence.start, Orientation.standard);
    });

    test('una wide cambia le mosse seguenti, come in MoveSequence', () {
      // Uw arriva come D e il cubo ruota: le mosse dopo cambiano nome.
      final sequence = SetupAlgorithm.parse("Uw R U R' U' Uw'")
          .toMoveSequence();
      expect(sequence.cubeMoves, readMoves("D B U B' U' D'"));
    });

    test('l\'orientazione di partenza si passa a MoveSequence', () {
      final start = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      final sequence = SetupAlgorithm.parse('U').toMoveSequence(start: start);
      expect(sequence.start, start);
      expect(sequence.cubeMoves, readMoves('D'));
    });
  });

  group('SetupAlgorithm uguaglianza', () {
    test('due sequenze con le stesse mosse sono uguali', () {
      expect(SetupAlgorithm.parse('R U'), SetupAlgorithm.parse('R U'));
      expect(
        SetupAlgorithm.parse('R U').hashCode,
        SetupAlgorithm.parse('R U').hashCode,
      );
    });

    test('l\'ordine e il giro contano', () {
      expect(SetupAlgorithm.parse('R U'), isNot(SetupAlgorithm.parse('U R')));
      expect(SetupAlgorithm.parse('R'), isNot(SetupAlgorithm.parse("R'")));
      expect(SetupAlgorithm.parse('R'), isNot(SetupAlgorithm.parse('Rw')));
    });

    test('la lista delle mosse non si può modificare', () {
      final algorithm = SetupAlgorithm.parse('R U');
      expect(
        () => algorithm.moves.add(const FaceMove(Face.left, Turn.half)),
        throwsUnsupportedError,
      );
    });
  });
}
