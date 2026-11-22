import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

// Le caselle in evidenza nello sviluppo piatto (card #77): le altre si vedono
// scurite e quelle in evidenza hanno il bordo più marcato.

Future<void> _show(
  WidgetTester tester,
  FlatNet net, {
  Set<StickerCell>? highlight,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: FlatNetView(net: net, highlight: highlight),
        ),
      ),
    ),
  );
}

BoxDecoration _decorationOf(WidgetTester tester, String key) {
  final sticker = tester.widget<Container>(find.byKey(ValueKey(key)));
  return sticker.decoration! as BoxDecoration;
}

/// Il colore della casella con la chiave [key], per esempio `U2`.
Color? _colorOf(WidgetTester tester, String key) =>
    _decorationOf(tester, key).color;

/// Lo spessore del bordo della casella con la chiave [key].
double _borderWidthOf(WidgetTester tester, String key) {
  final border = _decorationOf(tester, key).border! as Border;
  return border.top.width;
}

/// Le chiavi di tutte le 54 caselle.
final _allKeys = [
  for (final face in Face.values)
    for (var index = 0; index < 9; index++) '${face.letter}$index',
];

void main() {
  final solved = FlatNet.fromState(CubeState.solved);
  final marked = {
    const StickerCell(Face.up, 5),
    const StickerCell(Face.left, 0),
  };

  group('FlatNetView con highlight', () {
    testWidgets('le caselle in evidenza hanno il loro colore', (tester) async {
      await _show(tester, solved, highlight: marked);

      expect(_colorOf(tester, 'U5'), Colors.white);
      expect(_colorOf(tester, 'L0'), Colors.orange);
    });

    testWidgets('le altre caselle sono scurite', (tester) async {
      await _show(tester, solved, highlight: marked);

      expect(_colorOf(tester, 'U4'), dimmedStickerColor(Colors.white));
      expect(_colorOf(tester, 'R0'), dimmedStickerColor(Colors.red));
      expect(_colorOf(tester, 'F8'), dimmedStickerColor(Colors.green));
      expect(_colorOf(tester, 'D2'), dimmedStickerColor(Colors.yellow));
      expect(_colorOf(tester, 'B4'), dimmedStickerColor(Colors.blue));
    });

    testWidgets('conta anche la faccia, non solo il posto', (tester) async {
      await _show(tester, solved, highlight: marked);

      expect(_colorOf(tester, 'F5'), dimmedStickerColor(Colors.green));
      expect(_colorOf(tester, 'R0'), dimmedStickerColor(Colors.red));
    });

    testWidgets('le caselle in evidenza hanno il bordo più marcato', (
      tester,
    ) async {
      await _show(tester, solved, highlight: marked);

      final width = _borderWidthOf(tester, 'U5');

      expect(_borderWidthOf(tester, 'L0'), width);
      expect(width, greaterThan(_borderWidthOf(tester, 'U4')));
      expect(
        (_decorationOf(tester, 'U5').border! as Border).top.color,
        Colors.black,
      );
    });

    testWidgets('delle 54 caselle solo quelle date sono in evidenza', (
      tester,
    ) async {
      await _show(tester, solved, highlight: marked);

      final thick = [
        for (final key in _allKeys)
          if (_borderWidthOf(tester, key) > 1) key,
      ];

      expect(thick, unorderedEquals(['U5', 'L0']));
    });

    testWidgets('segue i colori del cubo, non quelli della faccia', (
      tester,
    ) async {
      final net = FlatNet.fromState(
        CubeState.solved.apply(const Move(Face.right, Turn.clockwise)),
      );

      await _show(tester, net, highlight: {const StickerCell(Face.up, 2)});

      // Dopo una R lo sticker U2 è verde: in evidenza resta verde, mentre U0
      // è bianco ma scurito.
      expect(_colorOf(tester, 'U2'), Colors.green);
      expect(_colorOf(tester, 'U0'), dimmedStickerColor(Colors.white));
    });

    testWidgets('un insieme nuovo cambia le caselle in evidenza', (
      tester,
    ) async {
      await _show(tester, solved, highlight: marked);

      await _show(tester, solved, highlight: {const StickerCell(Face.back, 8)});

      expect(_colorOf(tester, 'B8'), Colors.blue);
      expect(_colorOf(tester, 'U5'), dimmedStickerColor(Colors.white));
      expect(_borderWidthOf(tester, 'U5'), 1);
    });
  });

  group('FlatNetView senza highlight', () {
    testWidgets('senza insieme tutte le caselle hanno i loro colori', (
      tester,
    ) async {
      await _show(tester, solved);

      for (final face in Face.values) {
        for (var index = 0; index < 9; index++) {
          expect(
            _colorOf(tester, '${face.letter}$index'),
            cubeFaceColors[face],
          );
        }
      }
    });

    testWidgets('con un insieme vuoto tutte le caselle hanno i loro colori', (
      tester,
    ) async {
      await _show(tester, solved, highlight: const {});

      for (final face in Face.values) {
        for (var index = 0; index < 9; index++) {
          expect(
            _colorOf(tester, '${face.letter}$index'),
            cubeFaceColors[face],
          );
        }
      }
    });

    testWidgets('senza insieme il bordo è lo stesso per tutte', (tester) async {
      await _show(tester, solved);

      final widths = {for (final key in _allKeys) _borderWidthOf(tester, key)};

      expect(widths, hasLength(1));
    });
  });
}
