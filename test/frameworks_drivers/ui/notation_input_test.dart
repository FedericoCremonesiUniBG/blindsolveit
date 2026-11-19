import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input.dart';
import 'package:blindsolveit/frameworks_drivers/ui/notation_input_state.dart';

const _textKey = ValueKey('notation-text');
const _backspaceKey = ValueKey('notation-backspace');
const _clearKey = ValueKey('notation-clear');

/// Il tasto [key] della tastiera.
Finder _key(NotationKey key) =>
    find.byKey(ValueKey('notation-key-${key.name}'));

void main() {
  late NotationInputState state;

  setUp(() {
    state = NotationInputState();
    addTearDown(state.dispose);
  });

  /// La tastiera su uno schermo largo [width], con l'etichetta di norma o
  /// quella data.
  Future<void> show(
    WidgetTester tester, {
    double width = 400,
    String? label,
  }) async {
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: label == null
                ? NotationInput(state: state)
                : NotationInput(state: state, label: label),
          ),
        ),
      ),
    );
  }

  /// Tocca i tasti di [keys], nell'ordine.
  Future<void> tapKeys(WidgetTester tester, List<NotationKey> keys) async {
    for (final key in keys) {
      await tester.tap(_key(key));
      await tester.pump();
    }
  }

  /// Il testo che il widget mostra.
  String shown(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(_textKey)).data!;

  bool isEnabled(WidgetTester tester, NotationKey key) =>
      tester.widget<FilledButton>(_key(key)).onPressed != null;

  group('NotationInput', () {
    testWidgets('mostra i sedici tasti, ognuno con la sua scritta', (
      tester,
    ) async {
      await show(tester);

      for (final key in NotationKey.values) {
        expect(_key(key), findsOneWidget, reason: key.name);
        expect(
          find.descendant(of: _key(key), matching: find.text(key.label)),
          findsOneWidget,
          reason: key.name,
        );
      }
      expect(NotationKey.values, hasLength(16));
    });

    testWidgets(
      'non ha un campo di testo: la tastiera del telefono non compare',
      (tester) async {
        await show(tester);

        expect(find.byType(TextField), findsNothing);
        expect(find.byType(EditableText), findsNothing);
      },
    );

    testWidgets('i tocchi scrivono la notazione con gli spazi', (tester) async {
      await show(tester);

      await tapKeys(tester, [
        NotationKey.right,
        NotationKey.up,
        NotationKey.right,
        NotationKey.prime,
        NotationKey.up,
        NotationKey.prime,
      ]);

      expect(shown(tester), "R U R' U'");
      expect(state.text, "R U R' U'");
    });

    testWidgets('una mossa wide si scrive con la w dopo la faccia', (
      tester,
    ) async {
      await show(tester);

      await tapKeys(tester, [
        NotationKey.up,
        NotationKey.wide,
        NotationKey.prime,
        NotationKey.right,
      ]);

      expect(shown(tester), "Uw' R");
    });

    testWidgets('senza mosse i segni sono spenti e le mosse nuove accese', (
      tester,
    ) async {
      await show(tester);

      for (final key in NotationKey.values) {
        expect(isEnabled(tester, key), key.startsMove, reason: key.name);
      }
    });

    testWidgets(
      'dopo una faccia i segni si accendono, dopo il segno si spengono',
      (tester) async {
        await show(tester);

        await tapKeys(tester, [NotationKey.right]);
        for (final key in NotationKey.values) {
          expect(isEnabled(tester, key), isTrue, reason: key.name);
        }

        await tapKeys(tester, [NotationKey.prime]);
        expect(isEnabled(tester, NotationKey.prime), isFalse);
        expect(isEnabled(tester, NotationKey.twice), isFalse);
        expect(isEnabled(tester, NotationKey.thrice), isFalse);
        expect(isEnabled(tester, NotationKey.wide), isFalse);
        expect(isEnabled(tester, NotationKey.up), isTrue);
      },
    );

    testWidgets('un tocco su un tasto spento non scrive niente', (
      tester,
    ) async {
      await show(tester);

      await tester.tap(_key(NotationKey.prime), warnIfMissed: false);
      await tester.pump();

      expect(shown(tester), '');
      expect(state.isEmpty, isTrue);
    });

    testWidgets("la cancellazione toglie un carattere e quella totale tutto", (
      tester,
    ) async {
      await show(tester);
      await tapKeys(tester, [
        NotationKey.right,
        NotationKey.up,
        NotationKey.prime,
      ]);
      expect(shown(tester), "R U'");

      await tester.tap(find.byKey(_backspaceKey));
      await tester.pump();
      expect(shown(tester), 'R U');

      await tester.tap(find.byKey(_clearKey));
      await tester.pump();
      expect(shown(tester), '');
    });

    testWidgets('le cancellazioni sono spente senza mosse', (tester) async {
      await show(tester);

      expect(
        tester.widget<IconButton>(find.byKey(_backspaceKey)).onPressed,
        isNull,
      );
      expect(
        tester.widget<TextButton>(find.byKey(_clearKey)).onPressed,
        isNull,
      );

      await tapKeys(tester, [NotationKey.right]);

      expect(
        tester.widget<IconButton>(find.byKey(_backspaceKey)).onPressed,
        isNotNull,
      );
      expect(
        tester.widget<TextButton>(find.byKey(_clearKey)).onPressed,
        isNotNull,
      );
    });

    testWidgets('segue lo stato anche quando cambia da fuori', (tester) async {
      await show(tester);

      state.replace("Uw R U R' U' Uw'");
      await tester.pump();

      expect(shown(tester), "Uw R U R' U' Uw'");
      expect(isEnabled(tester, NotationKey.prime), isFalse);
    });

    testWidgets("l'etichetta di norma è Mosse", (tester) async {
      await show(tester);
      expect(find.text(AppStrings.notationLabel), findsOneWidget);
    });

    testWidgets("un'etichetta data sostituisce quella di norma", (
      tester,
    ) async {
      await show(tester, label: 'Riscrittura');

      expect(find.text('Riscrittura'), findsOneWidget);
      expect(find.text(AppStrings.notationLabel), findsNothing);
    });

    testWidgets('la w, i segni e le cancellazioni hanno una descrizione', (
      tester,
    ) async {
      await show(tester);

      expect(find.byTooltip(AppStrings.notationKeyWide), findsOneWidget);
      expect(find.byTooltip(AppStrings.notationKeyPrime), findsOneWidget);
      expect(find.byTooltip(AppStrings.notationKeyTwice), findsOneWidget);
      expect(find.byTooltip(AppStrings.notationKeyThrice), findsOneWidget);
      expect(find.byTooltip(AppStrings.notationBackspace), findsOneWidget);
    });

    testWidgets('i tasti si toccano bene: almeno 48 per 48', (tester) async {
      await show(tester);

      for (final key in NotationKey.values) {
        final size = tester.getSize(_key(key));

        expect(size.width, greaterThanOrEqualTo(48), reason: key.name);
        expect(size.height, greaterThanOrEqualTo(48), reason: key.name);
      }
    });

    testWidgets('su uno schermo stretto i tasti vanno a capo', (tester) async {
      await show(tester, width: 320);

      expect(tester.takeException(), isNull);
      for (final key in NotationKey.values) {
        final rect = tester.getRect(_key(key));

        expect(rect.left, greaterThanOrEqualTo(0), reason: key.name);
        expect(rect.right, lessThanOrEqualTo(320), reason: key.name);
      }
      final firstRow = tester.getTopLeft(_key(NotationKey.up)).dy;
      final lastRow = tester.getTopLeft(_key(NotationKey.thrice)).dy;
      expect(lastRow, greaterThan(firstRow));
    });
  });
}
