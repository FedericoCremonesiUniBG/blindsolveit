import 'dart:math';

import 'package:blindsolveit/entities/injected_solve.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

/// L'esito dell'analisi di una solve con un errore iniettato: la causa
/// simulata è tra le ipotesi, e nel punto giusto?
final class InjectionTrial {
  /// Crea l'esito dell'analisi di [solve], che ha dato la [diagnosis].
  const InjectionTrial(this.solve, this.diagnosis);

  /// La solve con l'errore iniettato.
  final InjectedSolve solve;

  /// La diagnosi che l'analisi ne ha ricavato.
  final SolveDiagnosis diagnosis;

  /// Vero se la causa iniettata è tra le cause delle ipotesi.
  bool get found => diagnosis.causes.contains(solve.cause);

  /// Vero se una ipotesi con la causa iniettata è anche nel punto
  /// dell'errore (vedi [InjectedSolve.isLocatedBy]). Implica [found].
  bool get isLocated => diagnosis
      .hypothesesFor(solve.cause)
      .any((hypothesis) => solve.isLocatedBy(hypothesis.point));

  /// Quante cause diverse hanno le ipotesi: 1 vuol dire che l'analisi ha
  /// individuato una sola causa, di più che le mosse ne ammettono varie.
  int get causeCount => diagnosis.causes.length;

  @override
  String toString() =>
      'InjectionTrial(${solve.scenario.name}, '
      '${found ? 'causa trovata' : 'causa non trovata'}, ipotesi: '
      '${diagnosis.causes.map((cause) => cause.name).join(', ')})';
}

/// Una riga della tabella dei risultati: quante solve con l'errore iniettato
/// sono state analizzate e in quante la causa è stata ritrovata.
final class InjectionRow {
  /// Crea una riga. [cause] è null per la riga del totale.
  const InjectionRow({
    required this.name,
    required this.cause,
    required this.runs,
    required this.found,
    required this.located,
    required this.causeTotal,
  });

  /// La riga di [name] e [cause] che somma gli esiti di [trials].
  factory InjectionRow.of(
    String name,
    ErrorCause? cause,
    Iterable<InjectionTrial> trials,
  ) {
    var runs = 0;
    var found = 0;
    var located = 0;
    var causeTotal = 0;
    for (final trial in trials) {
      runs++;
      found += trial.found ? 1 : 0;
      located += trial.isLocated ? 1 : 0;
      causeTotal += trial.causeCount;
    }
    return InjectionRow(
      name: name,
      cause: cause,
      runs: runs,
      found: found,
      located: located,
      causeTotal: causeTotal,
    );
  }

  /// La riga di [name] e [cause] che somma le [rows].
  factory InjectionRow.total(
    String name,
    ErrorCause? cause,
    Iterable<InjectionRow> rows,
  ) => InjectionRow(
    name: name,
    cause: cause,
    runs: rows.fold(0, (total, row) => total + row.runs),
    found: rows.fold(0, (total, row) => total + row.found),
    located: rows.fold(0, (total, row) => total + row.located),
    causeTotal: rows.fold(0, (total, row) => total + row.causeTotal),
  );

  /// Il nome della riga: lo scenario, o la causa.
  final String name;

  /// La causa simulata, o null per il totale.
  final ErrorCause? cause;

  /// Quante solve sono state analizzate.
  final int runs;

  /// In quante la causa iniettata è tra le ipotesi.
  final int found;

  /// In quante c'è anche nel punto giusto.
  final int located;

  /// La somma, sulle solve, delle cause diverse delle ipotesi.
  final int causeTotal;

  /// La media delle cause diverse per solve: 1 vuol dire una sola causa per
  /// ogni solve, 3 per le lettere sbagliate (memo, richiamo, setup).
  double get averageCauses => runs == 0 ? 0 : causeTotal / runs;
}

/// La tabella dei risultati dell'esperimento: una riga per scenario, quelle
/// per causa che le sommano e le solve in cui la causa non è stata trovata.
final class InjectionTable {
  /// Crea la tabella. Le liste si copiano e non si possono modificare.
  InjectionTable({
    required Iterable<InjectionRow> scenarioRows,
    Iterable<InjectionTrial> misses = const [],
  }) : scenarioRows = List<InjectionRow>.unmodifiable(scenarioRows),
       misses = List<InjectionTrial>.unmodifiable(misses);

  /// Una riga per scenario, nell'ordine in cui sono stati provati.
  final List<InjectionRow> scenarioRows;

  /// Alcune solve in cui la causa iniettata non è tra le ipotesi: servono a
  /// capire i limiti dell'analisi.
  final List<InjectionTrial> misses;

  /// Il nome di [cause] nella tabella.
  static String causeName(ErrorCause cause) => switch (cause) {
    ErrorCause.memo => 'Memorizzazione',
    ErrorCause.forgottenPieces => 'Dimenticanza di pezzi',
    ErrorCause.recall => 'Richiamo',
    ErrorCause.wrongSetup => 'Setup sbagliato',
    ErrorCause.parityError => 'Errore sulla parità',
    ErrorCause.setupExecution => 'Esecuzione del setup',
    ErrorCause.algorithmExecution => "Esecuzione dell'algoritmo",
  };

  /// Una riga per causa, nell'ordine di [ErrorCause]: somma gli scenari che
  /// la simulano. Mancano le cause senza scenari nella tabella.
  List<InjectionRow> get causeRows => [
    for (final cause in ErrorCause.values)
      if (scenarioRows.any((row) => row.cause == cause))
        InjectionRow.total(causeName(cause), cause, [
          for (final row in scenarioRows)
            if (row.cause == cause) row,
        ]),
  ];

  /// Il totale di tutte le solve.
  InjectionRow get total => InjectionRow.total('Totale', null, scenarioRows);

  /// La tabella in testo: le righe per scenario, quelle per causa e il
  /// totale, con le colonne allineate.
  String toText() {
    final all = total;
    return [
      'Per scenario',
      _format('Scenario', scenarioRows),
      '',
      'Per causa',
      _format('Causa', causeRows),
      '',
      'Totale: ${all.runs} iniezioni, '
          'causa trovata ${_cell(all.found, all.runs)}, '
          'punto trovato ${_cell(all.located, all.runs)}',
    ].join('\n');
  }

  static String _format(String first, List<InjectionRow> rows) {
    final header = [
      first,
      'Iniezioni',
      'Causa trovata',
      'Punto trovato',
      'Cause per solve',
    ];
    final body = [
      for (final row in rows)
        [
          row.name,
          '${row.runs}',
          _cell(row.found, row.runs),
          _cell(row.located, row.runs),
          row.averageCauses.toStringAsFixed(1).replaceAll('.', ','),
        ],
    ];
    final widths = [
      for (var column = 0; column < header.length; column++)
        [header, ...body].map((cells) => cells[column].length).reduce(max),
    ];
    String line(List<String> cells) => [
      for (var column = 0; column < cells.length; column++)
        column == 0
            ? cells[column].padRight(widths[column])
            : cells[column].padLeft(widths[column]),
    ].join('  ');
    return [
      line(header),
      '-' * line(header).length,
      for (final cells in body) line(cells),
    ].join('\n');
  }

  /// "[part] ([percentuale]%)" di [whole].
  static String _cell(int part, int whole) {
    final percent = whole == 0 ? '-' : '${(100 * part / whole).round()}%';
    return '$part ($percent)';
  }
}
