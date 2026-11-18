import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/copy_button.dart';

import '../../fixtures/fake_clipboard.dart';

void main() {
  late FakeClipboard clipboard;

  setUp(() {
    clipboard = FakeClipboard();
  });

  Future<void> show(WidgetTester tester, Widget body) async {
    clipboard.install(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: Center(child: body)),
      ),
    );
  }

  group('CopyButton', () {
    testWidgets("è un'icona di copia con la sua descrizione", (tester) async {
      await show(
        tester,
        CopyButton(textOf: () => 'testo', tooltip: 'Copiare il testo'),
      );

      expect(find.byIcon(Icons.copy), findsOneWidget);
      final button = tester.widget<IconButton>(find.byType(IconButton));
      expect(button.tooltip, 'Copiare il testo');
    });

    testWidgets('al tocco mette il testo negli appunti', (tester) async {
      await show(
        tester,
        CopyButton(textOf: () => "R U R' U'", tooltip: 'Copiare'),
      );

      await tester.tap(find.byType(IconButton));
      await tester.pump();

      expect(clipboard.copied, ["R U R' U'"]);
    });

    testWidgets('al tocco dice che ha copiato', (tester) async {
      await show(tester, CopyButton(textOf: () => 'testo', tooltip: 'Copiare'));
      expect(find.text(AppStrings.reviewCopied), findsNothing);

      await tester.tap(find.byType(IconButton));
      await tester.pump();

      expect(find.text(AppStrings.reviewCopied), findsOneWidget);
    });

    testWidgets('il testo si costruisce solo al tocco, ogni volta', (
      tester,
    ) async {
      var calls = 0;
      await show(
        tester,
        CopyButton(
          textOf: () {
            calls++;
            return 'copia $calls';
          },
          tooltip: 'Copiare',
        ),
      );
      expect(calls, 0);

      await tester.tap(find.byType(IconButton));
      await tester.pump();
      await tester.tap(find.byType(IconButton));
      await tester.pump();

      expect(clipboard.copied, ['copia 1', 'copia 2']);
    });
  });

  group('copyToClipboard', () {
    testWidgets('copia il testo e lo dice', (tester) async {
      await show(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => copyToClipboard(context, 'ciao'),
            child: const Text('Copia'),
          ),
        ),
      );

      await tester.tap(find.text('Copia'));
      await tester.pump();

      expect(clipboard.last, 'ciao');
      expect(find.text(AppStrings.reviewCopied), findsOneWidget);
    });

    testWidgets('un messaggio ancora visibile lascia il posto al nuovo', (
      tester,
    ) async {
      await show(
        tester,
        Builder(
          builder: (context) => TextButton(
            onPressed: () => copyToClipboard(context, 'ciao'),
            child: const Text('Copia'),
          ),
        ),
      );

      await tester.tap(find.text('Copia'));
      await tester.pump();
      await tester.tap(find.text('Copia'));
      await tester.pumpAndSettle();

      expect(clipboard.copied, ['ciao', 'ciao']);
      expect(find.text(AppStrings.reviewCopied), findsOneWidget);
    });
  });
}
