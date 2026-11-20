import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';

SetupAlgorithm _alg(String notation) => SetupAlgorithm.parse(notation);

/// Dati piccoli, con le lettere date in disordine: due setup di spigoli (una
/// vuota), uno di angoli, le scorciatoie di A (due) e di C (una) e due
/// algoritmi di parità.
SetupMovesData _small() => SetupMovesData(
  edgeSetups: {'L': _alg("L'"), 'D': _alg(''), 'A': _alg("Lw2 D' L2")},
  cornerSetups: {'B': _alg('R2')},
  edgeShortcuts: {
    'C': [_alg('R U R')],
    'A': [_alg('F U F'), _alg('B U B')],
  },
  edgeAlgorithm: _alg("R U R' U'"),
  cornerAlgorithm: _alg("F R F' R'"),
  parityAlgorithms: [_alg('R U2'), _alg('R U')],
);

void main() {
  group('SetupMovesData voci', () {
    test('le voci seguono un ordine fisso, con le lettere in ordine', () {
      expect(_small().entries, const [
        SetupMovesEntry.edgeSetup('A'),
        SetupMovesEntry.edgeSetup('D'),
        SetupMovesEntry.edgeSetup('L'),
        SetupMovesEntry.cornerSetup('B'),
        SetupMovesEntry.edgeShortcut('A', 0),
        SetupMovesEntry.edgeShortcut('A', 1),
        SetupMovesEntry.edgeShortcut('C', 0),
        SetupMovesEntry.edgeAlgorithm(),
        SetupMovesEntry.cornerAlgorithm(),
        SetupMovesEntry.parityAlgorithm(0),
        SetupMovesEntry.parityAlgorithm(1),
      ]);
    });

    test("l'algoritmo di ogni voce è quello dato", () {
      final data = _small();

      expect(
        data.algorithmOf(const SetupMovesEntry.edgeSetup('A')),
        _alg("Lw2 D' L2"),
      );
      expect(data.algorithmOf(const SetupMovesEntry.edgeSetup('D')), _alg(''));
      expect(
        data.algorithmOf(const SetupMovesEntry.cornerSetup('B')),
        _alg('R2'),
      );
      expect(
        data.algorithmOf(const SetupMovesEntry.edgeShortcut('A', 1)),
        _alg('B U B'),
      );
      expect(
        data.algorithmOf(const SetupMovesEntry.edgeAlgorithm()),
        _alg("R U R' U'"),
      );
      expect(
        data.algorithmOf(const SetupMovesEntry.cornerAlgorithm()),
        _alg("F R F' R'"),
      );
      expect(
        data.algorithmOf(const SetupMovesEntry.parityAlgorithm(1)),
        _alg('R U'),
      );
    });

    test('una voce assente dà null', () {
      final data = _small();

      expect(data.algorithmOf(const SetupMovesEntry.edgeSetup('Z')), isNull);
      expect(data.algorithmOf(const SetupMovesEntry.cornerSetup('A')), isNull);
      expect(
        data.algorithmOf(const SetupMovesEntry.edgeShortcut('A', 2)),
        isNull,
      );
      expect(
        data.algorithmOf(const SetupMovesEntry.edgeShortcut('D', 0)),
        isNull,
      );
      expect(
        data.algorithmOf(const SetupMovesEntry.parityAlgorithm(2)),
        isNull,
      );
    });
  });

  group('SetupMovesData costruzione', () {
    test('senza algoritmi di parità lancia ArgumentError', () {
      expect(
        () => SetupMovesData(
          edgeSetups: const {},
          cornerSetups: const {},
          edgeShortcuts: const {},
          edgeAlgorithm: _alg('R'),
          cornerAlgorithm: _alg('U'),
          parityAlgorithms: const [],
        ),
        throwsArgumentError,
      );
    });

    test('le tabelle non si modificano da fuori', () {
      final data = _small();

      expect(() => data.edgeSetups['Z'] = _alg('R'), throwsUnsupportedError);
      expect(() => data.cornerSetups.remove('B'), throwsUnsupportedError);
      expect(() => data.edgeShortcuts['A']!.clear(), throwsUnsupportedError);
      expect(
        () => data.parityAlgorithms.add(_alg('R')),
        throwsUnsupportedError,
      );
    });

    test('cambiare le tabelle date dopo non cambia i dati', () {
      final edgeSetups = {'A': _alg('R')};
      final shortcuts = {
        'A': [_alg('U')],
      };
      final parity = [_alg('F')];
      final data = SetupMovesData(
        edgeSetups: edgeSetups,
        cornerSetups: const {},
        edgeShortcuts: shortcuts,
        edgeAlgorithm: _alg('R'),
        cornerAlgorithm: _alg('U'),
        parityAlgorithms: parity,
      );

      edgeSetups['A'] = _alg('L');
      shortcuts['A']!.add(_alg('D'));
      parity.clear();

      expect(data.algorithmOf(const SetupMovesEntry.edgeSetup('A')), _alg('R'));
      expect(data.edgeShortcuts['A'], [_alg('U')]);
      expect(data.parityAlgorithms, [_alg('F')]);
    });
  });

  group('SetupMovesData replaced', () {
    test('cambia solo il setup di quella lettera', () {
      final data = _small();
      const entry = SetupMovesEntry.edgeSetup('L');

      final changed = data.replaced(entry, _alg('L2 L'));

      expect(changed.algorithmOf(entry), _alg('L2 L'));
      for (final other in data.entries.where((item) => item != entry)) {
        expect(changed.algorithmOf(other), data.algorithmOf(other));
      }
      expect(data.algorithmOf(entry), _alg("L'"));
    });

    test('cambia solo il setup di quella lettera di angoli', () {
      final data = _small();
      const entry = SetupMovesEntry.cornerSetup('B');

      final changed = data.replaced(entry, _alg("R'"));

      expect(changed.algorithmOf(entry), _alg("R'"));
      expect(changed.entries, data.entries);
      expect(data.algorithmOf(entry), _alg('R2'));
    });

    test('cambia solo quella variante della scorciatoia', () {
      final data = _small();
      const entry = SetupMovesEntry.edgeShortcut('A', 1);

      final changed = data.replaced(entry, _alg('D U D'));

      expect(changed.algorithmOf(entry), _alg('D U D'));
      expect(
        changed.algorithmOf(const SetupMovesEntry.edgeShortcut('A', 0)),
        _alg('F U F'),
      );
      expect(data.algorithmOf(entry), _alg('B U B'));
    });

    test('cambia gli algoritmi di spigoli e di angoli', () {
      final data = _small();

      final edge = data.replaced(
        const SetupMovesEntry.edgeAlgorithm(),
        _alg('R U'),
      );
      final corner = data.replaced(
        const SetupMovesEntry.cornerAlgorithm(),
        _alg('F R'),
      );

      expect(edge.edgeAlgorithm, _alg('R U'));
      expect(edge.cornerAlgorithm, data.cornerAlgorithm);
      expect(corner.cornerAlgorithm, _alg('F R'));
      expect(corner.edgeAlgorithm, data.edgeAlgorithm);
    });

    test("cambia solo l'algoritmo di parità scelto", () {
      final data = _small();

      final changed = data.replaced(
        const SetupMovesEntry.parityAlgorithm(0),
        _alg('R U R'),
      );

      expect(changed.parityAlgorithms, [_alg('R U R'), _alg('R U')]);
      expect(data.parityAlgorithms, [_alg('R U2'), _alg('R U')]);
    });

    test('una voce assente lancia ArgumentError', () {
      final data = _small();

      expect(
        () => data.replaced(const SetupMovesEntry.edgeSetup('Z'), _alg('R')),
        throwsArgumentError,
      );
      expect(
        () =>
            data.replaced(const SetupMovesEntry.parityAlgorithm(2), _alg('R')),
        throwsArgumentError,
      );
    });
  });

  group('SetupMovesData uguaglianza', () {
    test('dati con le stesse voci sono uguali, in qualunque ordine', () {
      final reordered = SetupMovesData(
        edgeSetups: {'A': _alg("Lw2 D' L2"), 'D': _alg(''), 'L': _alg("L'")},
        cornerSetups: {'B': _alg('R2')},
        edgeShortcuts: {
          'A': [_alg('F U F'), _alg('B U B')],
          'C': [_alg('R U R')],
        },
        edgeAlgorithm: _alg("R U R' U'"),
        cornerAlgorithm: _alg("F R F' R'"),
        parityAlgorithms: [_alg('R U2'), _alg('R U')],
      );

      expect(_small(), reordered);
      expect(_small().hashCode, reordered.hashCode);
    });

    test('un algoritmo diverso rende i dati diversi', () {
      final data = _small();
      final changed = data.replaced(
        const SetupMovesEntry.edgeSetup('A'),
        _alg('R'),
      );

      expect(data, isNot(changed));
    });

    test('rimettere lo stesso algoritmo dà dati uguali', () {
      final data = _small();
      final same = data.replaced(
        const SetupMovesEntry.edgeSetup('A'),
        _alg("Lw2 D' L2"),
      );

      expect(same, data);
    });

    test('dati con voci in più o in meno sono diversi', () {
      final fewer = SetupMovesData(
        edgeSetups: {'A': _alg("Lw2 D' L2")},
        cornerSetups: const {},
        edgeShortcuts: const {},
        edgeAlgorithm: _alg("R U R' U'"),
        cornerAlgorithm: _alg("F R F' R'"),
        parityAlgorithms: [_alg('R U2'), _alg('R U')],
      );

      expect(_small(), isNot(fewer));
    });
  });
}
