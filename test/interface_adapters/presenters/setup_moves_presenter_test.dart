import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_view_state.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_editor.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/stream_helpers.dart';

const _edgeSetup = SetupMovesEntry.edgeSetup('L');
const _emptySetup = SetupMovesEntry.edgeSetup('D');
const _algorithm = SetupMovesEntry.edgeAlgorithm();

void main() {
  late SetupMovesEditor editor;
  late SetupMovesPresenter presenter;
  Object? persistFailure;

  setUp(() {
    persistFailure = null;
    editor = SetupMovesEditor(
      SetupMovesPreference(),
      persist: () async {
        final failure = persistFailure;
        if (failure != null) {
          throw failure;
        }
      },
    );
    presenter = SetupMovesPresenter(editor);
    addTearDown(presenter.dispose);
  });

  /// La riga della [entry] nello stato attuale.
  SetupMovesRow rowOf(SetupMovesEntry entry) {
    return presenter.state.rows.singleWhere((row) => row.entry == entry);
  }

  group('SetupMovesPresenter: stato', () {
    test("ha una riga per ogni voce, nell'ordine dei dati", () {
      final entries = [for (final row in presenter.state.rows) row.entry];

      expect(entries, editor.data.entries);
    });

    test('ogni riga ha le mosse in uso in notazione', () {
      final setup = SetupAlgorithm.parse(defaultEdgeSetups['L']!);
      final algorithm = SetupAlgorithm.parse(defaultEdgeAlgorithm);

      expect(rowOf(_edgeSetup).notation, setup.toString());
      expect(rowOf(_algorithm).notation, algorithm.toString());
    });

    test('un setup vuoto ha la notazione vuota', () {
      expect(rowOf(_emptySetup).notation, isEmpty);
    });

    test("all'inizio nessuna riga è modificata", () {
      expect(presenter.state.rows.any((row) => row.customized), isFalse);
    });
  });

  group('SetupMovesPresenter: mosse di una voce', () {
    test('notationOf dà le mosse in uso', () {
      expect(presenter.notationOf(_edgeSetup), rowOf(_edgeSetup).notation);
    });

    test("notationOf di una voce che non c'è dà null", () {
      expect(
        presenter.notationOf(const SetupMovesEntry.edgeSetup('B')),
        isNull,
      );
    });

    test('defaultNotationOf non cambia dopo un salvataggio', () async {
      final before = presenter.defaultNotationOf(_edgeSetup);
      await presenter.save(_edgeSetup, 'R U');

      expect(presenter.defaultNotationOf(_edgeSetup), before);
      expect(presenter.notationOf(_edgeSetup), 'R U');
    });

    test('defaultNotationOf di una voce senza default è vuota', () {
      expect(
        presenter.defaultNotationOf(const SetupMovesEntry.edgeSetup('B')),
        isEmpty,
      );
    });

    test('allowsEmpty vale per il setup del bersaglio e per nient\'altro', () {
      expect(presenter.allowsEmpty(_emptySetup), isTrue);
      expect(
        presenter.allowsEmpty(const SetupMovesEntry.cornerSetup('V')),
        isTrue,
      );
      expect(presenter.allowsEmpty(_edgeSetup), isFalse);
      expect(
        presenter.allowsEmpty(const SetupMovesEntry.cornerSetup('K')),
        isFalse,
      );
      expect(presenter.allowsEmpty(_algorithm), isFalse);
    });
  });

  group('SetupMovesPresenter: save', () {
    test("dà l'esito dell'editor", () async {
      expect(
        await presenter.save(_edgeSetup, 'R U'),
        SetupMovesSaveResult.saved,
      );
      expect(await presenter.save(_algorithm, ''), SetupMovesSaveResult.empty);
      expect(
        await presenter.save(_edgeSetup, 'R Q'),
        SetupMovesSaveResult.invalid,
      );
    });

    test('cambia lo stato e segna la riga come modificata', () async {
      await presenter.save(_edgeSetup, 'R U');

      expect(rowOf(_edgeSetup).notation, 'R U');
      expect(rowOf(_edgeSetup).customized, isTrue);
      expect(rowOf(_algorithm).customized, isFalse);
    });

    test('manda lo stato nuovo dopo un salvataggio riuscito', () async {
      final states = collect(presenter.changes);

      await presenter.save(_edgeSetup, 'R U');
      await settle();

      expect(states, hasLength(1));
      final row = states.single.rows.singleWhere(
        (row) => row.entry == _edgeSetup,
      );
      expect(row.notation, 'R U');
    });

    test('manda lo stato nuovo anche con il salvataggio fallito', () async {
      persistFailure = StateError('scrittura fallita');
      final states = collect(presenter.changes);

      final result = await presenter.save(_edgeSetup, 'R U');
      await settle();

      expect(result, SetupMovesSaveResult.notPersisted);
      expect(states, hasLength(1));
    });

    test('non manda niente se le mosse non cambiano', () async {
      final states = collect(presenter.changes);

      await presenter.save(_algorithm, '');
      await presenter.save(_edgeSetup, 'R Q');
      await settle();

      expect(states, isEmpty);
    });

    test('dopo dispose non manda niente e non lancia', () async {
      final states = collect(presenter.changes);
      await presenter.dispose();

      final result = await presenter.save(_edgeSetup, 'R U');

      expect(result, SetupMovesSaveResult.saved);
      expect(states, isEmpty);
    });
  });
}
