import 'dart:math';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/injected_solve.dart';
import 'package:blindsolveit/entities/injection_table.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/use_cases/error_injector.dart';
import 'package:blindsolveit/use_cases/injection_experiment.dart';

/// Un esperimento con [runs] solve per scenario e il [seed] dell'iniettore.
InjectionExperiment _experiment({
  required int runs,
  required int seed,
  int maxMisses = 2,
}) => InjectionExperiment(
  injector: ErrorInjector(random: Random(seed)),
  runsPerScenario: runs,
  maxMisses: maxMisses,
);

void main() {
  group('InjectionExperiment', () {
    late InjectionTable table;

    setUpAll(() {
      table = _experiment(runs: 10, seed: 5).run();
    });

    test('la tabella ha una riga per scenario, nel loro ordine', () {
      expect(
        [for (final row in table.scenarioRows) row.name],
        [for (final scenario in InjectionScenario.values) scenario.label],
      );
      expect(
        [for (final row in table.scenarioRows) row.cause],
        [for (final scenario in InjectionScenario.values) scenario.cause],
      );
    });

    test('ogni scenario ha le solve richieste', () {
      expect(table.scenarioRows.map((row) => row.runs), everyElement(10));
      expect(table.total.runs, 10 * InjectionScenario.values.length);
    });

    test('i numeri di una riga sono coerenti', () {
      for (final row in table.scenarioRows) {
        expect(row.found, lessThanOrEqualTo(row.runs), reason: row.name);
        expect(row.located, lessThanOrEqualTo(row.found), reason: row.name);
        expect(row.causeTotal, greaterThanOrEqualTo(row.found));
      }
    });

    test('ogni causa dei requisiti ha la sua riga', () {
      expect([for (final row in table.causeRows) row.cause], ErrorCause.values);
    });

    test('le lettere sbagliate hanno tre cause per ipotesi', () {
      final wrongLetter = table.scenarioRows.firstWhere(
        (row) => row.name == InjectionScenario.memoWrongLetter.label,
      );

      expect(wrongLetter.averageCauses, 3);
    });

    test('lettere, cicli e parità sono ritrovati in ogni solve', () {
      final exact = {
        InjectionScenario.memoWrongLetter,
        InjectionScenario.recallSimilarLetter,
        InjectionScenario.recallLostLetter,
        InjectionScenario.wrongSetupLetter,
        InjectionScenario.forgottenCycle,
        InjectionScenario.parityForgotten,
        InjectionScenario.parityUnneeded,
        InjectionScenario.parityMisplaced,
      };

      for (final scenario in exact) {
        final row = table.scenarioRows.firstWhere(
          (row) => row.name == scenario.label,
        );

        expect(row.found, row.runs, reason: scenario.name);
      }
    });

    test('la parità dimenticata si trova anche nel punto giusto', () {
      final row = table.scenarioRows.firstWhere(
        (row) => row.name == InjectionScenario.parityForgotten.label,
      );

      expect(row.located, greaterThan(0));
    });

    test('la parità nel posto sbagliato si trova sempre nel suo blocco', () {
      final row = table.scenarioRows.firstWhere(
        (row) => row.name == InjectionScenario.parityMisplaced.label,
      );

      expect(row.located, row.runs);
      expect(row.averageCauses, 1);
    });

    test('le solve senza la causa giusta sono poche e sono davvero tali', () {
      expect(
        table.misses.length,
        lessThanOrEqualTo(2 * InjectionScenario.values.length),
      );
      for (final trial in table.misses) {
        expect(trial.found, isFalse, reason: trial.toString());
      }
    });

    test('con lo stesso seme la tabella è sempre la stessa', () {
      final first = _experiment(runs: 2, seed: 3).run();
      final second = _experiment(runs: 2, seed: 3).run();

      expect(second.toText(), first.toText());
    });

    test('con zero solve per scenario la tabella è vuota di solve', () {
      final empty = _experiment(runs: 0, seed: 1).run();

      expect(empty.total.runs, 0);
      expect(empty.misses, isEmpty);
    });
  });

  group('InjectionExperiment.check', () {
    test("l'analisi di una parità dimenticata dà solo quella causa", () {
      final experiment = _experiment(runs: 1, seed: 7);
      final solve = experiment.injector.inject(
        InjectionScenario.parityForgotten,
      );

      final trial = experiment.check(solve);

      expect(trial.solve, same(solve));
      expect(trial.found, isTrue);
      expect(trial.diagnosis.causes, [ErrorCause.parityError]);
      expect(trial.causeCount, 1);
    });

    test('una lettera sbagliata dà memo, richiamo e setup', () {
      final experiment = _experiment(runs: 1, seed: 7);
      final solve = experiment.injector.inject(
        InjectionScenario.wrongSetupLetter,
      );

      final trial = experiment.check(solve);

      expect(trial.diagnosis.causes, [
        ErrorCause.memo,
        ErrorCause.recall,
        ErrorCause.wrongSetup,
      ]);
    });
  });
}
