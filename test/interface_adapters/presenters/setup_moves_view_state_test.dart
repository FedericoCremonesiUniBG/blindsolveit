import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_view_state.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';

const _edgeA = SetupMovesEntry.edgeSetup('A');
const _edgeB = SetupMovesEntry.edgeSetup('B');
const _cornerA = SetupMovesEntry.cornerSetup('A');
const _shortcutA = SetupMovesEntry.edgeShortcut('A', 0);
const _shortcutC = SetupMovesEntry.edgeShortcut('C', 0);
const _edgeSwap = SetupMovesEntry.edgeAlgorithm();
const _cornerSwap = SetupMovesEntry.cornerAlgorithm();
const _parity = SetupMovesEntry.parityAlgorithm(0);

SetupMovesRow _row(SetupMovesEntry entry) =>
    SetupMovesRow(entry: entry, notation: 'R U', customized: false);

/// Le righe nell'ordine dei dati: i setup degli spigoli, quelli degli angoli,
/// le scorciatoie, gli algoritmi di scambio e la parità.
SetupMovesViewState _state() => SetupMovesViewState([
  _row(_edgeA),
  _row(_edgeB),
  _row(_cornerA),
  _row(_shortcutA),
  _row(_shortcutC),
  _row(_edgeSwap),
  _row(_cornerSwap),
  _row(_parity),
]);

/// Le voci di una sezione, nell'ordine.
List<SetupMovesEntry> _entries(SetupMovesSection section) => [
  for (final row in section.rows) row.entry,
];

void main() {
  group('SetupMovesViewState: sezioni', () {
    test('ogni tipo di voce ha la sua sezione', () {
      final sections = {
        for (final kind in SetupMovesKind.values)
          kind: SetupMovesViewState.sectionOf(kind),
      };

      expect(sections, {
        SetupMovesKind.edgeSetup: ExerciseCategory.edges,
        SetupMovesKind.edgeShortcut: ExerciseCategory.edges,
        SetupMovesKind.cornerSetup: ExerciseCategory.corners,
        SetupMovesKind.edgeAlgorithm: ExerciseCategory.algorithms,
        SetupMovesKind.cornerAlgorithm: ExerciseCategory.algorithms,
        SetupMovesKind.parityAlgorithm: ExerciseCategory.algorithms,
      });
    });

    test("le sezioni sono tre, nell'ordine dell'esercizio", () {
      final categories = [
        for (final section in _state().sections) section.category,
      ];

      expect(categories, [
        ExerciseCategory.edges,
        ExerciseCategory.corners,
        ExerciseCategory.algorithms,
      ]);
    });

    test('gli spigoli hanno i setup e, in fondo, le scorciatoie', () {
      final edges = _state().sections.first;

      expect(_entries(edges), [_edgeA, _edgeB, _shortcutA, _shortcutC]);
    });

    test('gli angoli hanno solo i setup', () {
      final corners = _state().sections[1];

      expect(_entries(corners), [_cornerA]);
    });

    test('i soli algoritmi hanno gli scambi e la parità, in ordine', () {
      final algorithms = _state().sections.last;

      expect(_entries(algorithms), [_edgeSwap, _cornerSwap, _parity]);
    });

    test('nessuna riga si perde né si ripete', () {
      final state = _state();

      final shown = [
        for (final section in state.sections) ..._entries(section),
      ];

      expect(shown, hasLength(state.rows.length));
      expect(shown.toSet(), {for (final row in state.rows) row.entry});
    });

    test('le sezioni riportano le stesse righe, senza copiarle', () {
      final state = _state();

      expect(state.sections.first.rows.first, same(state.rows.first));
    });

    test("una sezione senza righe non c'è", () {
      final state = SetupMovesViewState([_row(_cornerA), _row(_parity)]);

      final categories = [
        for (final section in state.sections) section.category,
      ];

      expect(categories, [
        ExerciseCategory.corners,
        ExerciseCategory.algorithms,
      ]);
    });

    test('senza righe non ci sono sezioni', () {
      expect(const SetupMovesViewState([]).sections, isEmpty);
    });
  });
}
