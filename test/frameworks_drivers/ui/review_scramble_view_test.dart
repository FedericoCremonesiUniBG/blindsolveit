import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_scramble_view.dart';

import '../../fixtures/fake_clipboard.dart';

const _scramble = "R U' F2 L D B'";

void main() {
  late FakeClipboard clipboard;

  setUp(() {
    clipboard = FakeClipboard();
  });

  Future<void> show(WidgetTester tester, String scramble) async {
    clipboard.install(tester);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: ReviewScrambleView(scramble: scramble)),
      ),
    );
  }

  group('ReviewScrambleView', () {
    testWidgets('mostra il titolo e lo scramble', (tester) async {
      await show(tester, _scramble);

      expect(find.text(AppStrings.reviewScrambleTitle), findsOneWidget);
      expect(find.text(_scramble), findsOneWidget);
      expect(find.byKey(const ValueKey('review-scramble')), findsOneWidget);
    });

    testWidgets("l'icona copia lo scramble negli appunti", (tester) async {
      await show(tester, _scramble);

      await tester.tap(find.byKey(const ValueKey('review-copy-scramble')));
      await tester.pump();

      expect(clipboard.copied, [_scramble]);
      expect(find.text(AppStrings.reviewCopied), findsOneWidget);
    });

    testWidgets("l'icona ha la sua descrizione", (tester) async {
      await show(tester, _scramble);

      final button = tester.widget<IconButton>(
        find.descendant(
          of: find.byKey(const ValueKey('review-copy-scramble')),
          matching: find.byType(IconButton),
        ),
      );

      expect(button.tooltip, AppStrings.reviewCopyScramble);
    });

    testWidgets('uno scramble lungo va a capo senza uscire dallo spazio', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(300, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final long = List.filled(25, "R U' F2").join(' ');

      await show(tester, long);

      expect(tester.takeException(), isNull);
      expect(find.text(long), findsOneWidget);
    });
  });
}
