import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_view_state.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _edgeL = SetupMovesEntry.edgeSetup('L');
const _shortcutA = SetupMovesEntry.edgeShortcut('A', 0);

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late SetupMovesData data;
  late SetupMovesExercise exercise;
  late SetupMovesExercisePresenter presenter;
  late List<SetupMovesExerciseViewState> states;
  late StreamSubscription<SetupMovesExerciseViewState> subscription;

  /// Un esercizio la cui prima domanda è [first] e le seguenti sono sempre la
  /// prima possibile; [orientation] è come si tiene il cubo.
  void startWith(
    SetupMovesEntry first, {
    Orientation orientation = Orientation.standard,
  }) {
    var calls = 0;
    exercise = SetupMovesExercise(
      manager,
      () => data,
      initialOrientation: orientation,
      nextInt: (max) {
        calls++;
        if (calls > 1) {
          return 0;
        }
        final questions = SetupMovesExercise.questionsOf(data);
        return questions.indexWhere((question) => question.entry == first);
      },
    );
    presenter = SetupMovesExercisePresenter(exercise);
    states = [];
    subscription = presenter.changes.listen(states.add);
  }

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    data = defaultSetupMovesData;
    startWith(_edgeL);
  });

  tearDown(() async {
    await subscription.cancel();
    await presenter.dispose();
    await exercise.dispose();
    await manager.dispose();
  });

  Future<void> connectCube() async {
    await manager.connect(_cube);
    await settle();
  }

  /// Le mosse di [notation] (solo mosse di faccia) eseguite sul cubo.
  Future<void> perform(String notation) async {
    var timestamp = 1000;
    for (final move in quarterTurns(readMoves(notation))) {
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await settle();
    }
  }

  group('SetupMovesExercisePresenter: stato', () {
    test("all'inizio mostra la domanda senza le mosse in uso", () {
      final state = presenter.state;

      expect(state.entry, _edgeL);
      expect(state.outcome, isNull);
      expect(state.expected, isEmpty);
      expect(state.performed, '');
      expect(state.performedCount, 0);
      expect(state.orientation, Orientation.standard);
      expect(state.cubeConnected, isFalse);
      expect(state.isAnswered, isFalse);
      expect(state.correct, 0);
      expect(state.answered, 0);
    });

    test('le mosse eseguite sul cubo compaiono man mano', () async {
      await connectCube();

      await perform('R U');

      expect(presenter.state.performed, 'R U');
      expect(presenter.state.performedCount, 2);
      expect(presenter.state.expected, isEmpty);
    });

    test('il cubo connesso si vede nello stato', () async {
      expect(presenter.state.cubeConnected, isFalse);

      await connectCube();

      expect(presenter.state.cubeConnected, isTrue);
    });

    test("l'orientamento è quello con cui nasce l'esercizio", () async {
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      await subscription.cancel();
      await presenter.dispose();
      await exercise.dispose();
      startWith(_edgeL, orientation: yellowTop);

      expect(presenter.state.orientation, yellowTop);
    });

    test('dopo un controllo giusto mostra esito, mosse e punteggio', () async {
      await connectCube();
      await perform("L'");

      final outcome = presenter.check();

      expect(outcome, ExerciseOutcome.correct);
      final state = presenter.state;
      expect(state.outcome, ExerciseOutcome.correct);
      expect(state.expected, ["L'"]);
      expect(state.performed, "L'");
      expect(state.isAnswered, isTrue);
      expect(state.correct, 1);
      expect(state.answered, 1);
    });

    test('dopo un errore mostra anche le mosse eseguite', () async {
      await connectCube();
      await perform('R2 U2');

      presenter.check();

      final state = presenter.state;
      expect(state.outcome, ExerciseOutcome.wrong);
      expect(state.expected, ["L'"]);
      expect(state.performed, 'R2 U2');
      expect(state.correct, 0);
      expect(state.answered, 1);
    });

    test('una voce con alternative le mostra tutte, dopo la risposta', () {
      startWith(_shortcutA);

      expect(presenter.state.expected, isEmpty);
      presenter.reveal();

      expect(presenter.state.expected, [
        for (final notation in defaultEdgeShortcuts['A']!)
          SetupAlgorithm.parse(notation).toString(),
      ]);
    });

    test('con le mosse mostrate non ci sono mosse eseguite', () {
      presenter.reveal();

      final state = presenter.state;
      expect(state.outcome, ExerciseOutcome.revealed);
      expect(state.expected, ["L'"]);
      expect(state.performedCount, 0);
      expect(state.answered, 1);
    });

    test('con nessuna voce possibile la domanda manca', () async {
      final empty = SetupAlgorithm.parse('');
      data = SetupMovesData(
        edgeSetups: const {},
        cornerSetups: const {},
        edgeShortcuts: const {},
        edgeAlgorithm: empty,
        cornerAlgorithm: empty,
        parityAlgorithms: [empty],
      );
      await subscription.cancel();
      await presenter.dispose();
      await exercise.dispose();
      exercise = SetupMovesExercise(
        manager,
        () => data,
        nextInt: (_) => fail('Nessuna domanda da scegliere'),
      );
      presenter = SetupMovesExercisePresenter(exercise);
      states = [];
      subscription = presenter.changes.listen(states.add);

      expect(presenter.state.entry, isNull);
      expect(presenter.state.expected, isEmpty);
      expect(presenter.check(), isNull);
    });
  });

  group('SetupMovesExercisePresenter: comandi', () {
    test('senza mosse eseguite il controllo non fa niente', () async {
      final outcome = presenter.check();
      await settle();

      expect(outcome, isNull);
      expect(presenter.state.isAnswered, isFalse);
      expect(states, isEmpty);
    });

    test('ricominciare toglie le mosse eseguite', () async {
      await connectCube();
      await perform('R U');

      presenter.retry();
      await settle();

      expect(presenter.state.performed, '');
      expect(presenter.state.performedCount, 0);
      expect(presenter.state.isAnswered, isFalse);
    });

    test('next dopo la risposta dà una domanda nuova e aperta', () async {
      await connectCube();
      await perform("L'");
      presenter.check();

      presenter.next();

      final state = presenter.state;
      expect(state.isAnswered, isFalse);
      expect(state.entry, isNot(_edgeL));
      expect(state.performed, '');
      expect(state.expected, isEmpty);
      expect(state.correct, 1);
    });

    test('next con la domanda aperta non cambia niente', () async {
      presenter.next();
      await settle();

      expect(presenter.state.entry, _edgeL);
      expect(states, isEmpty);
    });
  });

  group('SetupMovesExercisePresenter: cambiamenti', () {
    test('una mossa, un controllo e una domanda danno uno stato', () async {
      await connectCube();
      states.clear();

      await perform("L'");
      expect(states, hasLength(1));
      expect(states.last.performed, "L'");
      presenter.check();
      await settle();
      expect(states, hasLength(2));
      expect(states.last.outcome, ExerciseOutcome.correct);
      presenter.next();
      await settle();

      expect(states, hasLength(3));
      expect(states.last.isAnswered, isFalse);
    });

    test('la connessione dà uno stato', () async {
      await connectCube();

      expect(states, isNotEmpty);
      expect(states.last.cubeConnected, isTrue);
    });

    test('dispose chiude il flusso', () async {
      var done = false;
      presenter.changes.listen((_) {}, onDone: () => done = true);

      await presenter.dispose();
      await settle();

      expect(done, isTrue);
    });

    test('dopo dispose le mosse non danno più stati', () async {
      await connectCube();
      await presenter.dispose();
      states.clear();

      await perform('R U');

      expect(states, isEmpty);
    });
  });
}
