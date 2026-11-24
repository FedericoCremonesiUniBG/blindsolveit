import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';

/// Le sei rotazioni, con la scritta del pulsante, nell'ordine in cui compaiono.
const _rotations = <(String, RotationAxis, Turn)>[
  ('x', RotationAxis.x, Turn.clockwise),
  ("x'", RotationAxis.x, Turn.counterclockwise),
  ('y', RotationAxis.y, Turn.clockwise),
  ("y'", RotationAxis.y, Turn.counterclockwise),
  ('z', RotationAxis.z, Turn.clockwise),
  ("z'", RotationAxis.z, Turn.counterclockwise),
];

void main() {
  final rotated = <(RotationAxis, Turn)>[];
  var resets = 0;

  setUp(() {
    rotated.clear();
    resets = 0;
  });

  /// I comandi dentro un'app minima, che ricorda che cosa è stato premuto.
  Future<void> showControls(
    WidgetTester tester, {
    bool isTurned = false,
    String? resetNote,
  }) {
    return tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ViewRotationControls(
            isTurned: isTurned,
            onRotate: (axis, turn) => rotated.add((axis, turn)),
            onReset: () => resets++,
            resetNote: resetNote,
          ),
        ),
      ),
    );
  }

  /// Il pulsante di ripristino.
  Finder resetButton() => find.widgetWithText(TextButton, AppStrings.viewReset);

  group('ViewRotationControls', () {
    testWidgets('mostra il titolo, le sei rotazioni e il ripristino', (
      tester,
    ) async {
      await showControls(tester);

      expect(find.text(AppStrings.viewRotationTitle), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNWidgets(6));
      for (final (label, _, _) in _rotations) {
        expect(
          find.widgetWithText(OutlinedButton, label),
          findsOneWidget,
          reason: label,
        );
      }
      expect(resetButton(), findsOneWidget);
    });

    testWidgets('un tocco comunica la rotazione con asse e giro', (
      tester,
    ) async {
      await showControls(tester);

      for (final (label, _, _) in _rotations) {
        await tester.tap(find.widgetWithText(OutlinedButton, label));
      }

      expect(rotated, [for (final (_, axis, turn) in _rotations) (axis, turn)]);
      expect(resets, 0);
    });

    testWidgets('ogni rotazione ha una descrizione per chi non vede', (
      tester,
    ) async {
      await showControls(tester);

      for (final (label, _, _) in _rotations) {
        expect(
          find.byTooltip(AppStrings.viewRotate(label)),
          findsOneWidget,
          reason: label,
        );
      }
    });

    testWidgets('a vista non girata il ripristino non si può premere', (
      tester,
    ) async {
      await showControls(tester);

      await tester.tap(resetButton(), warnIfMissed: false);

      expect(tester.widget<TextButton>(resetButton()).onPressed, isNull);
      expect(resets, 0);
    });

    testWidgets('a vista girata il ripristino si preme e lo comunica', (
      tester,
    ) async {
      await showControls(tester, isTurned: true);

      await tester.tap(resetButton());

      expect(resets, 1);
      expect(rotated, isEmpty);
    });

    testWidgets('su uno schermo stretto va a capo senza uscire dai bordi', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(260, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await showControls(tester, isTurned: true);

      expect(tester.takeException(), isNull);
      expect(find.byType(OutlinedButton), findsNWidgets(6));
    });
  });

  group('ViewRotationControls: nota sul ripristino', () {
    const note = 'Ripristinare porta a un altro orientamento';

    testWidgets('senza la nota non compare niente sotto il ripristino', (
      tester,
    ) async {
      await showControls(tester, isTurned: true);

      expect(find.byKey(ViewRotationControls.resetNoteKey), findsNothing);
    });

    testWidgets('con la nota la mostra sotto il ripristino', (tester) async {
      await showControls(tester, isTurned: true, resetNote: note);

      expect(find.byKey(ViewRotationControls.resetNoteKey), findsOneWidget);
      expect(find.text(note), findsOneWidget);
      final noteY = tester.getCenter(find.text(note)).dy;
      final resetY = tester.getCenter(resetButton()).dy;
      expect(noteY, greaterThan(resetY));
    });

    testWidgets("la nota c'è anche a vista dritta, con il ripristino spento", (
      tester,
    ) async {
      await showControls(tester, resetNote: note);

      expect(find.text(note), findsOneWidget);
      expect(tester.widget<TextButton>(resetButton()).onPressed, isNull);
    });

    testWidgets('la nota non cambia il ripristino', (tester) async {
      await showControls(tester, isTurned: true, resetNote: note);

      await tester.tap(resetButton());

      expect(resets, 1);
      expect(rotated, isEmpty);
    });

    testWidgets('la nota è centrata e a capo su uno schermo stretto', (
      tester,
    ) async {
      await tester.binding.setSurfaceSize(const Size(260, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await showControls(tester, isTurned: true, resetNote: note);

      expect(tester.takeException(), isNull);
      final text = tester.widget<Text>(find.text(note));
      expect(text.textAlign, TextAlign.center);
    });
  });
}
