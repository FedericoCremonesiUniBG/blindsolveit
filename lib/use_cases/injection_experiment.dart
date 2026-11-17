import 'package:blindsolveit/entities/injected_solve.dart';
import 'package:blindsolveit/entities/injection_table.dart';
import 'package:blindsolveit/use_cases/error_injector.dart';
import 'package:blindsolveit/use_cases/solve_analyzer.dart';

/// Mette alla prova l'analisi: genera solve con un errore iniettato per ogni
/// scenario, le dà a [SolveAnalyzer] e conta in quante la causa simulata è
/// tra le ipotesi, e nel punto giusto.
///
/// I risultati vanno nella [InjectionTable], la base del capitolo di
/// valutazione. Con lo stesso seme dell'iniettore la tabella è sempre la
/// stessa.
///
/// È uno strumento di valutazione: non serve all'app.
final class InjectionExperiment {
  /// Crea l'esperimento. Senza [injector] ne usa uno con lo schema Speffz e
  /// numeri a caso. L'analisi legge le solve con le stesse setup moves del
  /// pianificatore dell'iniettore. [runsPerScenario] è il numero di solve per
  /// scenario; di ogni scenario si conservano al massimo [maxMisses] solve in
  /// cui la causa non è stata trovata.
  InjectionExperiment({
    ErrorInjector? injector,
    this.runsPerScenario = 50,
    this.maxMisses = 3,
  }) : injector = injector ?? ErrorInjector();

  /// L'iniettore che genera le solve.
  final ErrorInjector injector;

  /// Quante solve si generano per ogni scenario.
  final int runsPerScenario;

  /// Quante solve senza la causa giusta si conservano per ogni scenario.
  final int maxMisses;

  late final SolveAnalyzer _analyzer = SolveAnalyzer(
    setupMoves: injector.planner.setupMoves,
  );

  /// L'esito dell'analisi di [solve].
  InjectionTrial check(InjectedSolve solve) {
    final analysis = _analyzer.analyze(solve.toAttempt(injector.preferences));
    return InjectionTrial(solve, analysis.diagnosis!);
  }

  /// Genera e analizza le solve di ogni scenario e ne dà la tabella.
  ///
  /// Lancia [StateError] se uno scenario non si riesce a iniettare (vedi
  /// [ErrorInjector.inject]).
  InjectionTable run() {
    final rows = <InjectionRow>[];
    final misses = <InjectionTrial>[];
    for (final scenario in InjectionScenario.values) {
      final trials = [
        for (var i = 0; i < runsPerScenario; i++)
          check(injector.inject(scenario)),
      ];
      rows.add(InjectionRow.of(scenario.label, scenario.cause, trials));
      misses.addAll(trials.where((trial) => !trial.found).take(maxMisses));
    }
    return InjectionTable(scenarioRows: rows, misses: misses);
  }
}
