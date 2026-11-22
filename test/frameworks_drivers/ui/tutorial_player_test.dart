import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/tutorial_player.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/tutorial_replay.dart';
import 'package:blindsolveit/use_cases/content_service.dart';

import '../../fixtures/fake_scene_3d.dart';

// Il lettore del tutorial (card #77): fa andare i passi a ritmo continuo con
// un timer. Il passo 2 (il setup) ha una mossa sola; il passo 3 (la T-perm)
// ne ha 14, con 500 ms prima della prima e 400 ms tra le altre, alla
// velocità 1.

/// Un passo di tempo, per far scattare il timer di una mossa.
Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);

void main() {
  late FakeScene3D scene;
  late TutorialReplay replay;
  late TutorialPlayer player;
  late int notifications;

  setUp(() {
    scene = FakeScene3D();
    replay = TutorialReplay(
      Cube3DPresenter(scene),
      ContentService().tutorialSteps,
    );
    notifications = 0;
    player = TutorialPlayer(replay)..addListener(() => notifications++);
  });

  tearDown(() => player.dispose());

  group('TutorialPlayer: inizio', () {
    test('parte ferma, sul primo passo', () {
      expect(player.isPlaying, isFalse);
      expect(player.speed, 1.0);
      expect(player.replay, same(replay));
      expect(replay.stepIndex, 0);
      expect(notifications, 0);
    });

    test('le velocità offerte sono quattro, e la normale è tra queste', () {
      expect(TutorialPlayer.speeds, [0.5, 1.0, 2.0, 4.0]);
      expect(TutorialPlayer.speeds, contains(1.0));
    });
  });

  group('TutorialPlayer: riproduzione continua', () {
    testWidgets("dopo l'attesa iniziale mostra la prima mossa", (tester) async {
      replay.goToStep(3);

      player.play();
      await tester.pump(_ms(499));

      expect(player.isPlaying, isTrue);
      expect(replay.position, 0);

      await tester.pump(_ms(1));

      expect(replay.position, 1);
      expect(scene.calls.last, 'animateMove R');
      player.pause();
    });

    testWidgets("tra una mossa e l'altra passa il ritardo", (tester) async {
      replay.goToStep(3);

      player.play();
      await tester.pump(_ms(500));
      expect(replay.position, 1);
      await tester.pump(_ms(399));
      expect(replay.position, 1);
      await tester.pump(_ms(1));
      expect(replay.position, 2);
      await tester.pump(_ms(400));

      expect(replay.position, 3);
      player.pause();
    });

    testWidgets('a velocità doppia il ritardo si dimezza', (tester) async {
      replay.goToStep(3);
      player.speed = 2.0;

      player.play();
      await tester.pump(_ms(500));
      await tester.pump(_ms(199));
      expect(replay.position, 1);
      await tester.pump(_ms(1));

      expect(replay.position, 2);
      player.pause();
    });

    testWidgets('a fine passo si ferma da sola', (tester) async {
      replay.goToStep(2);

      player.play();
      await tester.pump(_ms(500));

      expect(replay.position, 1);
      expect(replay.isAtEnd, isTrue);
      expect(player.isPlaying, isFalse);
      expect(tester.hasRunningAnimations, isFalse);
    });

    testWidgets('il passo intero arriva allo stato di fine', (tester) async {
      replay.goToStep(3);

      player.play();
      await tester.pump(_ms(500 + 13 * 400));

      expect(replay.position, 14);
      expect(replay.state, replay.step.end);
      expect(player.isPlaying, isFalse);
    });

    testWidgets("con la pausa la riproduzione si ferma dov'è", (tester) async {
      replay.goToStep(3);
      player.play();
      await tester.pump(_ms(500));

      player.pause();
      await tester.pump(_ms(5000));

      expect(replay.position, 1);
      expect(player.isPlaying, isFalse);
    });

    testWidgets('dopo la pausa si riparte da dove era', (tester) async {
      replay.goToStep(3);
      player.play();
      await tester.pump(_ms(500));
      player.pause();

      player.play();
      await tester.pump(_ms(500));

      expect(replay.position, 2);
      player.pause();
    });

    testWidgets("con play a fine passo si riparte dall'inizio", (tester) async {
      replay.goToStep(2);
      player.play();
      await tester.pump(_ms(500));
      expect(replay.isAtEnd, isTrue);

      player.play();

      expect(player.isPlaying, isTrue);
      expect(replay.position, 0);
      expect(scene.calls.last, 'showState');

      await tester.pump(_ms(500));

      expect(replay.position, 1);
      player.pause();
    });

    test('in un passo senza mosse play non fa niente', () {
      player.play();

      expect(player.isPlaying, isFalse);
      expect(notifications, 0);
    });

    testWidgets('play mentre corre non fa niente', (tester) async {
      replay.goToStep(3);
      player.play();
      final before = notifications;

      player.play();
      await tester.pump(_ms(500));

      expect(notifications, before + 1);
      expect(replay.position, 1);
      player.pause();
    });

    testWidgets('toggle fa partire e fermare', (tester) async {
      replay.goToStep(3);

      player.toggle();
      expect(player.isPlaying, isTrue);

      player.toggle();
      expect(player.isPlaying, isFalse);
      await tester.pump(_ms(5000));
      expect(replay.position, 0);
    });

    test('pause da fermo non fa niente', () {
      replay.goToStep(3);

      player.pause();

      expect(notifications, 0);
    });
  });

  group('TutorialPlayer: comandi manuali', () {
    testWidgets('stepForward ferma la riproduzione e mostra una mossa', (
      tester,
    ) async {
      replay.goToStep(3);
      player.play();
      await tester.pump(_ms(500));

      player.stepForward();

      expect(replay.position, 2);
      expect(player.isPlaying, isFalse);
      await tester.pump(_ms(5000));
      expect(replay.position, 2);
    });

    test("stepBack annulla l'ultima mossa", () {
      replay.goToStep(3);
      player
        ..stepForward()
        ..stepForward();

      player.stepBack();

      expect(replay.position, 1);
      expect(scene.calls.last, "animateMove U'");
    });

    testWidgets('goTo ferma la riproduzione e porta a un punto', (
      tester,
    ) async {
      replay.goToStep(3);
      player.play();

      player.goTo(7);

      expect(replay.position, 7);
      expect(player.isPlaying, isFalse);
      await tester.pump(_ms(5000));
      expect(replay.position, 7);
    });

    test("restart porta il passo all'inizio", () {
      replay.goToStep(3);
      player.goTo(9);

      player.restart();

      expect(replay.position, 0);
      expect(replay.state, replay.step.start);
    });

    testWidgets('nextStep ferma la riproduzione e mostra il passo dopo', (
      tester,
    ) async {
      replay.goToStep(3);
      player.play();
      await tester.pump(_ms(500));

      player.nextStep();

      expect(replay.stepIndex, 4);
      expect(replay.position, 0);
      expect(player.isPlaying, isFalse);
      await tester.pump(_ms(5000));
      expect(replay.position, 0);
    });

    testWidgets('previousStep ferma la riproduzione e mostra il passo prima', (
      tester,
    ) async {
      replay.goToStep(3);
      player.play();

      player.previousStep();

      expect(replay.stepIndex, 2);
      expect(player.isPlaying, isFalse);
      await tester.pump(_ms(5000));
      expect(replay.position, 0);
    });

    test('ogni comando avvisa chi ascolta una volta sola', () {
      replay.goToStep(3);
      final commands = <void Function()>[
        player.stepForward,
        player.stepBack,
        () => player.goTo(4),
        player.restart,
        player.nextStep,
        player.previousStep,
      ];

      for (final command in commands) {
        final before = notifications;

        command();

        expect(notifications, before + 1);
      }
    });
  });

  group('TutorialPlayer: velocità', () {
    test('cambiare la velocità la dà al tutorial e avvisa', () {
      player.speed = 4.0;

      expect(player.speed, 4.0);
      expect(replay.speed, 4.0);
      expect(notifications, 1);
    });
  });

  group('TutorialPlayer: chiusura', () {
    testWidgets('dispose ferma il timer', (tester) async {
      final otherScene = FakeScene3D();
      final otherReplay = TutorialReplay(
        Cube3DPresenter(otherScene),
        ContentService().tutorialSteps,
      )..goToStep(3);
      final other = TutorialPlayer(otherReplay)..play();

      other.dispose();
      await tester.pump(_ms(5000));

      expect(otherReplay.position, 0);
      expect(tester.hasRunningAnimations, isFalse);
    });
  });
}
