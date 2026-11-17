import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/replay_player.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_replay.dart';

import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/review_attempts.dart';

/// Un passo di tempo, per far scattare il timer di una mossa.
Duration _ms(int milliseconds) => Duration(milliseconds: milliseconds);

void main() {
  late FakeScene3D scene;
  late SolveReplay replay;
  late ReplayPlayer player;

  /// Il lettore di una solve con le mosse [moves], sopra una scena finta. Con
  /// le mosse di prova le attese sono: 500 ms prima della prima mossa, 150 ms
  /// (minimo, perché l'utente ne ha lasciati 100) tra la prima e la seconda,
  /// 800 ms tra la seconda e la terza e 1500 ms (massimo, perché l'utente ne
  /// ha lasciati 9100) tra la terza e la quarta.
  void open([String moves = reviewMoves]) {
    scene = FakeScene3D();
    replay = SolveReplay(Cube3DPresenter(scene), reviewAttempt(moves: moves));
    player = ReplayPlayer(replay);
  }

  setUp(open);

  tearDown(() => player.dispose());

  group('ReplayPlayer: inizio', () {
    test('parte ferma, prima della prima mossa', () {
      open();

      expect(player.position, 0);
      expect(player.length, 4);
      expect(player.isAtStart, isTrue);
      expect(player.isAtEnd, isFalse);
      expect(player.isPlaying, isFalse);
      expect(player.speed, 1.0);
    });

    test('le velocità offerte sono quattro, e la vera è tra queste', () {
      expect(ReplayPlayer.speeds, [0.5, 1.0, 2.0, 4.0]);
    });
  });

  group('ReplayPlayer: riproduzione continua', () {
    testWidgets("dopo l'attesa iniziale mostra la prima mossa", (tester) async {
      open();

      player.play();
      await tester.pump(_ms(499));

      expect(player.isPlaying, isTrue);
      expect(player.position, 0);

      await tester.pump(_ms(1));

      expect(player.position, 1);
      player.pause();
    });

    testWidgets('le mosse seguono i tempi della solve', (tester) async {
      open();

      player.play();
      await tester.pump(_ms(500));
      expect(player.position, 1);
      await tester.pump(_ms(149));
      expect(player.position, 1);
      await tester.pump(_ms(1));
      expect(player.position, 2);
      await tester.pump(_ms(799));
      expect(player.position, 2);
      await tester.pump(_ms(1));
      expect(player.position, 3);
      await tester.pump(_ms(1499));
      expect(player.position, 3);
      await tester.pump(_ms(1));

      expect(player.position, 4);
    });

    testWidgets('a fine solve si ferma da sola', (tester) async {
      open();

      player.play();
      await tester.pump(_ms(500 + 150 + 800 + 1500));

      expect(player.isAtEnd, isTrue);
      expect(player.isPlaying, isFalse);
    });

    testWidgets("la scena riceve le mosse, una dopo l'altra", (tester) async {
      open();

      player.play();
      await tester.pump(_ms(500 + 150 + 800 + 1500));

      expect(scene.calls, [
        'showState',
        'animateMove U',
        'animateMove R',
        "animateMove U'",
        'animateMove F',
      ]);
    });

    testWidgets('con la velocità doppia le attese si dimezzano', (
      tester,
    ) async {
      open();
      player.speed = 2.0;

      player.play();
      await tester.pump(_ms(500));
      await tester.pump(_ms(150));
      expect(player.position, 2);
      await tester.pump(_ms(399));
      expect(player.position, 2);
      await tester.pump(_ms(1));

      expect(player.position, 3);
      player.pause();
    });

    testWidgets('la pausa ferma la riproduzione dove si trova', (tester) async {
      open();
      player.play();
      await tester.pump(_ms(500));

      player.pause();
      await tester.pump(const Duration(seconds: 10));

      expect(player.isPlaying, isFalse);
      expect(player.position, 1);
    });

    testWidgets('toggle fa partire e poi ferma', (tester) async {
      open();

      player.toggle();
      expect(player.isPlaying, isTrue);
      player.toggle();

      expect(player.isPlaying, isFalse);
      await tester.pump(const Duration(seconds: 10));
      expect(player.position, 0);
    });

    testWidgets('play due volte non raddoppia le mosse', (tester) async {
      open();

      player.play();
      player.play();
      await tester.pump(_ms(500));

      expect(player.position, 1);
      player.pause();
    });

    testWidgets("a fine solve play riparte dall'inizio", (tester) async {
      open();
      player.goTo(4);

      player.play();

      expect(player.position, 0);
      expect(player.isPlaying, isTrue);
      await tester.pump(_ms(500));
      expect(player.position, 1);
      player.pause();
    });

    test('senza mosse play non fa niente', () {
      open('');

      player.play();

      expect(player.isPlaying, isFalse);
      expect(player.length, 0);
    });
  });

  group('ReplayPlayer: comandi manuali', () {
    test('stepForward mostra la mossa successiva', () {
      open();

      player.stepForward();

      expect(player.position, 1);
      expect(scene.calls.last, 'animateMove U');
    });

    test('stepBack annulla la mossa con la sua inversa', () {
      open();
      player.stepForward();

      player.stepBack();

      expect(player.position, 0);
      expect(scene.calls.last, "animateMove U'");
    });

    test('goTo porta la riproduzione a quel punto, di colpo', () {
      open();

      player.goTo(3);

      expect(player.position, 3);
      expect(scene.calls, ['showState', 'showState']);
    });

    test('restart torna al cubo dopo lo scramble', () {
      open();
      player.goTo(3);

      player.restart();

      expect(player.position, 0);
      expect(player.isAtStart, isTrue);
    });

    testWidgets('ogni comando manuale ferma la riproduzione continua', (
      tester,
    ) async {
      final commands = <String, void Function()>{
        'stepForward': () => player.stepForward(),
        'stepBack': () => player.stepBack(),
        'goTo': () => player.goTo(2),
        'restart': () => player.restart(),
      };
      for (final entry in commands.entries) {
        open();
        player.play();
        await tester.pump(_ms(500));

        entry.value();

        expect(player.isPlaying, isFalse, reason: entry.key);
        final after = player.position;
        await tester.pump(const Duration(seconds: 10));
        expect(player.position, after, reason: entry.key);
      }
    });
  });

  group('ReplayPlayer: avvisi', () {
    test('avvisa a ogni cambiamento', () {
      open();
      var notifications = 0;
      player.addListener(() => notifications++);

      player.goTo(2);
      expect(notifications, 1);
      player.stepForward();
      expect(notifications, 2);
      player.stepBack();
      expect(notifications, 3);
      player.restart();
      expect(notifications, 4);
      player.speed = 2.0;
      expect(notifications, 5);
    });

    test('la pausa di un lettore fermo non avvisa', () {
      open();
      var notifications = 0;
      player.addListener(() => notifications++);

      player.pause();

      expect(notifications, 0);
    });

    testWidgets('avvisa alla partenza, a ogni mossa e alla fine', (
      tester,
    ) async {
      open();
      var notifications = 0;
      player.addListener(() => notifications++);

      player.play();
      expect(notifications, 1);
      await tester.pump(_ms(500 + 150 + 800 + 1500));

      expect(notifications, 1 + 4);
    });
  });

  group('ReplayPlayer: chiusura', () {
    testWidgets('dispose ferma il timer', (tester) async {
      open();
      player.play();
      await tester.pump(_ms(500));

      player.dispose();
      await tester.pump(const Duration(seconds: 10));

      expect(replay.position, 1);
      open();
    });
  });
}
