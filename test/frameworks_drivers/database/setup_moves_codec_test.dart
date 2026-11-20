import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/frameworks_drivers/database/setup_moves_codec.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';

SetupAlgorithm _alg(String notation) => SetupAlgorithm.parse(notation);

/// Dati piccoli: tre setup di spigoli (una vuota), uno di angoli, due
/// scorciatoie per A e una per C, e due algoritmi di parità.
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

/// Il testo che [SetupMovesCodec.encode] dà per [_small].
final _smallText = [
  "edge_setup A: Lw2 D' L2",
  'edge_setup D:',
  "edge_setup L: L'",
  'corner_setup B: R2',
  'edge_shortcut A: F U F',
  'edge_shortcut A: B U B',
  'edge_shortcut C: R U R',
  "edge_algorithm: R U R' U'",
  "corner_algorithm: F R F' R'",
  'parity: R U2',
  'parity: R U',
].join('\n');

void main() {
  group('SetupMovesCodec.encode', () {
    test("scrive una riga per voce, nell'ordine delle voci", () {
      expect(SetupMovesCodec.encode(_small()), _smallText);
    });

    test('il setup vuoto si scrive senza spazio dopo i due punti', () {
      final lines = SetupMovesCodec.encode(_small()).split('\n');

      expect(lines, contains('edge_setup D:'));
      for (final line in lines) {
        expect(line, isNot(endsWith(' ')));
      }
    });

    test('i dati di default hanno una riga per voce', () {
      final text = SetupMovesCodec.encode(defaultSetupMovesData);

      expect(text.split('\n'), hasLength(defaultSetupMovesData.entries.length));
    });
  });

  group('SetupMovesCodec.decode', () {
    test('rilegge il testo scritto', () {
      expect(SetupMovesCodec.decode(_smallText), _small());
    });

    test('i dati di default tornano uguali dopo la scrittura', () {
      final text = SetupMovesCodec.encode(defaultSetupMovesData);

      expect(SetupMovesCodec.decode(text), defaultSetupMovesData);
    });

    test('i dati cambiati tornano uguali dopo la scrittura', () {
      final data = defaultSetupMovesData
          .replaced(const SetupMovesEntry.edgeSetup('K'), _alg('L2 D M'))
          .replaced(const SetupMovesEntry.parityAlgorithm(2), _alg('x R U'));

      expect(SetupMovesCodec.decode(SetupMovesCodec.encode(data)), data);
    });

    test("l'ordine delle righe uguali dà la variante", () {
      final data = SetupMovesCodec.decode(_smallText);

      expect(
        data.algorithmOf(const SetupMovesEntry.edgeShortcut('A', 1)),
        _alg('B U B'),
      );
      expect(
        data.algorithmOf(const SetupMovesEntry.parityAlgorithm(1)),
        _alg('R U'),
      );
    });

    test('accetta a capo di Windows, righe vuote e spazi in più', () {
      final text = _smallText
          .split('\n')
          .map((line) => '  ${line.replaceFirst(':', ' :  ')}  \r')
          .join('\n\n');

      expect(SetupMovesCodec.decode('$text\n'), _small());
    });

    test('senza due punti la riga lancia FormatException', () {
      expect(
        () => SetupMovesCodec.decode('$_smallText\nedge_setup E L'),
        throwsFormatException,
      );
    });

    test('una voce sconosciuta lancia FormatException', () {
      expect(
        () => SetupMovesCodec.decode('$_smallText\nedge_wing A: R'),
        throwsFormatException,
      );
      expect(
        () => SetupMovesCodec.decode('$_smallText\nedge_setup: R'),
        throwsFormatException,
      );
    });

    test('una lettera che non è di Speffz lancia FormatException', () {
      expect(
        () => SetupMovesCodec.decode('$_smallText\nedge_setup Z: R'),
        throwsFormatException,
      );
      expect(
        () => SetupMovesCodec.decode('$_smallText\ncorner_setup a: R'),
        throwsFormatException,
      );
    });

    test('una notazione non valida lancia FormatException', () {
      expect(
        () => SetupMovesCodec.decode('$_smallText\nedge_setup E: Q9'),
        throwsFormatException,
      );
    });

    test('un setup ripetuto lancia FormatException', () {
      expect(
        () => SetupMovesCodec.decode('$_smallText\nedge_setup A: R'),
        throwsFormatException,
      );
      expect(
        () => SetupMovesCodec.decode('$_smallText\ncorner_setup B: R'),
        throwsFormatException,
      );
    });

    test('un algoritmo di scambio ripetuto lancia FormatException', () {
      expect(
        () => SetupMovesCodec.decode('$_smallText\nedge_algorithm: R'),
        throwsFormatException,
      );
      expect(
        () => SetupMovesCodec.decode('$_smallText\ncorner_algorithm: R'),
        throwsFormatException,
      );
    });

    test('senza gli algoritmi di scambio o di parità lancia', () {
      final lines = _smallText.split('\n');

      for (final prefix in ['edge_algorithm', 'corner_algorithm', 'parity']) {
        final without = lines
            .where((line) => !line.startsWith(prefix))
            .join('\n');
        expect(
          () => SetupMovesCodec.decode(without),
          throwsFormatException,
          reason: prefix,
        );
      }
    });

    test('il testo vuoto lancia FormatException', () {
      expect(() => SetupMovesCodec.decode(''), throwsFormatException);
      expect(() => SetupMovesCodec.decode('\n\n'), throwsFormatException);
    });
  });
}
