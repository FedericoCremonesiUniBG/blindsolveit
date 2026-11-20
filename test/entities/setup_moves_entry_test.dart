import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/setup_moves_entry.dart';

void main() {
  group('SetupMovesEntry', () {
    test('il setup di uno spigolo ha il tipo e la lettera', () {
      const entry = SetupMovesEntry.edgeSetup('K');

      expect(entry.kind, SetupMovesKind.edgeSetup);
      expect(entry.letter, 'K');
      expect(entry.variant, 0);
    });

    test('il setup di un angolo ha il tipo e la lettera', () {
      const entry = SetupMovesEntry.cornerSetup('G');

      expect(entry.kind, SetupMovesKind.cornerSetup);
      expect(entry.letter, 'G');
      expect(entry.variant, 0);
    });

    test('la scorciatoia ha la lettera e la variante', () {
      const entry = SetupMovesEntry.edgeShortcut('A', 1);

      expect(entry.kind, SetupMovesKind.edgeShortcut);
      expect(entry.letter, 'A');
      expect(entry.variant, 1);
    });

    test('gli algoritmi di scambio non hanno lettera né variante', () {
      const edge = SetupMovesEntry.edgeAlgorithm();
      const corner = SetupMovesEntry.cornerAlgorithm();

      expect(edge.kind, SetupMovesKind.edgeAlgorithm);
      expect(corner.kind, SetupMovesKind.cornerAlgorithm);
      expect(edge.letter, isNull);
      expect(corner.letter, isNull);
      expect(edge.variant, 0);
      expect(corner.variant, 0);
    });

    test('la parità ha la variante e non la lettera', () {
      const entry = SetupMovesEntry.parityAlgorithm(2);

      expect(entry.kind, SetupMovesKind.parityAlgorithm);
      expect(entry.letter, isNull);
      expect(entry.variant, 2);
    });

    test('solo setup e scorciatoie sono legati a una lettera', () {
      final withLetter = [
        for (final kind in SetupMovesKind.values)
          if (kind.hasLetter) kind,
      ];

      expect(withLetter, [
        SetupMovesKind.edgeSetup,
        SetupMovesKind.cornerSetup,
        SetupMovesKind.edgeShortcut,
      ]);
    });

    test('due voci con gli stessi valori sono uguali', () {
      const first = SetupMovesEntry.edgeShortcut('C', 0);
      const second = SetupMovesEntry.edgeShortcut('C', 0);

      expect(first, second);
      expect(first.hashCode, second.hashCode);
    });

    test('voci con tipo, lettera o variante diversi sono diverse', () {
      const entry = SetupMovesEntry.edgeShortcut('A', 0);

      expect(entry, isNot(const SetupMovesEntry.edgeSetup('A')));
      expect(entry, isNot(const SetupMovesEntry.edgeShortcut('C', 0)));
      expect(entry, isNot(const SetupMovesEntry.edgeShortcut('A', 1)));
      expect(
        const SetupMovesEntry.edgeSetup('A'),
        isNot(const SetupMovesEntry.cornerSetup('A')),
      );
    });

    test('toString nomina tipo, lettera e variante', () {
      const entry = SetupMovesEntry.edgeShortcut('A', 1);

      expect(entry.toString(), 'SetupMovesEntry(edgeShortcut, A, 1)');
    });
  });
}
