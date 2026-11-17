import 'dart:io';
import 'dart:math';

import 'package:blindsolveit/use_cases/error_injector.dart';
import 'package:blindsolveit/use_cases/injection_experiment.dart';

/// Stampa la tabella dei risultati dell'esperimento con gli errori iniettati
/// (vedi [InjectionExperiment]), per il capitolo di valutazione della tesi.
///
/// Uso: `dart run tool/injection_report.dart [solve per scenario] [seme]`.
/// Senza argomenti: 200 solve per scenario e seme 2026. Con lo stesso seme la
/// tabella è sempre la stessa.
void main(List<String> args) {
  final runs = args.isNotEmpty ? int.parse(args[0]) : 200;
  final seed = args.length > 1 ? int.parse(args[1]) : 2026;
  final clock = Stopwatch()..start();
  final table = InjectionExperiment(
    injector: ErrorInjector(random: Random(seed)),
    runsPerScenario: runs,
  ).run();
  stdout.writeln(table.toText());
  if (table.misses.isNotEmpty) {
    stdout.writeln('');
    stdout.writeln('Solve in cui la causa non è stata trovata:');
    for (final trial in table.misses) {
      stdout.writeln('- ${trial.solve.description}');
      stdout.writeln('  scenario: ${trial.solve.scenario.label}');
      stdout.writeln(
        '  ipotesi: '
        '${trial.diagnosis.causes.map((cause) => cause.name).join(', ')}',
      );
    }
  }
  stdout.writeln('');
  stdout.writeln(
    '$runs solve per scenario, seme $seed, '
    '${clock.elapsed.inSeconds} s di calcolo',
  );
}
