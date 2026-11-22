import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/frameworks_drivers/ui/flat_net_view.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

// Le lettere sopra gli sticker dello sviluppo piatto (card #77): una per
// casella indicata, nera o bianca secondo il colore dello sticker.

Future<void> _show(
  WidgetTester tester,
  FlatNet net, {
  Map<StickerCell, String>? letters,
  Set<StickerCell>? highlight,
}) {
  return tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: Center(
          child: FlatNetView(net: net, letters: letters, highlight: highlight),
        ),
      ),
    ),
  );
}

/// Le lettere scritte sopra la casella con la chiave [key], per esempio `U5`.
Finder _lettersOn(String key) =>
    find.descendant(of: find.byKey(ValueKey(key)), matching: find.byType(Text));

/// Il testo della lettera sopra la casella [key].
Text _letterOn(WidgetTester tester, String key) =>
    tester.widget<Text>(_lettersOn(key));

/// La casella con la chiave [key].
Container _stickerOf(WidgetTester tester, String key) =>
    tester.widget<Container>(find.byKey(ValueKey(key)));

/// Tutte le lettere dello sviluppo piatto.
Finder get _allLetters =>
    find.descendant(of: find.byType(FlatNetView), matching: find.byType(Text));

/// Il colore della lettera che serve su uno sfondo [background].
Color _inkOn(Color background) =>
    ThemeData.estimateBrightnessForColor(background) == Brightness.dark
    ? Colors.white
    : Colors.black;

void main() {
  final solved = FlatNet.fromState(CubeState.solved);
  final letters = {
    const StickerCell(Face.up, 5): 'B',
    const StickerCell(Face.left, 0): 'E',
    const StickerCell(Face.front, 3): 'L',
  };

  group('FlatNetView con le lettere', () {
    testWidgets('senza lettere le caselle non hanno testo', (tester) async {
      await _show(tester, solved);

      expect(_allLetters, findsNothing);
    });

    testWidgets("con l'elenco vuoto le caselle non hanno testo", (
      tester,
    ) async {
      await _show(tester, solved, letters: const {});

      expect(_allLetters, findsNothing);
    });

    testWidgets('ogni lettera sta sopra la sua casella', (tester) async {
      await _show(tester, solved, letters: letters);

      expect(_allLetters, findsNWidgets(3));
      expect(_letterOn(tester, 'U5').data, 'B');
      expect(_letterOn(tester, 'L0').data, 'E');
      expect(_letterOn(tester, 'F3').data, 'L');
    });

    testWidgets('le altre caselle restano senza lettera', (tester) async {
      await _show(tester, solved, letters: letters);

      expect(_lettersOn('U4'), findsNothing);
      expect(_lettersOn('R0'), findsNothing);
      expect(_lettersOn('D8'), findsNothing);
    });

    testWidgets('la lettera è piccola, in grassetto e al centro', (
      tester,
    ) async {
      await _show(tester, solved, letters: letters);

      final style = _letterOn(tester, 'U5').style!;

      expect(style.fontSize, 12);
      expect(style.fontWeight, FontWeight.bold);
      expect(_stickerOf(tester, 'U5').alignment, Alignment.center);
    });

    testWidgets('sullo sticker bianco la lettera è nera', (tester) async {
      await _show(tester, solved, letters: letters);

      expect(_letterOn(tester, 'U5').style!.color, Colors.black);
    });

    testWidgets('il colore della lettera si legge su ogni sticker', (
      tester,
    ) async {
      final every = {
        for (final face in Face.values) StickerCell(face, 0): face.letter,
      };
      await _show(tester, solved, letters: every);

      for (final face in Face.values) {
        final background = cubeFaceColors[face]!;

        expect(
          _letterOn(tester, '${face.letter}0').style!.color,
          _inkOn(background),
          reason: face.letter,
        );
      }
    });

    testWidgets('su uno sticker scurito il colore segue lo sfondo scurito', (
      tester,
    ) async {
      final marked = {const StickerCell(Face.up, 5)};
      final dimmed = {
        const StickerCell(Face.up, 3): 'D',
        const StickerCell(Face.right, 0): 'R',
      };
      await _show(tester, solved, letters: dimmed, highlight: marked);

      expect(
        _letterOn(tester, 'U3').style!.color,
        _inkOn(dimmedStickerColor(cubeFaceColors[Face.up]!)),
      );
      expect(
        _letterOn(tester, 'R0').style!.color,
        _inkOn(dimmedStickerColor(cubeFaceColors[Face.right]!)),
      );
    });

    testWidgets('le lettere non cambiano la misura dello sviluppo', (
      tester,
    ) async {
      await _show(tester, solved);
      final plain = tester.getSize(find.byType(FlatNetView));

      await _show(tester, solved, letters: letters);

      expect(tester.getSize(find.byType(FlatNetView)), plain);
    });

    testWidgets('le lettere non toccano i colori né i bordi', (tester) async {
      await _show(tester, solved);
      final before = _stickerOf(tester, 'U5').decoration;

      await _show(tester, solved, letters: letters);

      expect(_stickerOf(tester, 'U5').decoration, before);
    });

    testWidgets('con tutte le 48 lettere nessuna casella manca', (
      tester,
    ) async {
      final every = {
        for (final face in Face.values)
          for (var index = 0; index < 9; index++)
            if (index != 4) StickerCell(face, index): 'A',
      };
      await _show(tester, solved, letters: every);

      expect(_allLetters, findsNWidgets(48));
    });

    testWidgets('cambiando le lettere la vista le aggiorna', (tester) async {
      await _show(tester, solved, letters: letters);

      await _show(
        tester,
        solved,
        letters: {const StickerCell(Face.up, 5): 'X'},
      );

      expect(_allLetters, findsOneWidget);
      expect(_letterOn(tester, 'U5').data, 'X');
    });
  });
}
