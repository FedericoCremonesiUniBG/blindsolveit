import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/live_cube_view.dart';
import 'package:blindsolveit/frameworks_drivers/ui/orientation_label.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

import '../../fixtures/fake_cube_connection.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

// I colori attesi per la rotazione della vista vengono dal modello in Python
// della card #57: un cubo fisico con gli sticker nello spazio, visto da chi lo
// tiene con il bianco in alto e il verde davanti, che poi ruota tutto il cubo
// attorno agli assi fissi dell'utente. Sono i 54 colori nell'ordine di
// Kociemba (facce U, R, F, D, L, B dell'utente, nove caselle ciascuna), ognuno
// scritto con la lettera della faccia del cubo a cui appartiene il centro.

/// Il cubo risolto, con la vista non girata e dopo una rotazione `x`.
const _solvedScreen = 'UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB';
const _solvedAfterX = 'FFFFFFFFFRRRRRRRRRDDDDDDDDDBBBBBBBBBLLLLLLLLLUUUUUUUUU';

/// Il cubo risolto dopo una mossa `R` del cubo, con la vista girata da una `y`.
const _rightAfterY = 'UUUUUUFFFUBBUBBUBBRRRRRRRRRBBBDDDDDDFFDFFDFFDLLLLLLLLL';

/// Il cubo risolto tenuto con il giallo in alto e il verde davanti: in alto il
/// centro D, a destra L, davanti F, in basso U, a sinistra R, dietro B.
const _solvedYellowTop =
    'DDDDDDDDDLLLLLLLLLFFFFFFFFFUUUUUUUUURRRRRRRRRBBBBBBBBB';

/// Giallo in alto e verde davanti.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// I 54 colori che [renderer] mostra, come lettere delle facce del cubo.
String _screenOf(Cube3DRenderer renderer) {
  final letters = {
    for (final face in Face.values) cubeFaceColors[face]!: face.letter,
  };
  return [
    for (final position in Face.values)
      for (var index = 0; index < 9; index++)
        letters[renderer.stickerColor(position, index)]!,
  ].join();
}

void main() {
  late FakeCubeConnection connection;

  setUp(() {
    connection = FakeCubeConnection();
  });

  /// La vista dal vivo con la connessione finta. Sta dentro uno scorrimento,
  /// perché il cubo è un quadrato largo quanto lo schermo e può essere più
  /// alto dello spazio che resta.
  Future<void> showView(WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        overrides: [cubeConnectionProvider.overrideWithValue(connection)],
        child: const MaterialApp(
          home: Scaffold(body: SingleChildScrollView(child: LiveCubeView())),
        ),
      ),
    );
  }

  /// Il contenitore dei provider della vista mostrata.
  ProviderContainer containerOf(WidgetTester tester) {
    return ProviderScope.containerOf(tester.element(find.byType(LiveCubeView)));
  }

  /// Lascia arrivare gli eventi dei flussi e ridisegna la vista.
  Future<void> refresh(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  /// Connette il cubo e lascia arrivare gli eventi.
  Future<void> connectCube(WidgetTester tester) async {
    final manager = containerOf(tester).read(connectionManagerProvider);
    await tester.runAsync(() => manager.connect(_cube));
    await refresh(tester);
  }

  /// Connette il cubo e gli fa conoscere lo stato [state].
  Future<void> connectAndKnow(WidgetTester tester, CubeState state) async {
    await connectCube(tester);
    connection.setKnownState(state);
    await refresh(tester);
  }

  /// Quanto è visibile il cubo: 1 in piena luce, meno se non è il cubo reale.
  double cubeOpacity(WidgetTester tester) {
    final opacity = find.ancestor(
      of: find.byType(Cube3DRendererView),
      matching: find.byType(Opacity),
    );
    return tester.widget<Opacity>(opacity).opacity;
  }

  /// Lascia finire la rotazione del cubo intero, che dura meno di 300 ms.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump(const Duration(milliseconds: 300));
  }

  /// Porta in vista [button], che sta sotto il cubo, lo preme, ridisegna e
  /// lascia finire la rotazione del cubo.
  Future<void> press(WidgetTester tester, Finder button) async {
    await tester.ensureVisible(button);
    await tester.pump();
    await tester.tap(button);
    await tester.pump();
    await settle(tester);
  }

  /// Fa scorrere un dito sul cubo di [total] e lascia finire la rotazione.
  Future<void> swipeOnCube(WidgetTester tester, Offset total) async {
    final cube = find.byType(Cube3DRendererView);
    await tester.ensureVisible(cube);
    await tester.pump();
    final gesture = await tester.startGesture(tester.getCenter(cube));
    for (var i = 0; i < 6; i++) {
      await gesture.moveBy(total / 6);
    }
    await gesture.up();
    await tester.pump();
    await settle(tester);
  }

  /// Il cubo risolto, tenuto come dopo la rotazione [axis] di [turn].
  String solvedAfter(RotationAxis axis, Turn turn) {
    final reference = Cube3DRenderer();
    reference.showState(
      CubeState.solved,
      Orientation.standard.rotated(axis, turn),
    );
    return _screenOf(reference);
  }

  /// Il pulsante di ripristino della vista.
  Finder resetButton() => find.widgetWithText(TextButton, AppStrings.viewReset);

  /// Se il ripristino della vista si può premere.
  bool canReset(WidgetTester tester) {
    return tester.widget<TextButton>(resetButton()).onPressed != null;
  }

  group('che cosa dice la vista', () {
    testWidgets('a cubo non connesso dice che non segue nessun cubo', (
      tester,
    ) async {
      await showView(tester);

      expect(find.text(AppStrings.liveCubeDisconnected), findsOneWidget);
      expect(find.text(AppStrings.liveCubeUnknownState), findsNothing);
      expect(cubeOpacity(tester), 0.35);
    });

    testWidgets('a cubo connesso senza stato noto dice che è sconosciuto', (
      tester,
    ) async {
      await showView(tester);

      await connectCube(tester);

      expect(find.text(AppStrings.liveCubeUnknownState), findsOneWidget);
      expect(find.text(AppStrings.liveCubeDisconnected), findsNothing);
      expect(cubeOpacity(tester), 0.35);
    });

    testWidgets('con lo stato noto non ha messaggi e il cubo è pieno', (
      tester,
    ) async {
      await showView(tester);

      await connectAndKnow(tester, CubeState.solved);

      expect(find.text(AppStrings.liveCubeDisconnected), findsNothing);
      expect(find.text(AppStrings.liveCubeUnknownState), findsNothing);
      expect(cubeOpacity(tester), 1.0);
    });

    testWidgets('una disconnessione riporta il messaggio', (tester) async {
      await showView(tester);
      await connectAndKnow(tester, CubeState.solved);

      connection.dropConnection();
      await refresh(tester);

      expect(find.text(AppStrings.liveCubeDisconnected), findsOneWidget);
      expect(cubeOpacity(tester), 0.35);
    });

    testWidgets('uno stato che torna sconosciuto riporta il messaggio', (
      tester,
    ) async {
      await showView(tester);
      await connectAndKnow(tester, CubeState.solved);

      connection.setStateUnknown();
      await refresh(tester);

      expect(find.text(AppStrings.liveCubeUnknownState), findsOneWidget);
      expect(cubeOpacity(tester), 0.35);
    });
  });

  group('il cubo disegnato', () {
    testWidgets("è la scena condivisa dell'app", (tester) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);

      final view = tester.widget<Cube3DRendererView>(
        find.byType(Cube3DRendererView),
      );

      expect(view.renderer, same(renderer));
    });

    testWidgets('una mossa del cubo gira sulla scena e poi finisce', (
      tester,
    ) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);
      await connectAndKnow(tester, CubeState.solved);

      connection.setKnownState(
        CubeState.solved.apply(const Move(Face.right, Turn.clockwise)),
      );
      await refresh(tester);

      expect(renderer.isAnimating, isTrue);
      await tester.pump(const Duration(milliseconds: 300));
      expect(renderer.isAnimating, isFalse);
      // R porta la colonna destra della faccia davanti in alto.
      expect(renderer.stickerColor(Face.up, 2), cubeFaceColors[Face.front]);
      expect(renderer.stickerColor(Face.up, 0), cubeFaceColors[Face.up]);
    });
  });

  group('la rotazione della vista', () {
    testWidgets('sotto il cubo ci sono i comandi, con il ripristino spento', (
      tester,
    ) async {
      await showView(tester);

      expect(find.text(AppStrings.viewRotationTitle), findsOneWidget);
      expect(find.byType(OutlinedButton), findsNWidgets(6));
      expect(canReset(tester), isFalse);
    });

    testWidgets('una rotazione gira il cubo e il ripristino la annulla', (
      tester,
    ) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);
      expect(_screenOf(renderer), _solvedScreen);

      await press(tester, find.widgetWithText(OutlinedButton, 'x'));

      expect(_screenOf(renderer), _solvedAfterX);
      expect(canReset(tester), isTrue);

      await press(tester, resetButton());

      expect(_screenOf(renderer), _solvedScreen);
      expect(canReset(tester), isFalse);
    });

    testWidgets('uno scorrimento in alto sul cubo gira la vista come x', (
      tester,
    ) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);

      await swipeOnCube(tester, const Offset(0, -90));

      expect(_screenOf(renderer), _solvedAfterX);
      expect(canReset(tester), isTrue);
    });

    testWidgets('uno scorrimento a sinistra sul cubo gira la vista come y', (
      tester,
    ) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);

      await swipeOnCube(tester, const Offset(-90, 0));

      expect(_screenOf(renderer), solvedAfter(RotationAxis.y, Turn.clockwise));
    });

    testWidgets('dopo uno scorrimento il ripristino riporta il cubo', (
      tester,
    ) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);
      await swipeOnCube(tester, const Offset(0, -90));

      await press(tester, resetButton());

      expect(_screenOf(renderer), _solvedScreen);
      expect(canReset(tester), isFalse);
    });

    testWidgets('una mossa del cubo gira dove la vista mostra la faccia', (
      tester,
    ) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);
      await connectAndKnow(tester, CubeState.solved);
      await press(tester, find.widgetWithText(OutlinedButton, 'y'));

      connection.setKnownState(
        CubeState.solved.apply(const Move(Face.right, Turn.clockwise)),
      );
      await refresh(tester);
      await tester.pump(const Duration(milliseconds: 300));

      expect(renderer.isAnimating, isFalse);
      expect(_screenOf(renderer), _rightAfterY);
    });
  });

  group("l'orientamento scelto per il tentativo", () {
    /// La nota sotto il ripristino.
    Finder note() => find.byKey(ViewRotationControls.resetNoteKey);

    /// Porta la vista nell'orientamento [orientation], come fa il tentativo.
    Future<void> holdAs(WidgetTester tester, Orientation orientation) async {
      containerOf(tester).read(liveCubePresenterProvider).holdAs(orientation);
      await refresh(tester);
      await settle(tester);
    }

    testWidgets("nello standard non c'è nessuna nota", (tester) async {
      await showView(tester);

      expect(note(), findsNothing);
    });

    testWidgets('con un orientamento scelto la nota dice dove porta', (
      tester,
    ) async {
      await showView(tester);

      await holdAs(tester, _yellowTop());

      expect(note(), findsOneWidget);
      expect(
        find.text(AppStrings.viewResetNote(orientationLabel(_yellowTop()))),
        findsOneWidget,
      );
      expect(canReset(tester), isFalse);
    });

    testWidgets("il cubo si vede nell'orientamento scelto", (tester) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);
      await connectAndKnow(tester, CubeState.solved);

      await holdAs(tester, _yellowTop());

      expect(_screenOf(renderer), _solvedYellowTop);
    });

    testWidgets("il ripristino porta all'orientamento scelto", (tester) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);
      await connectAndKnow(tester, CubeState.solved);
      await holdAs(tester, _yellowTop());

      await press(tester, find.widgetWithText(OutlinedButton, 'x'));

      expect(_screenOf(renderer), isNot(_solvedYellowTop));
      expect(canReset(tester), isTrue);

      await press(tester, resetButton());

      expect(_screenOf(renderer), _solvedYellowTop);
      expect(canReset(tester), isFalse);
      expect(note(), findsOneWidget);
    });

    testWidgets('tornando allo standard la nota sparisce', (tester) async {
      await showView(tester);
      final renderer = containerOf(tester).read(liveCubeRendererProvider);
      await connectAndKnow(tester, CubeState.solved);
      await holdAs(tester, _yellowTop());

      await holdAs(tester, Orientation.standard);

      expect(note(), findsNothing);
      expect(_screenOf(renderer), _solvedScreen);
    });
  });
}
