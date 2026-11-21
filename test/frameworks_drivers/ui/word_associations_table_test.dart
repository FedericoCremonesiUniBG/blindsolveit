import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/frameworks_drivers/ui/word_associations_table.dart';

final _aa = LetterPair('A', 'A');
final _ad = LetterPair('A', 'D');
final _da = LetterPair('D', 'A');
final _ef = LetterPair('E', 'F');
final _wf = LetterPair('W', 'F');
final _xx = LetterPair('X', 'X');

Widget _app(WordAssociations associations, ValueChanged<LetterPair> onSelect) {
  return MaterialApp(
    home: Scaffold(
      body: WordAssociationsTable(
        associations: associations,
        onSelect: onSelect,
      ),
    ),
  );
}

void main() {
  late List<LetterPair> selected;

  setUp(() {
    selected = [];
  });

  /// La tabella, con le [associations] date o vuota, su uno schermo di 400 per
  /// 600: le celle (96 per 48) non ci stanno tutte, quindi bisogna scorrere.
  Future<void> showTable(
    WidgetTester tester, [
    WordAssociations? associations,
  ]) async {
    await tester.binding.setSurfaceSize(const Size(400, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      _app(associations ?? WordAssociations.empty, selected.add),
    );
  }

  Finder cell(LetterPair pair) => find.byKey(associationCellKey(pair));
  Finder columnHeader(String letter) =>
      find.byKey(associationColumnHeaderKey(letter));
  Finder rowHeader(String letter) =>
      find.byKey(associationRowHeaderKey(letter));
  Finder body() => find.byKey(associationTableBodyKey);

  ColorScheme colors(WidgetTester tester) {
    final table = tester.element(find.byType(WordAssociationsTable));
    return Theme.of(table).colorScheme;
  }

  /// Il colore di sfondo della cella della [pair].
  Color? colorOf(WidgetTester tester, LetterPair pair) {
    final material = find.descendant(
      of: cell(pair),
      matching: find.byType(Material),
    );
    return tester.widget<Material>(material).color;
  }

  /// Quante celle hanno lo sfondo [color].
  Finder cellsColored(Color color) {
    return find.descendant(
      of: find.byType(WordAssociationsTable),
      matching: find.byWidgetPredicate(
        (widget) => widget is Material && widget.color == color,
      ),
    );
  }

  /// Il bordo della cella della [pair].
  Border borderOf(WidgetTester tester, LetterPair pair) {
    final container = find.descendant(
      of: cell(pair),
      matching: find.byType(Container),
    );
    final decoration =
        tester.widget<Container>(container.first).decoration! as BoxDecoration;
    return decoration.border! as Border;
  }

  Future<void> drag(WidgetTester tester, Offset offset) async {
    await tester.drag(body(), offset);
    await tester.pumpAndSettle();
  }

  group('WordAssociationsTable: intestazioni e celle', () {
    testWidgets('ha le 24 lettere sulle righe e sulle colonne', (tester) async {
      final letters = LetterScheme.speffz.letters;
      await showTable(tester);

      expect(letters, hasLength(24));
      for (final letter in letters) {
        expect(rowHeader(letter), findsOneWidget, reason: 'riga $letter');
        expect(columnHeader(letter), findsOneWidget, reason: 'colonna $letter');
        expect(
          find.descendant(of: rowHeader(letter), matching: find.text(letter)),
          findsOneWidget,
        );
        expect(
          find.descendant(
            of: columnHeader(letter),
            matching: find.text(letter),
          ),
          findsOneWidget,
        );
      }
    });

    testWidgets('ha una cella per ognuna delle 576 coppie', (tester) async {
      await showTable(tester);

      for (final pair in LetterPair.all) {
        expect(cell(pair), findsOneWidget, reason: '$pair');
      }
      final cells = find.byWidgetPredicate((widget) {
        final key = widget.key;
        return key is ValueKey<String> &&
            key.value.startsWith('association-cell-');
      });
      expect(cells, findsNWidgets(LetterPair.count));
    });

    testWidgets('le celle sono larghe 96 e alte 48', (tester) async {
      await showTable(tester);

      expect(tester.getSize(cell(_aa)), const Size(96, 48));
      expect(tester.getSize(cell(_xx)), const Size(96, 48));
    });

    testWidgets('le intestazioni hanno la misura delle celle', (tester) async {
      await showTable(tester);

      expect(tester.getSize(columnHeader('A')), const Size(96, 40));
      expect(tester.getSize(rowHeader('A')), const Size(40, 48));
    });

    testWidgets('senza associazioni tutte le celle sono rosse', (tester) async {
      await showTable(tester);

      final red = colors(tester).errorContainer;
      expect(cellsColored(red), findsNWidgets(LetterPair.count));
    });

    testWidgets('una cella compilata mostra la parola e non è rossa', (
      tester,
    ) async {
      await showTable(tester, WordAssociations({_wf: 'Wi-Fi'}));

      expect(
        find.descendant(of: cell(_wf), matching: find.text('Wi-Fi')),
        findsOneWidget,
      );
      expect(colorOf(tester, _wf), colors(tester).primaryContainer);
    });

    testWidgets('le celle senza parola restano rosse e senza testo', (
      tester,
    ) async {
      await showTable(
        tester,
        WordAssociations({_wf: 'Wi-Fi', _ef: 'Elefante'}),
      );

      final red = colors(tester).errorContainer;
      expect(cellsColored(red), findsNWidgets(LetterPair.count - 2));
      expect(colorOf(tester, _aa), red);
      expect(
        find.descendant(of: cell(_aa), matching: find.byType(Text)),
        findsNothing,
      );
    });

    testWidgets("con tutte le celle compilate non ce n'è di rosse", (
      tester,
    ) async {
      final words = {for (final pair in LetterPair.all) pair: '$pair'};
      await showTable(tester, WordAssociations(words));

      expect(cellsColored(colors(tester).errorContainer), findsNothing);
      expect(
        cellsColored(colors(tester).primaryContainer),
        findsNWidgets(LetterPair.count),
      );
    });

    testWidgets('una parola lunga resta nella cella', (tester) async {
      final word = 'a' * WordAssociations.maxWordLength;
      await showTable(tester, WordAssociations({_aa: word}));

      final text = tester.widget<Text>(find.text(word));
      expect(text.maxLines, 2);
      expect(text.overflow, TextOverflow.ellipsis);
      expect(tester.getSize(cell(_aa)), const Size(96, 48));
      expect(tester.takeException(), isNull);
    });

    testWidgets('cambiando le associazioni la tabella si aggiorna', (
      tester,
    ) async {
      await showTable(tester);
      expect(colorOf(tester, _wf), colors(tester).errorContainer);

      await tester.pumpWidget(
        _app(WordAssociations({_wf: 'Wi-Fi'}), selected.add),
      );

      expect(colorOf(tester, _wf), colors(tester).primaryContainer);
      expect(
        find.descendant(of: cell(_wf), matching: find.text('Wi-Fi')),
        findsOneWidget,
      );
    });
  });

  group('WordAssociationsTable: bordi delle facce', () {
    testWidgets('ogni quattro colonne il bordo destro è più spesso', (
      tester,
    ) async {
      await showTable(tester);

      expect(borderOf(tester, _ad).right.width, 2);
      expect(borderOf(tester, LetterPair('A', 'C')).right.width, 0.5);
      expect(borderOf(tester, LetterPair('A', 'E')).right.width, 0.5);
    });

    testWidgets('ogni quattro righe il bordo basso è più spesso', (
      tester,
    ) async {
      await showTable(tester);

      expect(borderOf(tester, _da).bottom.width, 2);
      expect(borderOf(tester, LetterPair('C', 'A')).bottom.width, 0.5);
      expect(borderOf(tester, LetterPair('E', 'A')).bottom.width, 0.5);
    });
  });

  group('WordAssociationsTable: tocco', () {
    testWidgets('toccare una cella visibile dà la sua coppia', (tester) async {
      await showTable(tester, WordAssociations({_aa: 'Ape'}));

      await tester.tap(cell(_aa));

      expect(selected, [_aa]);
    });

    testWidgets('una cella rossa si tocca come le altre', (tester) async {
      await showTable(tester);

      await tester.tap(cell(LetterPair('B', 'C')));

      expect(selected, [LetterPair('B', 'C')]);
    });

    testWidgets('una cella fuori schermo si tocca se portata in vista', (
      tester,
    ) async {
      await showTable(tester, WordAssociations({_wf: 'Wi-Fi'}));

      await tester.ensureVisible(cell(_wf));
      await tester.pumpAndSettle();
      await tester.tap(cell(_wf));

      expect(selected, [_wf]);
    });

    testWidgets('toccare le intestazioni non sceglie niente', (tester) async {
      await showTable(tester);

      await tester.tap(columnHeader('B'));
      await tester.tap(rowHeader('B'));

      expect(selected, isEmpty);
    });
  });

  group('WordAssociationsTable: scorrimento', () {
    testWidgets('a sinistra le celle scorrono e le colonne le seguono', (
      tester,
    ) async {
      await showTable(tester);
      final before = tester.getTopLeft(cell(_aa)).dx;

      await drag(tester, const Offset(-300, 0));

      final after = tester.getTopLeft(cell(_aa)).dx;
      expect(after, lessThan(before));
      expect(tester.getTopLeft(columnHeader('A')).dx, closeTo(after, 0.01));
      expect(
        tester.getTopLeft(columnHeader('X')).dx,
        closeTo(tester.getTopLeft(cell(LetterPair('A', 'X'))).dx, 0.01),
      );
    });

    testWidgets('in verticale le celle scorrono e le righe le seguono', (
      tester,
    ) async {
      await showTable(tester);
      final before = tester.getTopLeft(cell(_aa)).dy;

      await drag(tester, const Offset(0, -300));

      final after = tester.getTopLeft(cell(_aa)).dy;
      expect(after, lessThan(before));
      expect(tester.getTopLeft(rowHeader('A')).dy, closeTo(after, 0.01));
      expect(
        tester.getTopLeft(rowHeader('X')).dy,
        closeTo(tester.getTopLeft(cell(LetterPair('X', 'A'))).dy, 0.01),
      );
    });

    testWidgets('le colonne restano ferme in alto scorrendo in verticale', (
      tester,
    ) async {
      await showTable(tester);
      final before = tester.getTopLeft(columnHeader('A'));

      await drag(tester, const Offset(0, -300));

      expect(tester.getTopLeft(columnHeader('A')), before);
    });

    testWidgets('le righe restano ferme a sinistra scorrendo in orizzontale', (
      tester,
    ) async {
      await showTable(tester);
      final before = tester.getTopLeft(rowHeader('A'));

      await drag(tester, const Offset(-300, 0));

      expect(tester.getTopLeft(rowHeader('A')), before);
    });

    testWidgets('in fondo a destra le colonne arrivano al bordo', (
      tester,
    ) async {
      await showTable(tester);

      await drag(tester, const Offset(-5000, 0));

      final edge = tester.getTopRight(cell(_xx)).dx;
      expect(edge, closeTo(400, 0.01));
      expect(tester.getTopRight(columnHeader('X')).dx, closeTo(edge, 0.01));
    });

    testWidgets('in fondo in basso le righe arrivano al bordo', (tester) async {
      await showTable(tester);

      await drag(tester, const Offset(0, -5000));

      final edge = tester.getBottomLeft(cell(_xx)).dy;
      expect(edge, closeTo(600, 0.01));
      expect(tester.getBottomLeft(rowHeader('X')).dy, closeTo(edge, 0.01));
    });

    testWidgets('scorrendo nei due versi le intestazioni restano allineate', (
      tester,
    ) async {
      await showTable(tester);

      await drag(tester, const Offset(-400, 0));
      await drag(tester, const Offset(0, -400));
      await drag(tester, const Offset(150, 0));
      await drag(tester, const Offset(0, 150));

      final position = tester.getTopLeft(cell(_ef));
      final column = tester.getTopLeft(columnHeader('F'));
      final row = tester.getTopLeft(rowHeader('E'));
      expect(column.dx, closeTo(position.dx, 0.01));
      expect(row.dy, closeTo(position.dy, 0.01));
    });

    testWidgets('si può togliere dallo schermo dopo aver scorso', (
      tester,
    ) async {
      await showTable(tester);
      await drag(tester, const Offset(-300, -300));

      await tester.pumpWidget(const MaterialApp(home: SizedBox()));

      expect(tester.takeException(), isNull);
      expect(find.byType(WordAssociationsTable), findsNothing);
    });
  });
}
