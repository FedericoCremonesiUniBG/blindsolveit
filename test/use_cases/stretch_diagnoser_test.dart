import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/use_cases/stretch_diagnoser.dart';

import '../fixtures/memo_states.dart';
import '../fixtures/quarter_turns.dart';

void main() {
  const diagnoser = StretchDiagnoser();
  final planner = speffzPlanner();

  const setup = ErrorCause.setupExecution;
  const algorithm = ErrorCause.algorithmExecution;
  const both = [setup, algorithm];

  // Il blocco della lettera R degli spigoli come quarti di giro: uno di setup
  // (posto 0), quindici dell'algoritmo (da 1 a 15, la T-perm con R2 come due
  // quarti) e uno di annullamento (posto 16).
  final edgeR = quarterTurns(planner.edgeSequence('R').cubeMoves);

  // Il blocco della lettera U degli angoli, della stessa forma: setup al posto
  // 0, algoritmo da 1 a 15, annullamento al 16.
  final cornerU = quarterTurns(planner.cornerSequence('U').cubeMoves);

  /// Le [moves] con quella al posto [index] sostituita da una di un'altra
  /// faccia.
  List<Move> replaced(List<Move> moves, int index) => [
    ...moves.sublist(0, index),
    Move(moves[index].face.opposite, moves[index].turn),
    ...moves.sublist(index + 1),
  ];

  /// Le [moves] senza quella al posto [index].
  List<Move> without(List<Move> moves, int index) => [
    ...moves.sublist(0, index),
    ...moves.sublist(index + 1),
  ];

  /// Le [moves] con una mossa di B inserita prima di quella al posto [index]
  /// (in fondo se [index] è la lunghezza): B non è in nessuno dei blocchi di
  /// prova.
  List<Move> withExtra(List<Move> moves, int index) => [
    ...moves.sublist(0, index),
    const Move(Face.back, Turn.clockwise),
    ...moves.sublist(index),
  ];

  List<ErrorCause> edge(String letter, List<Move> moves) => diagnoser.diagnose(
    planner: planner,
    kind: BlockKind.edge,
    letter: letter,
    moves: moves,
  );

  List<ErrorCause> corner(String letter, List<Move> moves) =>
      diagnoser.diagnose(
        planner: planner,
        kind: BlockKind.corner,
        letter: letter,
        moves: moves,
      );

  group('StretchDiagnoser: blocchi di prova', () {
    test('lo spigolo R ha un quarto di setup e quindici di algoritmo', () {
      expect(planner.setupMoves.edgeSetup('R')!.moves, hasLength(1));
      expect(edgeR, hasLength(17));
    });

    test("l'angolo U ha un quarto di setup e quindici di algoritmo", () {
      expect(planner.setupMoves.cornerSetup('U')!.moves, hasLength(1));
      expect(cornerU, hasLength(17));
    });
  });

  group('StretchDiagnoser: una mossa sbagliata', () {
    test('nel setup è un errore del setup', () {
      expect(edge('R', replaced(edgeR, 0)), [setup]);
    });

    test("nell'annullamento è un errore del setup", () {
      expect(edge('R', replaced(edgeR, 16)), [setup]);
    });

    test("nell'algoritmo è un errore dell'algoritmo", () {
      expect(edge('R', replaced(edgeR, 6)), [algorithm]);
    });

    test("a metà di un mezzo giro dell'algoritmo è dell'algoritmo", () {
      expect(edge('R', replaced(edgeR, 8)), [algorithm]);
    });

    test("nel setup e nell'algoritmo sono tutte e due le cause", () {
      expect(edge('R', replaced(replaced(edgeR, 0), 6)), both);
    });

    test("nel setup e nell'annullamento è solo del setup", () {
      expect(edge('R', replaced(replaced(edgeR, 0), 16)), [setup]);
    });

    test('negli angoli vale come per gli spigoli', () {
      expect(corner('U', replaced(cornerU, 0)), [setup]);
      expect(corner('U', replaced(cornerU, 16)), [setup]);
      expect(corner('U', replaced(cornerU, 5)), [algorithm]);
    });
  });

  group('StretchDiagnoser: una mossa mancante', () {
    test("nell'algoritmo è dell'algoritmo", () {
      expect(edge('R', without(edgeR, 6)), [algorithm]);
    });

    test('nel setup è del setup', () {
      expect(edge('R', without(edgeR, 0)), [setup]);
    });

    test("nell'annullamento è del setup", () {
      expect(edge('R', without(edgeR, 16)), [setup]);
    });

    test("una mossa mancante e una sbagliata nell'algoritmo e nel setup", () {
      expect(edge('R', replaced(without(edgeR, 6), 0)), both);
    });
  });

  group('StretchDiagnoser: una mossa in più', () {
    test("dentro l'algoritmo è dell'algoritmo", () {
      expect(edge('R', withExtra(edgeR, 8)), [algorithm]);
    });

    test("tra il setup e l'algoritmo può essere di uno dei due", () {
      expect(edge('R', withExtra(edgeR, 1)), both);
    });

    test("tra l'algoritmo e l'annullamento può essere di uno dei due", () {
      expect(edge('R', withExtra(edgeR, 16)), both);
    });

    test('prima e dopo il blocco non conta', () {
      final stretch = withExtra(withExtra(replaced(edgeR, 6), 0), 18);

      expect(stretch, hasLength(19));
      expect(edge('R', stretch), [algorithm]);
    });

    test('le mosse dei blocchi vicini attaccate al tratto non contano', () {
      final before = quarterTurns(planner.edgeSequence('K').cubeMoves);
      final after = quarterTurns(planner.cornerSequence('T').cubeMoves);

      expect(edge('R', [...before, ...replaced(edgeR, 6), ...after]), [
        algorithm,
      ]);
      expect(edge('R', [...before, ...replaced(edgeR, 0), ...after]), [setup]);
    });

    test('mosse in più solo ai bordi non dicono quale parte è sbagliata', () {
      expect(edge('R', withExtra(edgeR, 0)), both);
      expect(edge('R', withExtra(edgeR, 17)), both);
    });

    test("con un blocco senza setup l'errore è dell'algoritmo", () {
      final edgeD = quarterTurns(planner.edgeSequence('D').cubeMoves);

      expect(edgeD, hasLength(15));
      expect(edge('D', replaced(edgeD, 4)), [algorithm]);
      expect(edge('D', withExtra(edgeD, 7)), [algorithm]);
    });
  });

  group('StretchDiagnoser: casi particolari', () {
    test('un mezzo giro fatto con i due quarti antiorari non è un errore', () {
      final counterclockwise = quarterTurns(
        planner.edgeSequence('R').cubeMoves,
        half: Turn.counterclockwise,
      );

      expect(counterclockwise, isNot(edgeR));
      expect(edge('R', replaced(counterclockwise, 0)), [setup]);
    });

    test('un tratto uguale al blocco non dice quale parte è sbagliata', () {
      expect(edge('R', edgeR), both);
    });

    test('un tratto senza mosse manca di tutto il blocco', () {
      expect(edge('R', const []), both);
    });

    test("mosse che non c'entrano con il blocco sono di tutte e due", () {
      final unrelated = List.filled(10, const Move(Face.up, Turn.clockwise));

      expect(edge('R', unrelated), both);
    });

    test('una lettera del buffer non ha un blocco: tutte e due le cause', () {
      expect(planner.setupMoves.edgeSetup('B'), isNull);
      expect(edge('B', replaced(edgeR, 6)), both);
    });

    test("le cause sono nell'ordine di ErrorCause", () {
      final causes = edge('R', replaced(replaced(edgeR, 6), 0));

      expect(causes, [setup, algorithm]);
      expect(setup.index, lessThan(algorithm.index));
    });
  });

  group('StretchDiagnoser: spigoli con scorciatoie', () {
    // La J-perm di A come quarti di giro: tredici, tutti di algoritmo.
    final shortcut = quarterTurns(
      planner.edgeShortcutSequences('A').first.cubeMoves,
    );
    final whole = quarterTurns(planner.edgeSequence('A').cubeMoves);

    test('i blocchi di A hanno la forma attesa', () {
      expect(shortcut, hasLength(13));
      expect(whole, hasLength(25));
    });

    test("un errore nella scorciatoia è dell'algoritmo", () {
      expect(edge('A', replaced(shortcut, 4)), [algorithm]);
    });

    test('un errore nel setup del blocco intero è del setup', () {
      expect(edge('A', replaced(whole, 0)), [setup]);
    });

    test("un errore nell'algoritmo del blocco intero è dell'algoritmo", () {
      expect(edge('A', replaced(whole, 10)), [algorithm]);
    });
  });
}
