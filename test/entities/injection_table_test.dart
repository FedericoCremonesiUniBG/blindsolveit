import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/injected_solve.dart';
import 'package:blindsolveit/entities/injection_table.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

/// Una solve di 30 mosse con l'errore alle mosse da 10 a 20 degli spigoli.
InjectedSolve _solve(InjectionScenario scenario) => InjectedSolve(
  scenario: scenario,
  scramble: const [Move(Face.front, Turn.half)],
  moves: [
    for (var i = 0; i < 30; i++)
      Move(Face.values[i % Face.values.length], Turn.clockwise),
  ],
  kind: BlockKind.edge,
  firstMove: 10,
  endMove: 20,
  description: 'descrizione',
);

/// Un'ipotesi con la [cause] negli spigoli, alle mosse da [first] a [end].
ErrorHypothesis _hypothesis(
  ErrorCause cause, {
  int first = 10,
  int end = 20,
  BlockKind kind = BlockKind.edge,
}) => ErrorHypothesis(
  cause,
  ErrorPoint(kind: kind, firstMove: first, endMove: end),
);

InjectionTrial _trial(
  InjectionScenario scenario,
  List<ErrorHypothesis> hypotheses,
) => InjectionTrial(
  _solve(scenario),
  SolveDiagnosis(outcome: Outcome.dnf, hypotheses: hypotheses),
);

/// Una riga con i numeri dati: le solve analizzate, quelle con la causa
/// trovata, quelle con il punto trovato e la somma delle cause diverse.
InjectionRow _row(
  String name,
  ErrorCause cause,
  int runs,
  int found,
  int located,
  int causeTotal,
) => InjectionRow(
  name: name,
  cause: cause,
  runs: runs,
  found: found,
  located: located,
  causeTotal: causeTotal,
);

void main() {
  group('InjectionTrial', () {
    test('la causa è trovata se è tra le ipotesi, nel punto giusto', () {
      final trial = _trial(InjectionScenario.memoWrongLetter, [
        _hypothesis(ErrorCause.memo),
        _hypothesis(ErrorCause.recall),
        _hypothesis(ErrorCause.wrongSetup),
      ]);

      expect(trial.found, isTrue);
      expect(trial.isLocated, isTrue);
      expect(trial.causeCount, 3);
    });

    test('un punto più largo, con i blocchi vicini, è comunque giusto', () {
      final trial = _trial(InjectionScenario.memoWrongLetter, [
        _hypothesis(ErrorCause.memo, first: 0, end: 30),
      ]);

      expect(trial.isLocated, isTrue);
    });

    test("la causa non è trovata se le ipotesi sono d'altro tipo", () {
      final trial = _trial(InjectionScenario.memoWrongLetter, [
        _hypothesis(ErrorCause.algorithmExecution),
      ]);

      expect(trial.found, isFalse);
      expect(trial.isLocated, isFalse);
      expect(trial.causeCount, 1);
    });

    test('la causa può essere trovata ma in un altro punto', () {
      final trial = _trial(InjectionScenario.memoWrongLetter, [
        _hypothesis(ErrorCause.memo, first: 25, end: 28),
      ]);

      expect(trial.found, isTrue);
      expect(trial.isLocated, isFalse);
    });

    test('la causa giusta in un altro tipo di blocco non è nel punto', () {
      final trial = _trial(InjectionScenario.memoWrongLetter, [
        _hypothesis(ErrorCause.memo, kind: BlockKind.corner),
      ]);

      expect(trial.found, isTrue);
      expect(trial.isLocated, isFalse);
    });

    test('senza ipotesi non ci sono cause', () {
      final trial = _trial(InjectionScenario.forgottenCycle, const []);

      expect(trial.found, isFalse);
      expect(trial.isLocated, isFalse);
      expect(trial.causeCount, 0);
    });

    test('più ipotesi con la stessa causa sono una causa sola', () {
      final trial = _trial(InjectionScenario.setupWrongMove, [
        _hypothesis(ErrorCause.setupExecution),
        _hypothesis(ErrorCause.setupExecution, first: 25, end: 28),
      ]);

      expect(trial.causeCount, 1);
    });

    test('racconta lo scenario e le cause delle ipotesi', () {
      final trial = _trial(InjectionScenario.memoWrongLetter, [
        _hypothesis(ErrorCause.memo),
        _hypothesis(ErrorCause.recall),
      ]);

      expect(trial.toString(), contains('memoWrongLetter'));
      expect(trial.toString(), contains('memo, recall'));
    });
  });

  group('InjectionRow', () {
    test('somma gli esiti delle solve analizzate', () {
      final row = InjectionRow.of('riga', ErrorCause.memo, [
        _trial(InjectionScenario.memoWrongLetter, [
          _hypothesis(ErrorCause.memo),
          _hypothesis(ErrorCause.recall),
          _hypothesis(ErrorCause.wrongSetup),
        ]),
        _trial(InjectionScenario.memoWrongLetter, [
          _hypothesis(ErrorCause.memo, first: 25, end: 28),
        ]),
        _trial(InjectionScenario.memoWrongLetter, [
          _hypothesis(ErrorCause.recall),
          _hypothesis(ErrorCause.wrongSetup),
        ]),
      ]);

      expect(row.name, 'riga');
      expect(row.cause, ErrorCause.memo);
      expect(row.runs, 3);
      expect(row.found, 2);
      expect(row.located, 1);
      expect(row.causeTotal, 6);
      expect(row.averageCauses, 2.0);
    });

    test('senza solve i numeri sono zero e la media non si divide', () {
      final row = InjectionRow.of('vuota', null, const []);

      expect(row.runs, 0);
      expect(row.averageCauses, 0);
    });

    test('il totale somma le righe', () {
      final total = InjectionRow.total('somma', ErrorCause.recall, [
        _row('a', ErrorCause.recall, 10, 9, 8, 20),
        _row('b', ErrorCause.recall, 5, 5, 4, 12),
      ]);

      expect(total.name, 'somma');
      expect(total.cause, ErrorCause.recall);
      expect(
        (total.runs, total.found, total.located, total.causeTotal),
        (15, 14, 12, 32),
      );
    });
  });

  group('InjectionTable', () {
    final table = InjectionTable(
      scenarioRows: [
        _row('lettera a', ErrorCause.memo, 10, 10, 10, 30),
        _row('lettera b', ErrorCause.recall, 10, 9, 8, 20),
        _row('lettera c', ErrorCause.recall, 10, 10, 10, 26),
        _row('parità', ErrorCause.parityError, 4, 4, 2, 4),
      ],
    );

    test('ogni causa ha un nome diverso', () {
      final names = [
        for (final cause in ErrorCause.values) InjectionTable.causeName(cause),
      ];

      expect(names, everyElement(isNotEmpty));
      expect(names.toSet(), hasLength(names.length));
    });

    test("le righe per causa sommano gli scenari, nell'ordine delle cause", () {
      final rows = table.causeRows;

      expect(
        [for (final row in rows) row.cause],
        [ErrorCause.memo, ErrorCause.recall, ErrorCause.parityError],
      );
      expect(rows[1].name, 'Richiamo');
      expect((rows[1].runs, rows[1].found, rows[1].located), (20, 19, 18));
      expect(rows[1].causeTotal, 46);
    });

    test('il totale somma tutti gli scenari', () {
      final total = table.total;

      expect(total.cause, isNull);
      expect((total.runs, total.found, total.located), (34, 33, 30));
    });

    test('le liste non si possono modificare', () {
      final miss = _trial(InjectionScenario.memoWrongLetter, const []);

      expect(() => table.scenarioRows.clear(), throwsUnsupportedError);
      expect(() => table.misses.add(miss), throwsUnsupportedError);
    });

    group('toText', () {
      final lines = table.toText().split('\n');

      test('ha le due tabelle e il totale', () {
        expect(lines.first, 'Per scenario');
        expect(lines[7], '');
        expect(lines[8], 'Per causa');
        expect(lines[14], '');
        expect(
          lines.last,
          'Totale: 34 iniezioni, causa trovata 33 (97%), '
          'punto trovato 30 (88%)',
        );
      });

      test('le colonne hanno le intestazioni', () {
        for (final header in [lines[1], lines[9]]) {
          expect(header, contains('Iniezioni'));
          expect(header, contains('Causa trovata'));
          expect(header, contains('Punto trovato'));
          expect(header, contains('Cause per solve'));
        }
        expect(lines[1], startsWith('Scenario'));
        expect(lines[9], startsWith('Causa '));
      });

      test('le righe di una tabella sono tutte larghe uguale', () {
        for (final block in [lines.sublist(1, 7), lines.sublist(9, 14)]) {
          expect({for (final line in block) line.length}, hasLength(1));
        }
        expect(lines[2], '-' * lines[1].length);
      });

      test('i numeri sono con la percentuale e la media con la virgola', () {
        final scenarios = lines.sublist(3, 7).join('\n');

        expect(scenarios, contains('10 (100%)'));
        expect(scenarios, contains('9 (90%)'));
        expect(scenarios, contains('8 (80%)'));
        expect(scenarios, contains('3,0'));
        expect(scenarios, contains('2,6'));
        expect(lines.sublist(11, 14).join('\n'), contains('2,3'));
      });

      test('le righe per causa hanno il nome della causa', () {
        final causes = lines.sublist(11, 14);

        expect(causes[0], startsWith('Memorizzazione'));
        expect(causes[1], startsWith('Richiamo'));
        expect(causes[2], startsWith('Errore sulla parità'));
      });
    });

    test('una tabella vuota si scrive senza dividere per zero', () {
      final empty = InjectionTable(scenarioRows: const []);

      expect(empty.causeRows, isEmpty);
      expect(
        empty.toText().split('\n').last,
        'Totale: 0 iniezioni, causa trovata 0 (-), punto trovato 0 (-)',
      );
    });
  });
}
