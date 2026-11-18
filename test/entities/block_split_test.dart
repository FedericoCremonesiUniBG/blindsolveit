import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_split.dart';

/// Una divisione con i valori dati: setup 2, algoritmo 10 e annullamento 3.
BlockSplit _split({int setup = 2, int algorithm = 10, int undo = 3}) =>
    BlockSplit(setup: setup, algorithm: algorithm, undo: undo);

void main() {
  group('BlockPart', () {
    test("sono il setup, l'algoritmo e il suo annullamento, in ordine", () {
      expect(BlockPart.values, [
        BlockPart.setup,
        BlockPart.algorithm,
        BlockPart.undo,
      ]);
    });
  });

  group('BlockSplit', () {
    test('conserva le mosse di ogni parte', () {
      final split = _split();

      expect(split.setup, 2);
      expect(split.algorithm, 10);
      expect(split.undo, 3);
    });

    test('il totale è la somma delle tre parti', () {
      expect(_split().total, 15);
      expect(_split(setup: 0, algorithm: 14, undo: 0).total, 14);
      expect(_split(setup: 0, algorithm: 0, undo: 0).total, 0);
    });

    test('countOf dà le mosse della parte chiesta', () {
      final split = _split();

      expect(split.countOf(BlockPart.setup), 2);
      expect(split.countOf(BlockPart.algorithm), 10);
      expect(split.countOf(BlockPart.undo), 3);
    });

    test('una parte può essere vuota', () {
      final split = _split(setup: 0, undo: 0);

      expect(split.countOf(BlockPart.setup), 0);
      expect(split.countOf(BlockPart.undo), 0);
      expect(split.total, 10);
    });

    test('due divisioni con le stesse parti sono uguali', () {
      expect(_split(), _split());
      expect(_split().hashCode, _split().hashCode);
    });

    test('basta una parte diversa per renderle diverse', () {
      expect(_split(), isNot(_split(setup: 3)));
      expect(_split(), isNot(_split(algorithm: 11)));
      expect(_split(), isNot(_split(undo: 4)));
    });

    test('le stesse mosse in parti diverse non sono la stessa divisione', () {
      expect(_split(setup: 2, undo: 3), isNot(_split(setup: 3, undo: 2)));
    });

    test('una parte non può avere un numero negativo di mosse', () {
      expect(() => _split(setup: -1), throwsA(isA<AssertionError>()));
      expect(() => _split(algorithm: -1), throwsA(isA<AssertionError>()));
      expect(() => _split(undo: -1), throwsA(isA<AssertionError>()));
    });

    test('si scrive con le tre parti', () {
      expect(_split().toString(), 'BlockSplit(2 + 10 + 3)');
    });
  });
}
