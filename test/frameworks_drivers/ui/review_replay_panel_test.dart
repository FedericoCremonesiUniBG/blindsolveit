import 'package:flutter/material.dart' hide Orientation;
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_renderer.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';
import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/frameworks_drivers/ui/review_replay_panel.dart';
import 'package:blindsolveit/frameworks_drivers/ui/view_rotation_controls.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_replay.dart';

import '../../fixtures/review_attempts.dart';

const _positionKey = ValueKey('review-position');
const _sliderKey = ValueKey('review-slider');
const _restartKey = ValueKey('review-restart');
const _backKey = ValueKey('review-back');
const _playKey = ValueKey('review-play');
const _forwardKey = ValueKey('review-forward');
const _speedKey = ValueKey('review-speed');

void main() {
  late Attempt attempt;
  late Cube3DRenderer renderer;
  late Cube3DPresenter presenter;
  late ReplayPlayer player;

  /// Il pannello di una solve con le mosse [moves], su uno schermo molto alto
  /// perché il cubo e i comandi non stiano tutti nello schermo di prova.
  Future<void> showPanel(
    WidgetTester tester, [
    String moves = reviewMoves,
  ]) async {
    await tester.binding.setSurfaceSize(const Size(800, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    attempt = reviewAttempt(moves: moves);
    renderer = Cube3DRenderer();
    presenter = Cube3DPresenter(renderer);
    player = ReplayPlayer(SolveReplay(presenter, attempt));
    addTearDown(() {
      player.dispose();
      renderer.dispose();
    });
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReviewReplayPanel(
            renderer: renderer,
            presenter: presenter,
            player: player,
          ),
        ),
      ),
    );
  }

  /// Il testo della posizione, per esempio `Mossa 2 di 4`.
  String positionText(WidgetTester tester) =>
      tester.widget<Text>(find.byKey(_positionKey)).data!;

  /// Se il pulsante con la chiave [key] è premibile.
  bool isEnabled(WidgetTester tester, Key key) =>
      tester.widget<IconButton>(find.byKey(key)).onPressed != null;

  group('ReviewReplayPanel: contenuto', () {
    testWidgets('mostra il titolo, il cubo, la posizione e i comandi', (
      tester,
    ) async {
      await showPanel(tester);

      expect(find.text(AppStrings.reviewReplayTitle), findsOneWidget);
      expect(find.byType(Cube3DRendererView), findsOneWidget);
      expect(positionText(tester), AppStrings.reviewPosition(0, 4));
      expect(find.byKey(_sliderKey), findsOneWidget);
      expect(find.byKey(_playKey), findsOneWidget);
      expect(find.byType(ViewRotationControls), findsOneWidget);
    });

    testWidgets('il cubo ha la larghezza massima e non di più', (tester) async {
      await showPanel(tester);

      final size = tester.getSize(find.byType(Cube3DRendererView));

      expect(size.width, ReviewReplayPanel.cubeMaxWidth);
      expect(size.height, ReviewReplayPanel.cubeMaxWidth);
    });

    testWidgets('senza mosse dice che la solve non è cominciata', (
      tester,
    ) async {
      await showPanel(tester, '');

      expect(find.text(AppStrings.reviewNoMoves), findsOneWidget);
      expect(find.byType(Cube3DRendererView), findsOneWidget);
      expect(find.byKey(_playKey), findsNothing);
      expect(find.byKey(_sliderKey), findsNothing);
      expect(find.byKey(_positionKey), findsNothing);
    });
  });

  group('ReviewReplayPanel: mosse a mano', () {
    testWidgets('avanti mostra la mossa successiva sul cubo', (tester) async {
      await showPanel(tester);

      await tester.tap(find.byKey(_forwardKey));
      await tester.pumpAndSettle();

      expect(positionText(tester), AppStrings.reviewPosition(1, 4));
      expect(
        presenter.cubeState,
        attempt.scrambledState.apply(attempt.moves.first.move),
      );
    });

    testWidgets('indietro annulla la mossa', (tester) async {
      await showPanel(tester);
      await tester.tap(find.byKey(_forwardKey));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(_backKey));
      await tester.pumpAndSettle();

      expect(positionText(tester), AppStrings.reviewPosition(0, 4));
      expect(presenter.cubeState, attempt.scrambledState);
    });

    testWidgets("all'inizio indietro e ritorno all'inizio sono spenti", (
      tester,
    ) async {
      await showPanel(tester);

      expect(isEnabled(tester, _backKey), isFalse);
      expect(isEnabled(tester, _restartKey), isFalse);
      expect(isEnabled(tester, _forwardKey), isTrue);
    });

    testWidgets('alla fine avanti è spento', (tester) async {
      await showPanel(tester);

      player.goTo(4);
      await tester.pump();

      expect(isEnabled(tester, _forwardKey), isFalse);
      expect(isEnabled(tester, _backKey), isTrue);
      expect(isEnabled(tester, _restartKey), isTrue);
    });

    testWidgets("il ritorno all'inizio porta il cubo dopo lo scramble", (
      tester,
    ) async {
      await showPanel(tester);
      player.goTo(3);
      await tester.pump();

      await tester.tap(find.byKey(_restartKey));
      await tester.pump();

      expect(positionText(tester), AppStrings.reviewPosition(0, 4));
      expect(presenter.cubeState, attempt.scrambledState);
    });
  });

  group('ReviewReplayPanel: barra e riproduzione', () {
    testWidgets('la barra segue la posizione', (tester) async {
      await showPanel(tester);

      player.goTo(2);
      await tester.pump();

      final slider = tester.widget<Slider>(find.byKey(_sliderKey));
      expect(slider.value, 2.0);
      expect(slider.max, 4.0);
      expect(slider.divisions, 4);
    });

    testWidgets('spostare la barra porta la riproduzione a quel punto', (
      tester,
    ) async {
      await showPanel(tester);

      tester.widget<Slider>(find.byKey(_sliderKey)).onChanged!(3.0);
      await tester.pump();

      expect(player.position, 3);
      expect(positionText(tester), AppStrings.reviewPosition(3, 4));
    });

    testWidgets('il pulsante di riproduzione parte e si ferma', (tester) async {
      await showPanel(tester);
      expect(find.byTooltip(AppStrings.reviewPlay), findsOneWidget);

      await tester.tap(find.byKey(_playKey));
      await tester.pump();

      expect(player.isPlaying, isTrue);
      expect(find.byTooltip(AppStrings.reviewPause), findsOneWidget);
      expect(find.byIcon(Icons.pause), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 500));
      expect(positionText(tester), AppStrings.reviewPosition(1, 4));

      await tester.tap(find.byKey(_playKey));
      await tester.pumpAndSettle();

      expect(player.isPlaying, isFalse);
      expect(find.byTooltip(AppStrings.reviewPlay), findsOneWidget);
      expect(player.position, 1);
    });

    testWidgets('a fine solve il pulsante torna a "Riprodurre"', (
      tester,
    ) async {
      await showPanel(tester);

      await tester.tap(find.byKey(_playKey));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 3000));
      await tester.pumpAndSettle();

      expect(player.isAtEnd, isTrue);
      expect(find.byTooltip(AppStrings.reviewPlay), findsOneWidget);
    });
  });

  group('ReviewReplayPanel: velocità', () {
    testWidgets('offre le quattro velocità, con quella vera scelta', (
      tester,
    ) async {
      await showPanel(tester);

      expect(find.byKey(_speedKey), findsOneWidget);
      for (final speed in ReplayPlayer.speeds) {
        expect(find.text(AppStrings.reviewSpeed(speed)), findsOneWidget);
      }
      final button = tester.widget<SegmentedButton<double>>(
        find.byKey(_speedKey),
      );
      expect(button.selected, {1.0});
    });

    testWidgets('scegliere una velocità la dà al lettore', (tester) async {
      await showPanel(tester);

      await tester.tap(find.text(AppStrings.reviewSpeed(2.0)));
      await tester.pump();

      expect(player.speed, 2.0);
      final button = tester.widget<SegmentedButton<double>>(
        find.byKey(_speedKey),
      );
      expect(button.selected, {2.0});
    });
  });

  group('ReviewReplayPanel: rotazione della vista', () {
    testWidgets('una rotazione gira la vista, e il ripristino la riporta', (
      tester,
    ) async {
      await showPanel(tester);
      expect(presenter.isViewTurned, isFalse);

      await tester.tap(find.widgetWithText(OutlinedButton, 'x'));
      await tester.pump();

      expect(presenter.isViewTurned, isTrue);

      await tester.tap(find.widgetWithText(TextButton, AppStrings.viewReset));
      await tester.pump();

      expect(presenter.isViewTurned, isFalse);
    });

    testWidgets('uno scorrimento sul cubo gira la vista, come i pulsanti', (
      tester,
    ) async {
      await showPanel(tester);
      expect(presenter.isViewTurned, isFalse);

      final cube = find.byType(Cube3DRendererView);
      final gesture = await tester.startGesture(tester.getCenter(cube));
      for (var i = 0; i < 6; i++) {
        await gesture.moveBy(const Offset(-15, 0));
      }
      await gesture.up();
      await tester.pump();

      expect(presenter.isViewTurned, isTrue);
      expect(
        presenter.viewTurn,
        Orientation.standard.rotated(RotationAxis.y, Turn.clockwise),
      );
      expect(renderer.orientation, presenter.view);
    });

    testWidgets('la rotazione resta mentre le mosse si susseguono', (
      tester,
    ) async {
      await showPanel(tester);
      await tester.tap(find.widgetWithText(OutlinedButton, 'y'));
      await tester.pump();

      await tester.tap(find.byKey(_forwardKey));
      await tester.pumpAndSettle();

      expect(presenter.isViewTurned, isTrue);
      expect(player.position, 1);
    });
  });
}
