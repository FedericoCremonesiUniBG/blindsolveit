import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

import '../fixtures/fake_cube_connection.dart';
import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';
import '../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _edgeL = SetupMovesEntry.edgeSetup('L');
const _edgeD = SetupMovesEntry.edgeSetup('D');
const _cornerV = SetupMovesEntry.cornerSetup('V');
const _edgeAlgorithm = SetupMovesEntry.edgeAlgorithm();
const _shortcutA = SetupMovesEntry.edgeShortcut('A', 0);
const _parity = SetupMovesEntry.parityAlgorithm(0);

/// Una sequenza scritta con una wide, e ciò che il cubo comunica eseguendola:
/// `Uw` arriva come `D`, e le mosse dopo cambiano nome.
const _wide = "Uw R U R' U' Uw'";
const _wideOnCube = "D B U B' U' D'";

/// Giallo in alto e verde davanti: U e D si scambiano, R e L si scambiano.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// Dei dati dove ogni voce è vuota, tranne [edgeAlgorithm] (se c'è).
SetupMovesData _almostEmpty({String edgeAlgorithm = ''}) {
  final empty = SetupAlgorithm.parse('');
  return SetupMovesData(
    edgeSetups: const {},
    cornerSetups: const {},
    edgeShortcuts: const {},
    edgeAlgorithm: SetupAlgorithm.parse(edgeAlgorithm),
    cornerAlgorithm: empty,
    parityAlgorithms: [empty],
  );
}

void main() {
  late FakeCubeConnection connection;
  late ConnectionManager manager;
  late SetupMovesData data;

  setUp(() {
    connection = FakeCubeConnection();
    manager = ConnectionManager(connection);
    data = defaultSetupMovesData;
    addTearDown(manager.dispose);
  });

  Future<void> connectCube() async {
    await manager.connect(_cube);
    await settle();
  }

  /// Le [moves] eseguite sul cubo, una dopo l'altra. Come il cubo, le
  /// comunica a quarti di giro: un mezzo giro arriva come due mosse uguali
  /// (orarie o antiorarie secondo [half]).
  Future<void> performCube(
    Iterable<Move> moves, {
    Turn half = Turn.clockwise,
  }) async {
    var timestamp = 1000;
    for (final move in quarterTurns(moves, half: half)) {
      connection.emitMove(TimedMove(move, timestamp));
      timestamp += 100;
      await settle();
    }
  }

  /// Le mosse di [notation] (solo mosse di faccia) eseguite sul cubo.
  Future<void> perform(String notation, {Turn half = Turn.clockwise}) =>
      performCube(readMoves(notation), half: half);

  /// Le mosse del cubo per la [notation] scritta, con il cubo tenuto in
  /// [orientation]: ciò che il cubo comunica a chi la esegue.
  List<Move> onCube(
    String notation, {
    Orientation orientation = Orientation.standard,
  }) {
    final sequence = SetupAlgorithm.parse(notation);
    return sequence.toMoveSequence(start: orientation).cubeMoves;
  }

  /// La domanda della voce [entry] tra quelle possibili con i dati di adesso.
  ExerciseQuestion questionOf(SetupMovesEntry entry) {
    return SetupMovesExercise.questionsOf(data)
        .singleWhere((question) => question.entry == entry);
  }

  /// Un esercizio la cui prima domanda è [first] e le seguenti sono sempre la
  /// prima possibile.
  SetupMovesExercise asking(
    SetupMovesEntry first, {
    Orientation orientation = Orientation.standard,
  }) {
    var calls = 0;
    final exercise = SetupMovesExercise(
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
    addTearDown(exercise.dispose);
    return exercise;
  }

  group('SetupMovesExercise: le domande possibili', () {
    test('una domanda per voce, con le varianti raggruppate', () {
      final withMoves = [
        for (final entry in data.entries)
          if (!data.algorithmOf(entry)!.isEmpty) entry,
      ];

      final questions = SetupMovesExercise.questionsOf(data);

      // La scorciatoia A ha due varianti e la parità tre: tre voci in meno.
      expect(questions, hasLength(withMoves.length - 3));
    });

    test('la scorciatoia della lettera A accetta le sue due varianti', () {
      final question = questionOf(_shortcutA);

      expect(question.notations, [
        for (final notation in defaultEdgeShortcuts['A']!)
          SetupAlgorithm.parse(notation).toString(),
      ]);
    });

    test('la parità è una domanda sola che accetta tutte le varianti', () {
      final questions = SetupMovesExercise.questionsOf(data);

      final parity = questions.where(
        (question) => question.entry.kind == SetupMovesKind.parityAlgorithm,
      );

      expect(parity, hasLength(1));
      expect(parity.single.entry, _parity);
      expect(parity.single.alternatives, hasLength(3));
    });

    test('le voci senza mosse non fanno domanda', () {
      final entries = [
        for (final question in SetupMovesExercise.questionsOf(data))
          question.entry,
      ];

      expect(entries, isNot(contains(_edgeD)));
      expect(entries, isNot(contains(_cornerV)));
      expect(entries, contains(_edgeL));
    });

    test('una variante senza mosse non è tra le alternative', () {
      const second = SetupMovesEntry.parityAlgorithm(1);
      data = data.replaced(second, SetupAlgorithm.parse(''));

      expect(questionOf(_parity).alternatives, hasLength(2));
    });

    test('se solo la seconda variante ha mosse la voce si chiede', () {
      const third = SetupMovesEntry.parityAlgorithm(2);
      data = data.replaced(_parity, SetupAlgorithm.parse(''));
      data = data.replaced(third, SetupAlgorithm.parse(''));

      expect(questionOf(_parity).alternatives, hasLength(1));
    });

    test('senza mosse in nessuna voce non ci sono domande', () {
      expect(SetupMovesExercise.questionsOf(_almostEmpty()), isEmpty);
    });
  });

  group('SetupMovesExercise: scelta della domanda', () {
    test('la prima domanda è tra quelle possibili', () {
      var seenMax = -1;
      final exercise = SetupMovesExercise(
        manager,
        () => data,
        nextInt: (max) {
          seenMax = max;
          return 0;
        },
      );
      addTearDown(exercise.dispose);
      final questions = SetupMovesExercise.questionsOf(data);

      expect(seenMax, questions.length);
      expect(exercise.question!.entry, questions.first.entry);
      expect(exercise.isAnswered, isFalse);
      expect(exercise.outcome, isNull);
    });

    test('la domanda seguente è diversa dalla precedente', () {
      final questions = SetupMovesExercise.questionsOf(data);
      final exercise = SetupMovesExercise(
        manager,
        () => data,
        nextInt: (max) => 0,
      );
      addTearDown(exercise.dispose);
      final asked = [exercise.question!.entry];

      for (var i = 0; i < 2; i++) {
        exercise.reveal();
        exercise.next();
        asked.add(exercise.question!.entry);
      }

      expect(asked, [
        questions[0].entry,
        questions[1].entry,
        questions[0].entry,
      ]);
    });

    test('con una sola domanda possibile si ripete', () {
      data = _almostEmpty(edgeAlgorithm: 'R U');
      final exercise = SetupMovesExercise(
        manager,
        () => data,
        nextInt: (max) => 0,
      );
      addTearDown(exercise.dispose);
      expect(exercise.question!.entry, _edgeAlgorithm);

      exercise.reveal();
      exercise.next();

      expect(exercise.question!.entry, _edgeAlgorithm);
      expect(exercise.isAnswered, isFalse);
    });

    test('finché la domanda è aperta next non cambia niente', () {
      final exercise = asking(_edgeL);

      exercise.next();

      expect(exercise.question!.entry, _edgeL);
      expect(exercise.isAnswered, isFalse);
    });

    test('senza domande non si controlla e non si mostra niente', () {
      data = _almostEmpty();
      final exercise = SetupMovesExercise(
        manager,
        () => data,
        nextInt: (_) => fail('Nessuna domanda da scegliere'),
      );
      addTearDown(exercise.dispose);

      expect(exercise.question, isNull);
      expect(exercise.check(), isNull);
      expect(exercise.reveal(), isNull);
      expect(exercise.answered, 0);
    });
  });

  group('SetupMovesExercise: le mosse eseguite sul cubo', () {
    test('le mosse del cubo si accumulano e si scrivono unite', () async {
      await connectCube();
      final exercise = asking(_edgeL);

      await perform('R');
      await perform('R');
      expect(exercise.performedText, 'R2');
      expect(exercise.performedCount, 1);
      await perform('U');

      expect(exercise.performedText, 'R2 U');
      expect(exercise.performedCount, 2);
      expect(exercise.performedCubeMoves, readMoves('R R U'));
    });

    test('si scrivono con i nomi che vede chi tiene il cubo', () async {
      await connectCube();
      final exercise = asking(_edgeL, orientation: _yellowTop());

      await perform('R U');

      expect(exercise.performedText, 'L D');
      expect(exercise.performedCubeMoves, readMoves('R U'));
    });

    test('a domanda chiusa le mosse non si accumulano più', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L'");
      exercise.check();

      await perform('R U');

      expect(exercise.performedCubeMoves, readMoves("L'"));
    });

    test('la domanda nuova parte senza mosse', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform('R U');
      exercise.reveal();

      exercise.next();

      expect(exercise.performedCubeMoves, isEmpty);
      expect(exercise.performedText, '');
      expect(exercise.performedCount, 0);
    });

    test('ricominciare toglie le mosse e lascia la domanda aperta', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform('R U');

      exercise.retry();

      expect(exercise.performedCubeMoves, isEmpty);
      expect(exercise.isAnswered, isFalse);
      expect(exercise.answered, 0);
      await perform("L'");
      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('ricominciare a domanda chiusa non cambia niente', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L'");
      exercise.check();
      final changes = collect(exercise.changes);

      exercise.retry();
      await settle();

      expect(exercise.performedCubeMoves, readMoves("L'"));
      expect(exercise.outcome, ExerciseOutcome.correct);
      expect(changes, isEmpty);
    });

    test('il cubo non connesso non manda mosse e lo si vede', () async {
      final exercise = asking(_edgeL);
      expect(exercise.isConnected, isFalse);
      final changes = collect(exercise.changes);

      await connectCube();

      expect(exercise.isConnected, isTrue);
      expect(changes, isNotEmpty);
      connection.dropConnection();
      await settle();
      expect(exercise.isConnected, isFalse);
    });
  });

  group('SetupMovesExercise: il controllo', () {
    test('le stesse mosse eseguite sul cubo sono giuste', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L'");

      final outcome = exercise.check();

      expect(outcome, ExerciseOutcome.correct);
      expect(exercise.outcome, ExerciseOutcome.correct);
      expect(exercise.isAnswered, isTrue);
      expect(exercise.correct, 1);
      expect(exercise.answered, 1);
    });

    test("senza mosse eseguite non c'è niente da controllare", () {
      final exercise = asking(_edgeL);

      expect(exercise.check(), isNull);
      expect(exercise.isAnswered, isFalse);
      expect(exercise.answered, 0);
    });

    test('mosse diverse sono sbagliate', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform('R2 U2');

      final outcome = exercise.check();

      expect(outcome, ExerciseOutcome.wrong);
      expect(outcome!.isRight, isFalse);
      expect(exercise.correct, 0);
      expect(exercise.answered, 1);
    });

    test('mosse di meno o di più sono sbagliate', () async {
      await connectCube();
      data = data.replaced(_edgeL, SetupAlgorithm.parse('R U'));
      final shorter = asking(_edgeL);
      await perform('R');
      expect(shorter.check(), ExerciseOutcome.wrong);

      final longer = asking(_edgeL);
      await perform('R U R');
      expect(longer.check(), ExerciseOutcome.wrong);
    });

    test('un mezzo giro è giusto in entrambi i versi', () async {
      await connectCube();
      data = data.replaced(_edgeL, SetupAlgorithm.parse('R2 U'));
      final clockwise = asking(_edgeL);
      await perform('R2 U');
      expect(clockwise.check(), ExerciseOutcome.correct);

      final counter = asking(_edgeL);
      await perform('R2 U', half: Turn.counterclockwise);
      expect(counter.check(), ExerciseOutcome.correct);
    });

    test('una wide scritta si esegue con le mosse del cubo', () async {
      await connectCube();
      data = data.replaced(_edgeL, SetupAlgorithm.parse(_wide));
      final exercise = asking(_edgeL);
      await perform(_wideOnCube);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('il nome delle mosse segue come si tiene il cubo', () async {
      await connectCube();
      final exercise = asking(_edgeL, orientation: _yellowTop());
      await perform("R'");

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('cambiando presa le stesse mosse non vanno', () async {
      await connectCube();
      final exercise = asking(_edgeL, orientation: _yellowTop());
      await perform("L'");

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test('dopo il controllo un altro controllo non cambia niente', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform('R2 U2');
      exercise.check();

      expect(exercise.check(), isNull);
      expect(exercise.outcome, ExerciseOutcome.wrong);
      expect(exercise.answered, 1);
    });

    test('le mosse in uso sono quelle del momento della domanda', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      data = data.replaced(_edgeL, SetupAlgorithm.parse('R U'));
      await perform("L'");

      expect(exercise.check(), ExerciseOutcome.correct);
    });
  });

  group('SetupMovesExercise: le alternative', () {
    test('della scorciatoia A vale la seconda variante', () async {
      await connectCube();
      final exercise = asking(_shortcutA);
      await perform(defaultEdgeShortcuts['A']![1]);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('della scorciatoia A vale la prima variante', () async {
      await connectCube();
      final exercise = asking(_shortcutA);
      await performCube(onCube(defaultEdgeShortcuts['A']![0]));

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('di una scorciatoia non vale una mossa diversa', () async {
      await connectCube();
      final exercise = asking(_shortcutA);
      await perform("R U R' U'");

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test('della parità vale ognuna delle tre varianti', () async {
      await connectCube();
      for (final notation in defaultParityAlgorithms) {
        final exercise = asking(_parity);
        await performCube(onCube(notation));

        expect(exercise.check(), ExerciseOutcome.correct, reason: notation);
      }
    });

    test('di un algoritmo senza varianti vale solo quello', () async {
      await connectCube();
      final exercise = asking(_edgeAlgorithm);
      await performCube(onCube(defaultParityAlgorithms.first));

      expect(exercise.check(), ExerciseOutcome.wrong);
    });
  });

  group('SetupMovesExercise: mosse mostrate e punteggio', () {
    test('mostrare le mosse chiude la domanda come sbagliata', () {
      final exercise = asking(_edgeL);

      final outcome = exercise.reveal();

      expect(outcome, ExerciseOutcome.revealed);
      expect(outcome!.isRight, isFalse);
      expect(exercise.isAnswered, isTrue);
      expect(exercise.correct, 0);
      expect(exercise.answered, 1);
    });

    test('dopo le mosse mostrate non si controlla né si mostra ancora', () {
      final exercise = asking(_edgeL);
      exercise.reveal();

      expect(exercise.reveal(), isNull);
      expect(exercise.check(), isNull);
      expect(exercise.answered, 1);
    });

    test('il punteggio somma le domande della sessione', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L'");
      exercise.check();
      exercise.next();
      exercise.reveal();
      exercise.next();
      await performCube(onCube(exercise.question!.notations.first));
      exercise.check();

      expect(exercise.correct, 2);
      expect(exercise.answered, 3);
    });

    test('solo la risposta giusta conta come giusta', () {
      expect(ExerciseOutcome.correct.isRight, isTrue);
      expect(ExerciseOutcome.wrong.isRight, isFalse);
      expect(ExerciseOutcome.revealed.isRight, isFalse);
    });
  });

  group('SetupMovesExercise: cambiamenti', () {
    test('ogni mossa, esito e domanda nuova dà un evento', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      final changes = collect(exercise.changes);

      await perform("L'");
      expect(changes, hasLength(1));
      exercise.check();
      await settle();
      expect(changes, hasLength(2));
      exercise.next();
      await settle();

      expect(changes, hasLength(3));
    });

    test('dopo dispose le mosse non arrivano più', () async {
      await connectCube();
      final exercise = asking(_edgeL);

      await exercise.dispose();
      await perform('R U');

      expect(exercise.performedCubeMoves, isEmpty);
    });
  });
}
