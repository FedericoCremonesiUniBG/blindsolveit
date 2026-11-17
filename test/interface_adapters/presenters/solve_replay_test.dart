import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/solve_replay.dart';

import '../../fixtures/fake_scene_3d.dart';
import '../../fixtures/move_text.dart';

/// Lo scramble dei tentativi di prova.
const _scramble = "R U' F2";

/// Le mosse dell'esecuzione di prova.
const _moves = "U R U' F";

/// Gli istanti delle mosse di prova: 100 ms, 800 ms e 9,1 s tra una e l'altra.
const _timestamps = [2000, 2100, 2900, 12000];

/// Un tentativo con lo scramble di prova, le mosse [moves] agli istanti
/// [timestamps] e il cubo tenuto come dice [orientation]. Senza mosse
/// l'esecuzione non è mai cominciata.
Attempt _attempt({
  String moves = _moves,
  List<int> timestamps = _timestamps,
  Orientation orientation = Orientation.standard,
}) {
  final list = readMoves(moves);
  return Attempt(
    scramble: readMoves(_scramble),
    preferences: AttemptPreferences(
      method: Method.oldPochmann,
      scheme: LetterScheme.speffz,
      orientation: orientation,
    ),
    moves: [
      for (var index = 0; index < list.length; index++)
        TimedMove(list[index], timestamps[index]),
    ],
    memoStartedAt: 1300,
    executionStartedAt: list.isEmpty ? null : timestamps.first,
    endedAt: list.isEmpty ? 5000 : timestamps.last + 500,
  );
}

/// Il cubo tenuto con la faccia gialla in alto e la verde davanti.
final _yellowTop = Orientation.all.firstWhere(
  (orientation) =>
      orientation.top == Face.down && orientation.front == Face.front,
);

/// Lo stato di [state] come lo vede chi tiene il cubo nell'orientazione
/// standard, cioè come la scena lo mostra per i tentativi di prova.
CubeState _standardView(CubeState state) =>
    Orientation.standard.userStateFor(state);

/// La riproduzione di [attempt] sopra una scena finta, con quanto serve a
/// controllarla.
({FakeScene3D scene, Cube3DPresenter presenter, SolveReplay replay}) _open(
  Attempt attempt, {
  Duration startDelay = const Duration(milliseconds: 500),
  Duration minDelay = const Duration(milliseconds: 150),
  Duration maxDelay = const Duration(milliseconds: 1500),
  double speed = 1,
}) {
  final scene = FakeScene3D();
  final presenter = Cube3DPresenter(scene);
  final replay = SolveReplay(
    presenter,
    attempt,
    startDelay: startDelay,
    minDelay: minDelay,
    maxDelay: maxDelay,
    speed: speed,
  );
  return (scene: scene, presenter: presenter, replay: replay);
}

void main() {
  group('SolveReplay: inizio', () {
    test('mostra subito il cubo dopo lo scramble, senza mosse fatte', () {
      final attempt = _attempt();

      final open = _open(attempt);

      expect(open.scene.calls, ['showState']);
      expect(open.replay.position, 0);
      expect(open.replay.length, 4);
      expect(open.replay.isAtStart, isTrue);
      expect(open.replay.isAtEnd, isFalse);
      expect(open.replay.state, attempt.scrambledState);
      expect(open.presenter.cubeState, attempt.scrambledState);
      expect(open.scene.userState, _standardView(open.replay.state));
    });

    test("mostra il cubo come l'utente lo teneva", () {
      final attempt = _attempt(orientation: _yellowTop);

      final open = _open(attempt);

      expect(open.scene.orientation, _yellowTop);
      expect(
        open.scene.userState,
        _yellowTop.userStateFor(attempt.scrambledState),
      );
      expect(open.presenter.hand, _yellowTop);
    });

    test('senza mosse non c\'è niente da riprodurre', () {
      final open = _open(_attempt(moves: ''));

      expect(open.replay.length, 0);
      expect(open.replay.isAtStart, isTrue);
      expect(open.replay.isAtEnd, isTrue);
      expect(open.replay.stepForward(), isFalse);
      expect(open.replay.stepBack(), isFalse);
      expect(open.replay.delayBeforeNext, isNull);
      expect(open.scene.calls, ['showState']);
    });

    test('una velocità che non è positiva non è valida', () {
      expect(() => _open(_attempt(), speed: 0), throwsA(isA<AssertionError>()));
      expect(
        () => _open(_attempt()).replay.speed = -1,
        throwsA(isA<AssertionError>()),
      );
    });

    test('i limiti dell\'attesa non possono essere invertiti', () {
      expect(
        () => _open(
          _attempt(),
          minDelay: const Duration(seconds: 2),
          maxDelay: const Duration(seconds: 1),
        ),
        throwsA(isA<AssertionError>()),
      );
    });
  });

  group('SolveReplay: avanti e indietro', () {
    test('stepForward gira la mossa e avanza di un posto', () {
      final attempt = _attempt();
      final open = _open(attempt);

      final moved = open.replay.stepForward();

      expect(moved, isTrue);
      expect(open.replay.position, 1);
      expect(open.replay.isAtStart, isFalse);
      expect(open.scene.calls, ['showState', 'animateMove U']);
      expect(
        open.replay.state,
        attempt.scrambledState.apply(const Move(Face.up, Turn.clockwise)),
      );
      expect(open.scene.userState, _standardView(open.replay.state));
    });

    test('tutte le mosse portano al cubo di fine esecuzione', () {
      final attempt = _attempt();
      final open = _open(attempt);

      for (var step = 1; step <= attempt.moves.length; step++) {
        expect(open.replay.stepForward(), isTrue, reason: 'mossa $step');
      }

      expect(open.replay.position, 4);
      expect(open.replay.isAtEnd, isTrue);
      expect(open.replay.state, attempt.finalState);
      expect(open.presenter.cubeState, attempt.finalState);
      expect(open.scene.userState, _standardView(attempt.finalState));
    });

    test('a fine esecuzione stepForward non fa niente', () {
      final open = _open(_attempt());
      open.replay.goTo(4);
      final calls = open.scene.calls.length;

      expect(open.replay.stepForward(), isFalse);

      expect(open.replay.position, 4);
      expect(open.scene.calls, hasLength(calls));
    });

    test('con il cubo tenuto in un altro modo il cubo finale è lo stesso', () {
      final attempt = _attempt(orientation: _yellowTop);
      final open = _open(attempt);

      while (open.replay.stepForward()) {}

      expect(open.replay.state, attempt.finalState);
      expect(open.scene.userState, _yellowTop.userStateFor(attempt.finalState));
    });

    test("stepBack gira l'ultima mossa al contrario", () {
      final attempt = _attempt();
      final open = _open(attempt);
      open.replay.stepForward();
      open.replay.stepForward();

      final moved = open.replay.stepBack();

      expect(moved, isTrue);
      expect(open.replay.position, 1);
      expect(open.scene.calls.last, "animateMove R'");
      expect(
        open.replay.state,
        attempt.scrambledState.apply(const Move(Face.up, Turn.clockwise)),
      );
      expect(open.scene.userState, _standardView(open.replay.state));
    });

    test("all'inizio stepBack non fa niente", () {
      final open = _open(_attempt());

      expect(open.replay.stepBack(), isFalse);

      expect(open.replay.position, 0);
      expect(open.scene.calls, ['showState']);
    });

    test('tornando fino all\'inizio si rivede il cubo dello scramble', () {
      final attempt = _attempt();
      final open = _open(attempt);
      while (open.replay.stepForward()) {}

      while (open.replay.stepBack()) {}

      expect(open.replay.position, 0);
      expect(open.replay.state, attempt.scrambledState);
      expect(open.scene.userState, _standardView(attempt.scrambledState));
    });
  });

  group('SolveReplay: salti', () {
    test('goTo porta la riproduzione dopo quel numero di mosse', () {
      final attempt = _attempt();
      final open = _open(attempt);

      open.replay.goTo(3);

      expect(open.replay.position, 3);
      expect(
        open.replay.state,
        attempt.scrambledState.applyAll([
          for (final timed in attempt.moves.take(3)) timed.move,
        ]),
      );
      expect(open.scene.calls, ['showState', 'showState']);
      expect(open.scene.userState, _standardView(open.replay.state));
    });

    test('un salto dà lo stesso cubo che si raggiunge mossa per mossa', () {
      final attempt = _attempt();
      final open = _open(attempt);
      final stepped = _open(attempt).replay;

      for (var position = 0; position <= attempt.moves.length; position++) {
        open.replay.goTo(position);

        expect(open.replay.state, stepped.state, reason: 'posto $position');
        stepped.stepForward();
      }
    });

    test('un posto fuori dalle mosse si porta all\'inizio o alla fine', () {
      final open = _open(_attempt());

      open.replay.goTo(99);
      expect(open.replay.position, 4);
      expect(open.replay.isAtEnd, isTrue);

      open.replay.goTo(-3);
      expect(open.replay.position, 0);
      expect(open.replay.isAtStart, isTrue);
    });

    test('dopo un salto si continua da quel punto', () {
      final attempt = _attempt();
      final open = _open(attempt);
      open.replay.goTo(2);

      open.replay.stepForward();

      expect(open.replay.position, 3);
      expect(open.scene.calls.last, "animateMove U'");
    });

    test('la rotazione della vista resta dopo un salto', () {
      final attempt = _attempt();
      final open = _open(attempt);
      open.presenter.rotateView(RotationAxis.y, Turn.clockwise);
      final turned = open.presenter.view;

      open.replay.goTo(2);

      expect(open.presenter.view, turned);
      expect(open.scene.orientation, turned);
      expect(open.replay.state, isNot(attempt.scrambledState));
    });
  });

  group('SolveReplay: tempi', () {
    test('prima della prima mossa aspetta startDelay', () {
      final open = _open(_attempt());

      expect(open.replay.delayBeforeNext, const Duration(milliseconds: 500));
    });

    test('tra due mosse aspetta il tempo lasciato passare dall\'utente', () {
      final open = _open(
        _attempt(),
        minDelay: const Duration(milliseconds: 50),
        maxDelay: const Duration(seconds: 20),
      );

      final delays = <Duration?>[];
      while (open.replay.stepForward()) {
        delays.add(open.replay.delayBeforeNext);
      }

      expect(delays, [
        const Duration(milliseconds: 100),
        const Duration(milliseconds: 800),
        const Duration(milliseconds: 9100),
        null,
      ]);
    });

    test('un tempo troppo corto o troppo lungo si porta nei limiti', () {
      final open = _open(_attempt());

      final delays = <Duration?>[];
      while (open.replay.stepForward()) {
        delays.add(open.replay.delayBeforeNext);
      }

      expect(delays, [
        const Duration(milliseconds: 150),
        const Duration(milliseconds: 800),
        const Duration(milliseconds: 1500),
        null,
      ]);
    });

    test('la velocità divide il tempo', () {
      final open = _open(_attempt(), speed: 2);
      open.replay.goTo(2);

      expect(open.replay.speed, 2);
      expect(open.replay.delayBeforeNext, const Duration(milliseconds: 400));

      open.replay.speed = 4;
      expect(open.replay.speed, 4);
      expect(open.replay.delayBeforeNext, const Duration(milliseconds: 200));

      open.replay.speed = 0.5;
      expect(open.replay.delayBeforeNext, const Duration(milliseconds: 1500));
    });

    test('a fine esecuzione non c\'è nessuna attesa', () {
      final open = _open(_attempt());

      open.replay.goTo(4);

      expect(open.replay.delayBeforeNext, isNull);
    });

    test('tornando all\'inizio l\'attesa è di nuovo startDelay', () {
      final open = _open(_attempt());
      open.replay.goTo(3);

      open.replay.goTo(0);

      expect(open.replay.delayBeforeNext, const Duration(milliseconds: 500));
    });
  });
}
