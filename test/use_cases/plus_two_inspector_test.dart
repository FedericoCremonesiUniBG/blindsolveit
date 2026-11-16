import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/plus_two_inspector.dart';

import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';

void main() {
  const inspector = PlusTwoInspector();

  /// Le mosse [solution] che risolvono lo scramble [scramble], seguite da
  /// [tail]: l'inverso dello scramble è sempre una soluzione.
  PlusTwoEvidence? inspect(
    String scramble,
    List<Move> moves, [
    Orientation orientation = Orientation.standard,
  ]) {
    return inspector.inspect(
      scrambled: CubeState.solved.applyAll(readMoves(scramble)),
      moves: moves,
      orientation: orientation,
    );
  }

  /// La soluzione di [scramble] come quarti di giro: l'inverso, al contrario.
  List<Move> solution(String scramble) => quarterTurns([
    for (final move in readMoves(scramble).reversed) move.inverse,
  ]);

  group('PlusTwoInspector: niente da evidenziare', () {
    test('un cubo risolto non ha evidenza', () {
      expect(inspect("R U' F2", solution("R U' F2")), isNull);
    });

    test('un DNF non ha evidenza', () {
      expect(inspect("R U' F2", const []), isNull);
      expect(inspect("R U' F2", readMoves("U R U'")), isNull);
    });

    test('a due mosse di faccia dal risolto non è un +2', () {
      expect(inspect('R U', const []), isNull);
    });
  });

  group('PlusTwoInspector: una mossa che manca', () {
    test('senza mosse, con un solo giro dal risolto, manca quel giro', () {
      final evidence = inspect('R', const [])!;

      expect(evidence.kind, PlusTwoKind.missingMove);
      expect(evidence.firstMove, 0);
      expect(evidence.endMove, 0);
      expect(
        evidence.correction,
        const Move(Face.right, Turn.counterclockwise),
      );
    });

    test('la mossa mancante è quella che risolve il cubo', () {
      final solve = solution("R U' F2");
      final moves = solve.sublist(0, solve.length - 1);

      final evidence = inspect("R U' F2", moves)!;

      expect(evidence.kind, PlusTwoKind.missingMove);
      expect(evidence.firstMove, moves.length);
      expect(evidence.endMove, moves.length);
      expect(evidence.correction, solve.last);
    });

    test('un mezzo giro che manca è un mezzo giro', () {
      final evidence = inspect('U2', const [])!;

      expect(evidence.kind, PlusTwoKind.missingMove);
      expect(evidence.correction, const Move(Face.up, Turn.half));
    });

    test('se manca un quarto di un mezzo giro la mossa è il quarto', () {
      // Lo scramble è U2 e l'utente fa un solo quarto: ne manca uno.
      final evidence = inspect('U2', readMoves('U'))!;

      expect(evidence.kind, PlusTwoKind.missingMove);
      expect(evidence.correction, const Move(Face.up, Turn.clockwise));
    });
  });

  group('PlusTwoInspector: mosse in più', () {
    test('una mossa dopo il cubo risolto è in più', () {
      final solve = solution("R U' F2");
      final moves = [...solve, const Move(Face.down, Turn.clockwise)];

      final evidence = inspect("R U' F2", moves)!;

      expect(evidence.kind, PlusTwoKind.extraMoves);
      expect(evidence.firstMove, solve.length);
      expect(evidence.endMove, moves.length);
      expect(evidence.correction, const Move(Face.down, Turn.counterclockwise));
    });

    test('un mezzo giro dopo il cubo risolto sono due mosse in più', () {
      final solve = solution("R U' F2");
      final moves = [
        ...solve,
        const Move(Face.left, Turn.clockwise),
        const Move(Face.left, Turn.clockwise),
      ];

      final evidence = inspect("R U' F2", moves)!;

      expect(evidence.kind, PlusTwoKind.extraMoves);
      expect(evidence.firstMove, solve.length);
      expect(evidence.endMove, moves.length);
      expect(evidence.correction, const Move(Face.left, Turn.half));
    });

    test('tre quarti di giro dopo il cubo risolto sono tre mosse in più', () {
      final solve = solution("R U' F2");
      final moves = [
        ...solve,
        for (var i = 0; i < 3; i++) const Move(Face.front, Turn.clockwise),
      ];

      final evidence = inspect("R U' F2", moves)!;

      expect(evidence.kind, PlusTwoKind.extraMoves);
      expect(evidence.firstMove, solve.length);
      expect(evidence.endMove, moves.length);
      expect(evidence.correction, const Move(Face.front, Turn.clockwise));
    });

    test('un cubo che si risolve e si sbaglia due volte non è un +2', () {
      final solve = solution("R U' F2");
      final moves = [
        ...solve,
        const Move(Face.down, Turn.clockwise),
        const Move(Face.back, Turn.clockwise),
      ];

      expect(inspect("R U' F2", moves), isNull);
    });
  });

  group("PlusTwoInspector: la correzione nel riferimento dell'utente", () {
    test('con il cubo in orientazione standard è la stessa mossa', () {
      final evidence = inspect('R', const [])!;

      expect(
        evidence.userCorrection,
        const FaceMove(Face.right, Turn.counterclockwise),
      );
    });

    test('con il giallo in alto la faccia R del cubo è a sinistra', () {
      final held = Orientation.all.firstWhere(
        (orientation) =>
            orientation.top == Face.down && orientation.front == Face.front,
      );

      final evidence = inspect('R', const [], held)!;

      expect(
        evidence.correction,
        const Move(Face.right, Turn.counterclockwise),
      );
      expect(
        evidence.userCorrection,
        const FaceMove(Face.left, Turn.counterclockwise),
      );
    });
  });
}
