import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/use_cases/random_state_generator.dart';
import 'package:blindsolveit/use_cases/scramble_service.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

import '../fixtures/move_text.dart';

// Il test chiave di F4 (card #48): per qualsiasi scramble, eseguire il piano
// che il SolutionPlanner ricava dallo stato risolve il cubo.
//
// Il piano è quello di Old Pochmann. Le memo si fanno prima di eseguire
// qualsiasi cosa, sullo stato di partenza. Poi si eseguono, una dopo l'altra,
// le sequenze delle lettere degli spigoli (setup, T-perm, annullamento del
// setup), la parità se le lettere sono in numero dispari e le sequenze delle
// lettere degli angoli (setup, Y-perm ridotta, annullamento).
//
// Il test non conosce né le lettere né le mosse attese: guarda solo che alla
// fine il cubo sia risolto. Per questo vale per qualsiasi stato, e lo si prova
// su un campione grande:
// - 1000 stati scelti a caso dal RandomStateGenerator (card #46) con un seme
//   fisso, uno ogni volta con il cubo tenuto in una delle 24 orientazioni, a
//   rotazione. Uno scramble è un modo di arrivare a uno stato, e lo
//   ScrambleService (card #47) sceglie lo stato proprio con quel generatore:
//   provare gli stati è provare gli scramble, senza aspettare il solutore;
// - scramble veri dello ScrambleService, con cuber, su un campione più
//   piccolo perché cuber in `flutter test` è molto più lento che nell'app.
//
// Il piano ha più varianti, e il test le prova tutte: le scorciatoie al posto
// della T-perm per le lettere che ne hanno (due per A, una per C) e i due
// algoritmi di parità.
//
// Lo stesso controllo è stato rifatto prima in Python, con la logica del
// pianificatore tradotta dal codice Dart e le sequenze eseguite sul cubo (e,
// su un campione, sul modello fisico 3D indipendente): 1000 stati, 24
// orientazioni, 5 varianti, nessun errore.

/// Quanti stati casuali si provano nel campione grande.
const _stateCount = 1000;

/// Quanti scramble dello ScrambleService si provano con cuber.
const _scrambleCount = 100;

/// Il tempo massimo dei test sul campione grande.
const _sampleTimeout = Timeout(Duration(minutes: 2));

/// Il tempo massimo del test con cuber: in `flutter test` cuber può essere
/// molto più lento che nell'app.
const _cuberTimeout = Timeout(Duration(minutes: 10));

/// Una variante del piano: quale scorciatoia usare per le lettere che ne hanno
/// (`null`: nessuna, sempre la T-perm con il setup) e quale algoritmo di
/// parità.
typedef _Variant = ({String name, int? shortcut, int parity});

const _variants = <_Variant>[
  (name: 'T-perm e prima parità', shortcut: null, parity: 0),
  (name: 'T-perm e seconda parità', shortcut: null, parity: 1),
  (name: 'prima scorciatoia e prima parità', shortcut: 0, parity: 0),
  (name: 'seconda scorciatoia e prima parità', shortcut: 1, parity: 0),
  (name: 'seconda scorciatoia e seconda parità', shortcut: 1, parity: 1),
];

/// Il piano eseguito su uno stato: lo stato alla fine e quello che l'ha
/// prodotto.
typedef _PlanRun = ({
  CubeState end,
  List<String> edgeLetters,
  List<String> cornerLetters,
  bool parity,
});

/// Uno stato di prova scritto come scramble, con il suo bisogno di parità: un
/// quarto di giro cambia la parità degli spigoli, un mezzo giro no.
typedef _KnownState = ({String scramble, bool parity});

const _knownStates = <_KnownState>[
  // Il cubo risolto: memo vuote, niente da eseguire.
  (scramble: '', parity: false),
  // Un quarto di giro: parità dispari.
  (scramble: 'R', parity: true),
  // Lo scramble di 12 mosse usato altrove: 8 quarti di giro, parità pari.
  (scramble: scrambleNotation, parity: false),
  // La T-perm: 13 quarti di giro, parità dispari.
  (scramble: tPermNotation, parity: true),
];

/// Un pianificatore per ognuna delle 24 orientazioni, nell'ordine di
/// [Orientation.all].
List<SolutionPlanner> _planners() => [
  for (final held in Orientation.all)
    SolutionPlanner(scheme: LetterScheme.speffz, orientation: held),
];

/// La sequenza della [letter] degli spigoli: la scorciatoia numero [shortcut]
/// se la lettera ce l'ha, altrimenti il setup con la T-perm.
MoveSequence _edgeStep(SolutionPlanner planner, String letter, int? shortcut) {
  if (shortcut != null) {
    final shortcuts = planner.edgeShortcutSequences(letter);
    if (shortcut < shortcuts.length) {
      return shortcuts[shortcut];
    }
  }
  return planner.edgeSequence(letter);
}

/// Fa il piano di [state] con [planner] e lo esegue: gli spigoli, la parità se
/// serve e gli angoli, tutto nella forma del cubo.
_PlanRun _runPlan(SolutionPlanner planner, CubeState state, _Variant variant) {
  final edgeLetters = planner.edgeMemo(state);
  final cornerLetters = planner.cornerMemo(state);
  final parity = planner.needsParity(state);
  final moves = <Move>[
    for (final letter in edgeLetters)
      ..._edgeStep(planner, letter, variant.shortcut).cubeMoves,
    if (parity) ...planner.paritySequences()[variant.parity].cubeMoves,
    for (final letter in cornerLetters)
      ...planner.cornerSequence(letter).cubeMoves,
  ];
  return (
    end: state.applyAll(moves),
    edgeLetters: edgeLetters,
    cornerLetters: cornerLetters,
    parity: parity,
  );
}

/// Controlla che il piano di [state] risolva il cubo. [where] dice di quale
/// caso si tratta, per il messaggio di errore.
void _expectSolves(
  SolutionPlanner planner,
  CubeState state,
  _Variant variant,
  String where,
) {
  final run = _runPlan(planner, state, variant);
  final reason =
      '$where, ${variant.name}, memo spigoli ${run.edgeLetters.join()}, '
      'memo angoli ${run.cornerLetters.join()}, parità ${run.parity}';

  expect(run.end, CubeState.solved, reason: reason);
  // Con la parità dispari anche le lettere sono in numero dispari, e il
  // contrario: è la regola su cui si basa il piano.
  expect(run.edgeLetters.length.isOdd, run.parity, reason: reason);
  expect(run.cornerLetters.length.isOdd, run.parity, reason: reason);
}

void main() {
  group('il piano risolve il cubo', () {
    for (final known in _knownStates) {
      test('scramble "${known.scramble}" in ogni orientazione e variante', () {
        final state = CubeState.solved.applyAll(readMoves(known.scramble));

        for (final planner in _planners()) {
          expect(planner.needsParity(state), known.parity);
          for (final variant in _variants) {
            _expectSolves(
              planner,
              state,
              variant,
              'cubo tenuto come ${planner.orientation}',
            );
          }
        }
      });
    }

    for (final variant in _variants) {
      test('$_stateCount stati casuali: ${variant.name}', () {
        final generator = RandomStateGenerator(random: Random(48));
        final planners = _planners();

        for (var i = 0; i < _stateCount; i++) {
          final planner = planners[i % planners.length];
          _expectSolves(
            planner,
            generator.generate(),
            variant,
            'stato $i, cubo tenuto come ${planner.orientation}',
          );
        }
      }, timeout: _sampleTimeout);
    }

    test('il campione ha stati con la parità e stati senza', () {
      // Metà degli stati ha la parità: il numero di quelli che l'hanno ha
      // media 500 e deviazione standard circa 16, quindi stare tra 400 e 600
      // è sicuro per il seme fisso. Se il campione fosse tutto da una parte,
      // gli altri test non proverebbero la parità o non proverebbero il suo
      // contrario.
      final generator = RandomStateGenerator(random: Random(48));
      final planner = SolutionPlanner(
        scheme: LetterScheme.speffz,
        orientation: Orientation.standard,
      );

      final withParity = [
        for (var i = 0; i < _stateCount; i++)
          planner.needsParity(generator.generate()),
      ].where((parity) => parity).length;

      expect(withParity, inInclusiveRange(400, 600));
    });

    test('$_scrambleCount scramble dello ScrambleService, con cuber', () async {
      final generator = RandomStateGenerator(random: Random(48));
      // Il solutore gira qui e non in un isolate nuovo a ogni scramble: così
      // le tabelle di cuber si preparano una volta sola.
      final service = ScrambleService(
        generateState: generator.generate,
        solver: (facelets) async => solveFacelets(facelets),
      );
      final planners = _planners();

      for (var i = 0; i < _scrambleCount; i++) {
        final scramble = await service.randomScramble();
        final planner = planners[i % planners.length];

        _expectSolves(
          planner,
          CubeState.solved.applyAll(scramble),
          _variants.first,
          'scramble $i (${scramble.join(' ')}), '
          'cubo tenuto come ${planner.orientation}',
        );
      }
    }, timeout: _cuberTimeout);
  });
}
