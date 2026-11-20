import 'dart:async';

import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_presenter.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_view_state.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/exercise_report.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/move_text.dart';
import '../../fixtures/quarter_turns.dart';
import '../../fixtures/setup_moves_data_of.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _edgeA = SetupMovesEntry.edgeSetup('A');
const _edgeL = SetupMovesEntry.edgeSetup('L');
const _cornerG = SetupMovesEntry.cornerSetup('G');

/// Lo scambio completo della lettera L degli spigoli.
const _edgeSwapL = "L' $defaultEdgeAlgorithm L";

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late SetupMovesData data;
  late SetupMovesExercise exercise;
  late SetupMovesExercisePresenter presenter;
  late List<SetupMovesExerciseViewState> states;
  late StreamSubscription<SetupMovesExerciseViewState> subscription;

  /// Un esercizio dell'[category] la cui prima domanda è [first] e le seguenti
  /// sono sempre la prima possibile; [orientation] è come si tiene il cubo.
  void startWith(
    SetupMovesEntry first, {
    ExerciseCategory category = ExerciseCategory.edges,
    Orientation orientation = Orientation.standard,
  }) {
    var calls = 0;
    exercise = SetupMovesExercise(
      manager,
      () => data,
      category: category,
      initialOrientation: orientation,
      nextInt: (max) {
        calls++;
        if (calls > 1) {
          return 0;
        }
        final questions = ExerciseQuestion.of(data, category);
        return questions.indexWhere((question) => question.entry == first);
      },
    );
    presenter = SetupMovesExercisePresenter(exercise);
    states = [];
    subscription = presenter.changes.listen(states.add);
  }

  Future<void> stop() async {
    await subscription.cancel();
    await presenter.dispose();
    await exercise.dispose();
  }

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    data = defaultSetupMovesData;
    startWith(_edgeL);
  });

  tearDown(() async {
    await stop();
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
    test("all'inizio mostra la domanda senza il resoconto", () {
      final state = presenter.state;

      expect(state.category, ExerciseCategory.edges);
      expect(state.entry, _edgeL);
      expect(state.outcome, isNull);
      expect(state.report, isNull);
      expect(state.performed, '');
      expect(state.performedCount, 0);
      expect(state.orientation, Orientation.standard);
      expect(state.cubeConnected, isFalse);
      expect(state.isAnswered, isFalse);
      expect(state.correct, 0);
      expect(state.answered, 0);
    });

    test("l'ambito è quello dell'esercizio", () async {
      await stop();
      startWith(_cornerG, category: ExerciseCategory.corners);

      expect(presenter.state.category, ExerciseCategory.corners);
      expect(presenter.state.entry, _cornerG);
    });

    test('le mosse eseguite sul cubo compaiono man mano', () async {
      await connectCube();

      await perform('R U');

      expect(presenter.state.performed, 'R U');
      expect(presenter.state.performedCount, 2);
      expect(presenter.state.report, isNull);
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
      await stop();
      startWith(_edgeL, orientation: yellowTop);

      expect(presenter.state.orientation, yellowTop);
    });

    test('un controllo giusto mostra esito, resoconto e punteggio', () async {
      await connectCube();
      await perform(_edgeSwapL);

      final outcome = presenter.check();

      expect(outcome, ExerciseOutcome.correct);
      final state = presenter.state;
      expect(state.outcome, ExerciseOutcome.correct);
      expect(state.report!.performed, [
        const ExerciseLine(part: BlockPart.setup, text: "L'"),
        const ExerciseLine(
          part: BlockPart.algorithm,
          text: defaultEdgeAlgorithm,
        ),
        const ExerciseLine(part: BlockPart.undo, text: 'L'),
      ]);
      expect(state.report!.saved, hasLength(1));
      expect(state.isAnswered, isTrue);
      expect(state.correct, 1);
      expect(state.answered, 1);
    });

    test('un errore non divide le mosse eseguite nel resoconto', () async {
      await connectCube();
      await perform('R2 U2');

      presenter.check();

      final state = presenter.state;
      expect(state.outcome, ExerciseOutcome.wrong);
      expect(state.report!.performed, const [ExerciseLine(text: 'R2 U2')]);
      expect(state.report!.saved, hasLength(1));
      expect(state.correct, 0);
      expect(state.answered, 1);
    });

    test('una lettera con più modi li mostra tutti dopo la risposta', () async {
      await stop();
      startWith(_edgeA);

      expect(presenter.state.report, isNull);
      presenter.reveal();

      expect(presenter.state.report!.saved, hasLength(3));
    });

    test('con le mosse mostrate non ci sono mosse eseguite', () {
      presenter.reveal();

      final state = presenter.state;
      expect(state.outcome, ExerciseOutcome.revealed);
      expect(state.report!.performed, isEmpty);
      expect(state.report!.saved, hasLength(1));
      expect(state.performedCount, 0);
      expect(state.answered, 1);
    });

    test('con nessuna voce possibile la domanda manca', () async {
      data = setupMovesDataOf();
      await stop();
      exercise = SetupMovesExercise(
        manager,
        () => data,
        category: ExerciseCategory.edges,
        nextInt: (_) => fail('Nessuna domanda da scegliere'),
      );
      presenter = SetupMovesExercisePresenter(exercise);
      states = [];
      subscription = presenter.changes.listen(states.add);

      expect(presenter.state.entry, isNull);
      expect(presenter.state.report, isNull);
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
      await perform(_edgeSwapL);
      presenter.check();

      presenter.next();

      final state = presenter.state;
      expect(state.isAnswered, isFalse);
      expect(state.entry, isNot(_edgeL));
      expect(state.performed, '');
      expect(state.report, isNull);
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
      expect(states.last.outcome, ExerciseOutcome.wrong);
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
