import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/use_cases/random_state_generator.dart';
import 'package:blindsolveit/use_cases/scramble_service.dart';

import '../fixtures/move_text.dart';

// Lo ScrambleService (card #47).
//
// Due tipi di prova. Con un solutore dato (un finto che risponde con la
// soluzione scelta dal test) si controlla il lavoro dello ScrambleService da
// solo: la stringa che passa al solutore, l'inversione della soluzione, i
// nuovi tentativi e gli errori. I valori attesi vengono da un modello fisico
// 3D in Python (la stringa di 54 caratteri) e dal solutore di Kociemba del
// pacchetto pip `kociemba` (la soluzione), diversi sia da cuber sia dal
// codice del progetto. Con cuber vero si controlla che lo scramble porti il
// cubo risolto proprio nello stato generato, e l'arbitro è `CubeState`.

/// Uno stato scelto dal test, con quello che ci si aspetta da lui.
typedef _Case = ({
  String name,
  CubeState state,
  String facelets,
  String solution,
  String scramble,
});

/// Il tempo massimo di un test con cuber: in `flutter test` cuber può essere
/// molto più lento che nell'app.
const _cuberTimeout = Timeout(Duration(minutes: 2));

/// Il secondo scramble di prova (11 mosse); il primo è `scrambleNotation`.
const _secondScramble = "D' L2 B U F2 R' D2 U' L B' R2";

/// Il cubo risolto, come stringa di Kociemba.
const _solvedFacelets =
    'UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB';

/// Gli stati di prova. La soluzione è quella del pacchetto `kociemba` e lo
/// scramble atteso è la sua inversa. La soluzione del secondo stato è 11
/// mosse, la prima è di 20 e ha tutti e tre i tipi di giro.
final _cases = <_Case>[
  (
    name: 'soluzione di 20 mosse',
    state: CubeState.solved.applyAll(readMoves(scrambleNotation)),
    facelets: 'LDLUULBRDLFFBRLRRLDFFDFLRFBDUURDUURBBBRULBFDFUFUDBLDBR',
    solution: "B' L' F D' L2 U' D B' U L U' R2 U' B2 R2 B2 L2 D2 R2 U",
    scramble: "U' R2 D2 L2 B2 R2 B2 U R2 U L' U' B D' U L2 D F' L B",
  ),
  (
    name: 'soluzione di 11 mosse',
    state: CubeState.solved.applyAll(readMoves(_secondScramble)),
    facelets: 'FLFBUUUURULDLRBURRFFBDFDDFBLLLFDDLBDUULULFBRFRBRRBRBDD',
    solution: "R2 B L' U D2 R F2 U' B' L2 D",
    scramble: _secondScramble,
  ),
];

/// Un generatore di stati finto: dà uno dopo l'altro gli stati scelti dal
/// test e conta quante volte è stato chiamato.
class _FakeStates {
  _FakeStates(this._states);

  final List<CubeState> _states;

  int calls = 0;

  CubeState next() => _states[calls++];
}

/// Un solutore finto: annota le stringhe che riceve e risponde, una dopo
/// l'altra, con le risposte scelte dal test.
class _FakeSolver {
  _FakeSolver(this._answers);

  final List<String?> _answers;

  /// Le stringhe ricevute, nell'ordine.
  final List<String> received = [];

  Future<String?> solve(String facelets) async {
    received.add(facelets);
    return _answers[received.length - 1];
  }
}

void main() {
  group('ScrambleService con un solutore dato', () {
    for (final testCase in _cases) {
      group(testCase.name, () {
        late _FakeSolver solver;
        late ScrambleService service;

        setUp(() {
          solver = _FakeSolver([testCase.solution]);
          service = ScrambleService(
            generateState: _FakeStates([testCase.state]).next,
            solver: solver.solve,
          );
        });

        test('passa al solutore la stringa di Kociemba dello stato', () async {
          await service.randomScramble();

          expect(solver.received, [testCase.facelets]);
        });

        test('è la soluzione al contrario, con le mosse invertite', () async {
          final scramble = await service.randomScramble();

          expect(scramble, readMoves(testCase.scramble));
        });

        test('applicato al cubo risolto dà lo stato generato', () async {
          final scramble = await service.randomScramble();

          expect(CubeState.solved.applyAll(scramble), testCase.state);
        });
      });
    }

    test('con la soluzione vuota dà lo scramble vuoto', () async {
      final solver = _FakeSolver(['']);
      final service = ScrambleService(
        generateState: _FakeStates([CubeState.solved]).next,
        solver: solver.solve,
      );

      final scramble = await service.randomScramble();

      expect(solver.received, [_solvedFacelets]);
      expect(scramble, isEmpty);
    });

    test('senza soluzione estrae un nuovo stato e riprova', () async {
      final states = _FakeStates([_cases[0].state, _cases[1].state]);
      final solver = _FakeSolver([null, _cases[1].solution]);
      final service = ScrambleService(
        generateState: states.next,
        solver: solver.solve,
      );

      final scramble = await service.randomScramble();

      expect(solver.received, [_cases[0].facelets, _cases[1].facelets]);
      expect(states.calls, 2);
      expect(scramble, readMoves(_cases[1].scramble));
    });

    test('senza soluzione in tutti i tentativi lancia StateError', () async {
      final states = _FakeStates(
        List.filled(ScrambleService.maxAttempts, _cases[0].state),
      );
      final solver = _FakeSolver(
        List.filled(ScrambleService.maxAttempts, null),
      );
      final service = ScrambleService(
        generateState: states.next,
        solver: solver.solve,
      );

      await expectLater(service.randomScramble(), throwsStateError);

      expect(states.calls, ScrambleService.maxAttempts);
      expect(solver.received, hasLength(ScrambleService.maxAttempts));
    });

    test('una soluzione che non si legge lancia una FormatException', () async {
      final solver = _FakeSolver(['R Q U']);
      final service = ScrambleService(
        generateState: _FakeStates([_cases[0].state]).next,
        solver: solver.solve,
      );

      await expectLater(service.randomScramble(), throwsFormatException);

      expect(solver.received, hasLength(1));
    });

    for (final solution in ['R x', 'R Uw', 'R M', 'R u']) {
      test('la soluzione "$solution" ha mosse non di faccia: errore', () async {
        final service = ScrambleService(
          generateState: _FakeStates([_cases[0].state]).next,
          solver: _FakeSolver([solution]).solve,
        );

        await expectLater(service.randomScramble(), throwsFormatException);
      });
    }
  });

  group('ScrambleService con cuber', () {
    test('solveFacelets risolve lo stato', () {
      final testCase = _cases[0];

      final solution = solveFacelets(testCase.facelets);

      expect(solution, isNotNull);
      final moves = readMoves(solution!);
      expect(moves.length, lessThanOrEqualTo(25));
      expect(testCase.state.applyAll(moves), CubeState.solved);
    }, timeout: _cuberTimeout);

    test('solveFaceletsInIsolate risolve lo stato', () async {
      final testCase = _cases[1];

      final solution = await solveFaceletsInIsolate(testCase.facelets);

      expect(solution, isNotNull);
      expect(testCase.state.applyAll(readMoves(solution!)), CubeState.solved);
    }, timeout: _cuberTimeout);

    test('lo scramble porta il cubo risolto nello stato generato', () async {
      final expected = RandomStateGenerator(random: Random(47)).generate();
      final service = ScrambleService(
        generateState: RandomStateGenerator(random: Random(47)).generate,
      );

      final scramble = await service.randomScramble();

      expect(scramble.length, inInclusiveRange(10, 25));
      expect(CubeState.solved.applyAll(scramble), expected);
    }, timeout: _cuberTimeout);

    test('senza argomenti usa un generatore e un solutore propri', () async {
      final scramble = await ScrambleService().randomScramble();

      expect(scramble.length, inInclusiveRange(10, 25));
      expect(CubeState.solved.applyAll(scramble), isNot(CubeState.solved));
    }, timeout: _cuberTimeout);
  });
}
