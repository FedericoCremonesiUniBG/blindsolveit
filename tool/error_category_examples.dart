import 'dart:io';
import 'dart:math';

import 'package:blindsolveit/entities/injected_solve.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/use_cases/error_injector.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

/// Gli scramble su cui si cercano gli esempi, nell'ordine in cui si provano.
/// Il primo ha le lettere degli spigoli in numero pari, quindi la parità non
/// serve. Il secondo le ha in numero dispari, quindi la parità serve: è
/// necessario per gli scenari di parità dimenticata o messa nel posto
/// sbagliato, che sul primo non si possono iniettare.
const _scrambles = <String, String>{
  'scramble senza parità (10 lettere di spigoli)':
      "B2 L2 R2 U' B2 U2 B2 U' B2 U' F' D' B' D2 U L' B2 U' B'",
  'scramble con parità (13 lettere di spigoli)':
      "U' B2 L2 U' F2 L2 F2 R2 D2 L2 R F U' F' U' R D' F2 L2 B U'",
};

/// Quanti semi si provano al massimo, per ogni scenario e scramble, prima di
/// passare allo scramble dopo.
const _maxSeeds = 200;

/// Stampa, per ogni scenario di errore, una solve di esempio e le ipotesi che
/// `SolveAnalyzer` (lo stesso dell'app) ne ricava.
///
/// Uso: `dart run tool/error_category_examples.dart`. Con gli stessi semi
/// l'output è sempre lo stesso. È uno strumento di sviluppo: non fa parte
/// dell'app.
void main() {
  final base = ErrorInjector();
  final analyzer = SolveAnalyzer(setupMoves: base.planner.setupMoves);
  for (final scenario in InjectionScenario.values) {
    stdout.writeln('== ${scenario.cause.name} / ${scenario.label}');
    final found = _find(scenario);
    if (found == null) {
      stdout.writeln('   nessuno scramble adatto');
      stdout.writeln();
      continue;
    }
    final (scrambleName, solve) = found;
    final analysis = analyzer.analyze(solve.toAttempt(base.preferences));
    final letters = analysis.letters!;
    final damaged = solve.moves.sublist(solve.firstMove, solve.endMove);
    stdout.writeln('   scramble: $scrambleName');
    stdout.writeln('   errore iniettato: ${solve.description}');
    stdout.writeln(
      '   mosse del blocco danneggiato '
      '(posti ${solve.firstMove}-${solve.endMove}, il primo è lo 0): '
      '${damaged.join(' ')}',
    );
    stdout.writeln('   esito: ${analysis.result.outcome.name}');
    stdout.writeln(
      '   spigoli eseguiti: ${_lettersOf(letters.edges.observed)}'
      ' | memo più vicina: ${letters.edges.expected.join(' ')}'
      ' | distanza ${letters.edges.distance}',
    );
    stdout.writeln(
      '   angoli eseguiti: ${_lettersOf(letters.corners.observed)}'
      ' | memo più vicina: ${letters.corners.expected.join(' ')}'
      ' | distanza ${letters.corners.distance}',
    );
    stdout.writeln(
      '   parità: serve ${letters.parityExpected}, '
      'eseguita ${letters.parityPerformed} volte',
    );
    for (final hypothesis in analysis.diagnosis!.hypotheses) {
      stdout.writeln(
        '   ipotesi: ${hypothesis.cause.name}, ${hypothesis.point}',
      );
    }
    stdout.writeln();
  }
}

/// La prima solve con l'errore di [scenario] che si riesce a iniettare, con il
/// nome dello scramble usato, o null se nessuno degli scramble va bene.
(String, InjectedSolve)? _find(InjectionScenario scenario) {
  for (final entry in _scrambles.entries) {
    final scramble = MoveSequence.parse(entry.value).cubeMoves;
    for (var seed = 0; seed < _maxSeeds; seed++) {
      final solve = ErrorInjector(random: Random(seed))
          .injectInto(scramble, scenario);
      if (solve != null) {
        return (entry.key, solve);
      }
    }
  }
  return null;
}

/// Le lettere di [items] separate da uno spazio, con un punto interrogativo
/// per i tratti non riconosciuti.
String _lettersOf(List<ObservedLetter> items) =>
    items.map((item) => item.letter ?? '?').join(' ');
