import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/frameworks_drivers/app/attempt_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/cube_providers.dart';
import 'package:blindsolveit/frameworks_drivers/app/setup_moves_providers.dart';
import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_presenter.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/orientation_preference.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';
import 'package:blindsolveit/use_cases/setup_moves_preference.dart';

import '../../fixtures/fake_cube_connection.dart';
import '../../fixtures/quarter_turns.dart';
import '../../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

/// L'ambito che i test usano se non ne dicono un altro.
const _edges = ExerciseCategory.edges;

void main() {
  late FakeCubeConnection connection;
  late SetupMovesPreference preference;
  late OrientationPreference orientation;
  late ProviderContainer container;

  setUp(() {
    connection = FakeCubeConnection();
    preference = SetupMovesPreference();
    orientation = OrientationPreference();
    container = ProviderContainer.test(
      overrides: [
        cubeConnectionProvider.overrideWithValue(connection),
        setupMovesPreferenceProvider.overrideWithValue(preference),
        orientationPreferenceProvider.overrideWithValue(orientation),
      ],
    );
    // L'esercizio resta in vita come con la schermata aperta.
    container.listen(
      setupMovesExercisePresenterProvider(_edges),
      (previous, next) {},
    );
  });

  SetupMovesExercise exerciseNow([ExerciseCategory category = _edges]) =>
      container.read(setupMovesExerciseProvider(category));

  SetupMovesExercisePresenter presenterNow([
    ExerciseCategory category = _edges,
  ]) => container.read(setupMovesExercisePresenterProvider(category));

  Future<void> connectCube() async {
    await container.read(connectionManagerProvider).connect(_cube);
    await settle();
  }

  /// Le mosse del cubo per [notation] scritta, eseguite una dopo l'altra come
  /// le comunica il cubo (a quarti di giro).
  Future<void> performWritten(String notation) async {
    final moves = SetupAlgorithm.parse(notation).toMoveSequence().cubeMoves;
    var timestamp = 1000;
    for (final move in quarterTurns(moves)) {
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await settle();
    }
  }

  group('setupMovesExerciseProvider', () {
    test('dà un esercizio con una domanda che ha mosse', () {
      final exercise = exerciseNow();

      final question = exercise.question;
      expect(question, isNotNull);
      expect(question!.alternatives, isNotEmpty);
      expect(exercise.correct, 0);
      expect(exercise.answered, 0);
    });

    test("ogni ambito dà un esercizio con le domande dell'ambito", () {
      for (final category in ExerciseCategory.values) {
        container.listen(
          setupMovesExerciseProvider(category),
          (previous, next) {},
        );

        final exercise = exerciseNow(category);

        expect(exercise.category, category);
        final entries = [
          for (final question in ExerciseQuestion.of(
            preference.current,
            category,
          ))
            question.entry,
        ];
        expect(entries, contains(exercise.question!.entry));
      }
    });

    test('ambiti diversi danno esercizi diversi', () {
      container.listen(
        setupMovesExerciseProvider(ExerciseCategory.corners),
        (previous, next) {},
      );

      final edges = exerciseNow(ExerciseCategory.edges);
      final corners = exerciseNow(ExerciseCategory.corners);

      expect(corners, isNot(same(edges)));
    });

    test('lo stesso ambito, finché è aperto, dà lo stesso esercizio', () {
      expect(exerciseNow(), same(exerciseNow()));
    });

    test("tiene il cubo come l'orientamento scelto per i tentativi", () {
      final yellowTop = Orientation.fromTopAndFront(
        top: Face.down,
        front: Face.front,
      );
      orientation.choose(yellowTop);
      container.invalidate(setupMovesExerciseProvider(_edges));

      expect(exerciseNow().orientation, yellowTop);
    });

    test('ascolta le mosse del cubo connesso', () async {
      await connectCube();

      connection.emitMove(const TimedMove(Move(Face.right, Turn.clockwise), 1));
      await settle();

      expect(exerciseNow().performedCubeMoves, [
        const Move(Face.right, Turn.clockwise),
      ]);
    });

    test('lo scambio eseguito come quello in uso è giusto', () async {
      await connectCube();
      final exercise = exerciseNow();
      final alternative = exercise.question!.alternatives.first;
      await performWritten(alternative.written.toString());

      expect(exercise.check(), ExerciseOutcome.correct);
      expect(exercise.correct, 1);
    });

    test("le mosse cambiate dall'utente sono quelle chieste", () async {
      await connectCube();
      var data = preference.current;
      for (final entry in data.entries) {
        if (!data.algorithmOf(entry)!.isEmpty) {
          data = data.replaced(entry, SetupAlgorithm.parse('R U'));
        }
      }
      preference.replace(data);
      // La domanda si sceglie quando l'esercizio nasce: ne serve uno nuovo,
      // creato dopo il cambio delle mosse.
      container.invalidate(setupMovesExerciseProvider(_edges));
      final exercise = exerciseNow();
      final alternative = exercise.question!.alternatives.first;
      await performWritten(alternative.written.toString());

      expect(exercise.check(), ExerciseOutcome.correct);
      expect(alternative.algorithm, SetupAlgorithm.parse('R U'));
    });

    test('un nuovo uso dà un esercizio nuovo e riparte da zero', () {
      final first = exerciseNow();
      first.reveal();
      container.invalidate(setupMovesExerciseProvider(_edges));

      final second = exerciseNow();

      expect(second, isNot(same(first)));
      expect(second.answered, 0);
    });

    test('quando il provider si chiude smette di ascoltare', () async {
      await connectCube();
      final exercise = exerciseNow();
      var done = false;
      exercise.changes.listen((_) {}, onDone: () => done = true);

      container.invalidate(setupMovesExerciseProvider(_edges));
      await settle();
      connection.emitMove(const TimedMove(Move(Face.up, Turn.clockwise), 2));
      await settle();

      expect(done, isTrue);
      expect(exercise.performedCubeMoves, isEmpty);
    });
  });

  group('setupMovesExercisePresenterProvider', () {
    test('dà un presenter sopra lo stesso esercizio', () {
      final presenter = presenterNow();

      expect(presenter.state.category, _edges);
      expect(presenter.state.entry, exerciseNow().question!.entry);
      expect(presenter.state.answered, 0);
    });

    test("ogni ambito ha il suo presenter, con l'ambito nello stato", () {
      container.listen(
        setupMovesExercisePresenterProvider(ExerciseCategory.algorithms),
        (previous, next) {},
      );

      final presenter = presenterNow(ExerciseCategory.algorithms);

      expect(presenter, isNot(same(presenterNow())));
      expect(presenter.state.category, ExerciseCategory.algorithms);
    });

    test("il controllo del presenter vale per l'esercizio", () async {
      await connectCube();
      final presenter = presenterNow();
      final alternative = exerciseNow().question!.alternatives.first;
      await performWritten(alternative.written.toString());

      presenter.check();

      expect(exerciseNow().correct, 1);
      expect(presenter.state.correct, 1);
    });

    test('un nuovo uso dà un presenter nuovo e riparte da zero', () {
      final first = presenterNow();
      first.reveal();
      // A schermata chiusa l'esercizio e il presenter si chiudono insieme:
      // chiudere l'esercizio chiude anche il presenter che ne dipende.
      container.invalidate(setupMovesExerciseProvider(_edges));

      final second = presenterNow();

      expect(second, isNot(same(first)));
      expect(second.state.answered, 0);
    });

    test('quando il provider si chiude, il flusso si chiude', () async {
      var done = false;
      presenterNow().changes.listen((_) {}, onDone: () => done = true);

      container.invalidate(setupMovesExercisePresenterProvider(_edges));
      await settle();
      await settle();

      expect(done, isTrue);
    });
  });
}
