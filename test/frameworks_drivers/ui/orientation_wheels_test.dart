import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_wheels.dart';

const _label = 'Come si tiene il cubo';

/// Quattro facce di prova per una rotella da sola.
const _faces = [Face.front, Face.back, Face.right, Face.left];

/// Giallo in alto e verde davanti: la rotazione `z2` rispetto allo standard.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

void main() {
  Finder topWheel() => find.byKey(orientationTopWheelKey);
  Finder frontWheel() => find.byKey(orientationFrontWheelKey);

  FaceWheel wheelOf(WidgetTester tester, Finder finder) =>
      tester.widget<FaceWheel>(finder);

  /// La voce su cui sta ferma la rotella [finder], contando da zero.
  int itemOf(WidgetTester tester, Finder finder) {
    final scroll = tester.widget<ListWheelScrollView>(
      find.descendant(of: finder, matching: find.byType(ListWheelScrollView)),
    );
    return (scroll.controller! as FixedExtentScrollController).selectedItem;
  }

  /// Mostra le rotelle dentro un padre che le tiene aggiornate, come fa la
  /// schermata del tentativo. Le scelte dell'utente finiscono in [chosen].
  Future<ValueNotifier<Orientation>> show(
    WidgetTester tester, {
    Orientation initial = Orientation.standard,
    List<Orientation>? chosen,
    double width = 400,
  }) async {
    final selected = ValueNotifier(initial);
    addTearDown(selected.dispose);
    await tester.binding.setSurfaceSize(Size(width, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ValueListenableBuilder<Orientation>(
            valueListenable: selected,
            builder: (context, value, _) => OrientationWheels(
              label: _label,
              selected: value,
              onChanged: (orientation) {
                chosen?.add(orientation);
                selected.value = orientation;
              },
            ),
          ),
        ),
      ),
    );
    return selected;
  }

  /// Sposta la rotella [finder] di [items] voci verso il basso dell'elenco,
  /// come farebbe un dito che scorre verso l'alto.
  Future<void> scroll(WidgetTester tester, Finder finder, int items) async {
    await tester.drag(finder, Offset(0, -items * orientationWheelItemExtent));
    await tester.pumpAndSettle();
  }

  group('OrientationWheels', () {
    testWidgets('ha la domanda, le due rotelle e i loro nomi', (tester) async {
      await show(tester);

      expect(find.text(_label), findsOneWidget);
      expect(find.text(AppStrings.orientationWheelTop), findsOneWidget);
      expect(find.text(AppStrings.orientationWheelFront), findsOneWidget);
      expect(topWheel(), findsOneWidget);
      expect(frontWheel(), findsOneWidget);
    });

    testWidgets('la rotella in alto sta a sinistra di quella davanti', (
      tester,
    ) async {
      await show(tester);

      final top = tester.getTopLeft(topWheel());
      final front = tester.getTopLeft(frontWheel());
      expect(top.dy, front.dy);
      expect(top.dx, lessThan(front.dx));
    });

    testWidgets('parte dallo standard: bianco in alto, verde davanti', (
      tester,
    ) async {
      await show(tester);

      expect(wheelOf(tester, topWheel()).selected, Face.up);
      expect(wheelOf(tester, frontWheel()).selected, Face.front);
      expect(itemOf(tester, topWheel()), 0);
      expect(itemOf(tester, frontWheel()), 0);
      expect(find.text(orientationLabel(Orientation.standard)), findsOneWidget);
    });

    testWidgets('mostra i colori di cui sono fatte le rotelle', (tester) async {
      await show(tester);

      // Si vedono la voce scelta e quella dopo.
      expect(
        find.descendant(of: topWheel(), matching: find.text('Bianco')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: topWheel(), matching: find.text('Giallo')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: frontWheel(), matching: find.text('Verde')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: frontWheel(), matching: find.text('Blu')),
        findsOneWidget,
      );
    });

    testWidgets('la rotella in alto ha i sei colori, in coppie di opposti', (
      tester,
    ) async {
      await show(tester);

      expect(wheelOf(tester, topWheel()).faces, [
        Face.up,
        Face.down,
        Face.front,
        Face.back,
        Face.right,
        Face.left,
      ]);
    });

    testWidgets('davanti mai il colore in alto né il suo opposto', (
      tester,
    ) async {
      for (final top in Face.values) {
        await show(
          tester,
          initial: Orientation.all.firstWhere((o) => o.top == top),
        );

        final fronts = wheelOf(tester, frontWheel()).faces;
        expect(fronts, hasLength(4), reason: '$top');
        expect(fronts, isNot(contains(top)), reason: '$top');
        expect(fronts, isNot(contains(top.opposite)), reason: '$top');
      }
    });

    testWidgets("sotto c'è il nome dell'orientamento scelto", (tester) async {
      await show(tester, initial: _yellowTop());

      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);
      expect(find.text(orientationLabel(Orientation.standard)), findsNothing);
    });

    testWidgets('con poco posto sta nello schermo, senza errori', (
      tester,
    ) async {
      await show(tester, width: 300);

      expect(tester.takeException(), isNull);
      expect(tester.getRect(frontWheel()).right, lessThanOrEqualTo(300));
      expect(tester.getRect(topWheel()).left, greaterThanOrEqualTo(0));
    });
  });

  group('OrientationWheels: scelta con il dito', () {
    testWidgets('far scorrere la rotella in alto sceglie un altro colore', (
      tester,
    ) async {
      final chosen = <Orientation>[];
      await show(tester, chosen: chosen);

      await scroll(tester, topWheel(), 1);

      // Giallo in alto: davanti resta il verde, la prima voce.
      expect(chosen, isNotEmpty);
      expect(chosen.last, _yellowTop());
      expect(wheelOf(tester, topWheel()).selected, Face.down);
      expect(itemOf(tester, topWheel()), 1);
      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);
    });

    testWidgets('far scorrere la rotella davanti sceglie un altro colore', (
      tester,
    ) async {
      final chosen = <Orientation>[];
      await show(tester, chosen: chosen);

      await scroll(tester, frontWheel(), 1);

      expect(chosen, isNotEmpty);
      expect(
        chosen.last,
        Orientation.fromTopAndFront(top: Face.up, front: Face.back),
      );
      expect(wheelOf(tester, frontWheel()).selected, Face.back);
      expect(itemOf(tester, frontWheel()), 1);
    });

    testWidgets('si può scegliere ogni voce di una rotella', (tester) async {
      final chosen = <Orientation>[];
      await show(tester, chosen: chosen);

      await scroll(tester, frontWheel(), 3);

      expect(chosen.last.front, Face.left);
      expect(chosen.last.top, Face.up);
    });

    testWidgets('con il verde in alto davanti ricompare il bianco', (
      tester,
    ) async {
      final chosen = <Orientation>[];
      await show(tester, chosen: chosen);

      await scroll(tester, topWheel(), 2);

      // Verde in alto: davanti non può stare il verde. La rotella davanti
      // resta ferma sulla prima voce, che ora è il bianco.
      expect(wheelOf(tester, topWheel()).selected, Face.front);
      expect(chosen.last.top, Face.front);
      expect(chosen.last.front, Face.up);
      expect(wheelOf(tester, frontWheel()).faces, [
        Face.up,
        Face.down,
        Face.right,
        Face.left,
      ]);
      expect(itemOf(tester, frontWheel()), 0);
    });

    testWidgets("la rotella davanti non si muove se cambia quella in alto", (
      tester,
    ) async {
      await show(tester);
      await scroll(tester, frontWheel(), 2);
      expect(itemOf(tester, frontWheel()), 2);

      await scroll(tester, topWheel(), 2);

      expect(itemOf(tester, frontWheel()), 2);
      expect(wheelOf(tester, frontWheel()).selected, Face.right);
    });

    testWidgets('si può tornare allo standard', (tester) async {
      final chosen = <Orientation>[];
      await show(tester, chosen: chosen);
      await scroll(tester, topWheel(), 1);

      await scroll(tester, topWheel(), -1);

      expect(chosen.last, Orientation.standard);
      expect(find.text(orientationLabel(Orientation.standard)), findsOneWidget);
    });
  });

  group('OrientationWheels: scelta da fuori', () {
    testWidgets('se cambia la scelta le rotelle si spostano da sole', (
      tester,
    ) async {
      final chosen = <Orientation>[];
      final selected = await show(tester, chosen: chosen);

      selected.value = _yellowTop();
      await tester.pump();
      await tester.pump();

      expect(itemOf(tester, topWheel()), 1);
      expect(itemOf(tester, frontWheel()), 0);
      expect(find.text(orientationLabel(_yellowTop())), findsOneWidget);
      // Spostarsi da sole non è una scelta dell'utente.
      expect(chosen, isEmpty);
    });

    testWidgets('se cambia anche la faccia davanti la rotella si sposta', (
      tester,
    ) async {
      final selected = await show(tester);

      selected.value = Orientation.fromTopAndFront(
        top: Face.right,
        front: Face.back,
      );
      await tester.pump();
      await tester.pump();

      expect(wheelOf(tester, topWheel()).selected, Face.right);
      expect(wheelOf(tester, frontWheel()).selected, Face.back);
      expect(itemOf(tester, topWheel()), 4);
      expect(itemOf(tester, frontWheel()), 3);
    });

    testWidgets('con la stessa scelta le rotelle restano ferme', (
      tester,
    ) async {
      final selected = await show(tester);
      await scroll(tester, topWheel(), 3);
      final before = itemOf(tester, topWheel());

      selected.value = selected.value;
      await tester.pump();
      await tester.pump();

      expect(itemOf(tester, topWheel()), before);
    });
  });

  group('FaceWheel', () {
    Future<List<Face>> showWheel(WidgetTester tester, Face selected) async {
      final chosen = <Face>[];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: FaceWheel(
              faces: _faces,
              selected: selected,
              onSelected: chosen.add,
            ),
          ),
        ),
      );
      return chosen;
    }

    testWidgets('parte dalla faccia scelta, mostrata al centro', (
      tester,
    ) async {
      await showWheel(tester, Face.right);

      expect(itemOf(tester, find.byType(FaceWheel)), 2);
      expect(find.text('Rosso'), findsOneWidget);
    });

    testWidgets("dà la faccia della voce a cui l'utente porta la rotella", (
      tester,
    ) async {
      final chosen = await showWheel(tester, Face.front);

      await scroll(tester, find.byType(FaceWheel), 2);

      expect(chosen.last, Face.right);
    });

    testWidgets('non dà niente finché la rotella non si muove', (tester) async {
      final chosen = await showWheel(tester, Face.back);

      await tester.pump();

      expect(chosen, isEmpty);
      expect(itemOf(tester, find.byType(FaceWheel)), 1);
    });
  });
}
