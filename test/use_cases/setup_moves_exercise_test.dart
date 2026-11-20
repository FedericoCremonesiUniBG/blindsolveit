import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/exercise_report.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';
import 'package:blindsolveit/use_cases/old_pochmann_defaults.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

import '../fixtures/fake_cube_connection.dart';
import '../fixtures/move_text.dart';
import '../fixtures/quarter_turns.dart';
import '../fixtures/setup_moves_data_of.dart';
import '../fixtures/stream_helpers.dart';

const _cube = FoundCube(id: 'cube-1', name: 'GANi4_prova');

const _edgeA = SetupMovesEntry.edgeSetup('A');
const _edgeC = SetupMovesEntry.edgeSetup('C');
const _edgeD = SetupMovesEntry.edgeSetup('D');
const _edgeL = SetupMovesEntry.edgeSetup('L');
const _cornerG = SetupMovesEntry.cornerSetup('G');
const _cornerV = SetupMovesEntry.cornerSetup('V');
const _edgeAlgorithm = SetupMovesEntry.edgeAlgorithm();
const _cornerAlgorithm = SetupMovesEntry.cornerAlgorithm();
const _parity = SetupMovesEntry.parityAlgorithm(0);

/// Lo scambio completo della lettera L degli spigoli e della lettera G degli
/// angoli: setup, algoritmo e annullamento del setup, senza mosse wide.
const _edgeSwapL = "L' $defaultEdgeAlgorithm L";
const _cornerSwapG = "F' $defaultCornerAlgorithm F";

/// Lo scambio della lettera A degli spigoli scritto con le wide (`Lw2 D' L2`,
/// algoritmo, `L2 D Lw2`) e ciò che il cubo comunica eseguendolo: `Lw2`
/// arriva come `R2`, e fino alla wide seguente `U` e `D`, `F` e `B` si
/// scambiano.
const _edgeSwapAWritten = "Lw2 D' L2 $defaultEdgeAlgorithm L2 D Lw2";
const _edgeSwapAOnCube =
    "R2 U' L2 R D R' D' R' B R2 D' R' D' R D R' B' L2 U R2";

/// Giallo in alto e verde davanti: U e D si scambiano, R e L si scambiano.
Orientation _yellowTop() =>
    Orientation.fromTopAndFront(top: Face.down, front: Face.front);

/// Le righe di un resoconto, divise in setup, scambio e annullamento.
List<ExerciseLine> _lines(String setup, String algorithm, String undo) => [
  ExerciseLine(part: BlockPart.setup, text: setup),
  ExerciseLine(part: BlockPart.algorithm, text: algorithm),
  ExerciseLine(part: BlockPart.undo, text: undo),
];

/// La riga di un algoritmo eseguito da solo.
List<ExerciseLine> _algorithmLine(String text) => [
  ExerciseLine(part: BlockPart.algorithm, text: text),
];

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

  /// Le mosse del cubo di [notation], scritte come le vede chi tiene il cubo
  /// in posizione standard.
  String onCubeText(String notation) {
    return MoveTranscriptionService.transcribe(
      onCube(notation),
      Orientation.standard,
    ).join(' ');
  }

  /// Un esercizio la cui prima domanda è [first] e le seguenti sono sempre la
  /// prima possibile.
  SetupMovesExercise asking(
    SetupMovesEntry first, {
    ExerciseCategory category = ExerciseCategory.edges,
    Orientation orientation = Orientation.standard,
  }) {
    var calls = 0;
    final exercise = SetupMovesExercise(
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
    addTearDown(exercise.dispose);
    return exercise;
  }

  group('SetupMovesExercise: scelta della domanda', () {
    test("la prima domanda è tra quelle dell'ambito", () {
      var seenMax = -1;
      final exercise = SetupMovesExercise(
        manager,
        () => data,
        category: ExerciseCategory.edges,
        nextInt: (max) {
          seenMax = max;
          return 0;
        },
      );
      addTearDown(exercise.dispose);
      final questions = ExerciseQuestion.of(data, ExerciseCategory.edges);

      expect(seenMax, questions.length);
      expect(exercise.question!.entry, questions.first.entry);
      expect(exercise.isAnswered, isFalse);
      expect(exercise.outcome, isNull);
      expect(exercise.report, isNull);
    });

    test("ogni ambito chiede le domande dell'ambito", () {
      for (final category in ExerciseCategory.values) {
        final exercise = SetupMovesExercise(
          manager,
          () => data,
          category: category,
          nextInt: (max) => 0,
        );
        addTearDown(exercise.dispose);

        expect(exercise.category, category);
        expect(
          exercise.question!.entry,
          ExerciseQuestion.of(data, category).first.entry,
        );
      }
    });

    test('la domanda seguente è diversa dalla precedente', () {
      final questions = ExerciseQuestion.of(data, ExerciseCategory.edges);
      final exercise = SetupMovesExercise(
        manager,
        () => data,
        category: ExerciseCategory.edges,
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
      data = setupMovesDataOf(edgeAlgorithm: 'R U');
      final exercise = SetupMovesExercise(
        manager,
        () => data,
        category: ExerciseCategory.algorithms,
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
      data = setupMovesDataOf();
      final exercise = SetupMovesExercise(
        manager,
        () => data,
        category: ExerciseCategory.edges,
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
      await perform(_edgeSwapL);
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
      expect(exercise.outcome, ExerciseOutcome.wrong);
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

  group('SetupMovesExercise: il controllo dello scambio completo', () {
    test('setup, algoritmo e annullamento eseguiti sono giusti', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform(_edgeSwapL);

      expect(exercise.check(), ExerciseOutcome.correct);
      expect(exercise.outcome, ExerciseOutcome.correct);
      expect(exercise.correct, 1);
      expect(exercise.answered, 1);
    });

    test('il solo setup è sbagliato', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L'");

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test('il solo algoritmo, senza setup, è sbagliato', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform(defaultEdgeAlgorithm);

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test("senza l'annullamento del setup è sbagliato", () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L' $defaultEdgeAlgorithm");

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test('un setup diverso è sbagliato', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L $defaultEdgeAlgorithm L'");

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test("senza mosse eseguite non c'è niente da controllare", () {
      final exercise = asking(_edgeL);

      expect(exercise.check(), isNull);
      expect(exercise.isAnswered, isFalse);
      expect(exercise.answered, 0);
    });

    test('un mezzo giro è giusto in entrambi i versi', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform(_edgeSwapL, half: Turn.counterclockwise);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('una lettera con wide si esegue con le mosse del cubo', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await perform(_edgeSwapAOnCube);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('le mosse scritte con le wide non si eseguono come sono', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await perform("L2 D' L2 $defaultEdgeAlgorithm L2 D L2");

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test('il nome delle mosse segue come si tiene il cubo', () async {
      await connectCube();
      final exercise = asking(_edgeL, orientation: _yellowTop());
      await performCube(onCube(_edgeSwapL, orientation: _yellowTop()));

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('cambiando presa le stesse mosse non vanno', () async {
      await connectCube();
      final exercise = asking(_edgeL, orientation: _yellowTop());
      await perform(_edgeSwapL);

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
      await perform(_edgeSwapL);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('la lettera D si esegue con il solo algoritmo', () async {
      await connectCube();
      final exercise = asking(_edgeD);
      await perform(defaultEdgeAlgorithm);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test("l'angolo G si esegue con setup, algoritmo e annullamento", () async {
      await connectCube();
      final exercise = asking(_cornerG, category: ExerciseCategory.corners);
      await perform(_cornerSwapG);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test("il solo algoritmo non basta per l'angolo G", () async {
      await connectCube();
      final exercise = asking(_cornerG, category: ExerciseCategory.corners);
      await perform(defaultCornerAlgorithm);

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test("l'angolo V si esegue con il solo algoritmo", () async {
      await connectCube();
      final exercise = asking(_cornerV, category: ExerciseCategory.corners);
      await perform(defaultCornerAlgorithm);

      expect(exercise.check(), ExerciseOutcome.correct);
    });
  });

  group('SetupMovesExercise: le alternative', () {
    test('della lettera A vale la sequenza con le wide', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await performCube(onCube(_edgeSwapAWritten));

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('della lettera A vale la prima Ja', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await performCube(onCube(defaultEdgeShortcuts['A']![0]));

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('della lettera A vale la seconda Ja', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await perform(defaultEdgeShortcuts['A']![1]);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('della lettera C vale la Jb', () async {
      await connectCube();
      final exercise = asking(_edgeC);
      await perform(defaultEdgeShortcuts['C']![0]);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('della lettera C vale anche la sequenza con setup', () async {
      await connectCube();
      final exercise = asking(_edgeC);
      await performCube(onCube("Lw2 D L2 $defaultEdgeAlgorithm L2 D' Lw2"));

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test('la Jb non vale per la lettera A', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await perform(defaultEdgeShortcuts['C']![0]);

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    test('una scorciatoia con una mossa in più è sbagliata', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await perform("${defaultEdgeShortcuts['A']![1]} U");

      expect(exercise.check(), ExerciseOutcome.wrong);
    });

    for (var variant = 0; variant < 3; variant++) {
      test('della parità vale la variante ${variant + 1}', () async {
        await connectCube();
        final exercise = asking(_parity, category: ExerciseCategory.algorithms);
        await performCube(onCube(defaultParityAlgorithms[variant]));

        expect(exercise.check(), ExerciseOutcome.correct);
      });
    }

    test("dell'algoritmo degli spigoli vale solo quello", () async {
      await connectCube();
      final exercise = asking(
        _edgeAlgorithm,
        category: ExerciseCategory.algorithms,
      );
      await perform(defaultEdgeAlgorithm);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test("dell'algoritmo degli angoli vale quello degli angoli", () async {
      await connectCube();
      final exercise = asking(
        _cornerAlgorithm,
        category: ExerciseCategory.algorithms,
      );
      await perform(defaultCornerAlgorithm);

      expect(exercise.check(), ExerciseOutcome.correct);
    });

    test("quello degli spigoli non vale per gli angoli", () async {
      await connectCube();
      final exercise = asking(
        _cornerAlgorithm,
        category: ExerciseCategory.algorithms,
      );
      await perform(defaultEdgeAlgorithm);

      expect(exercise.check(), ExerciseOutcome.wrong);
    });
  });

  group('SetupMovesExercise: il resoconto', () {
    test("prima del controllo il resoconto non c'è", () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform(_edgeSwapL);

      expect(exercise.report, isNull);
    });

    test('una risposta giusta divide le mosse eseguite', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform(_edgeSwapL);

      exercise.check();

      expect(
        exercise.report!.performed,
        _lines("L'", defaultEdgeAlgorithm, 'L'),
      );
    });

    test('una risposta giusta dà solo le mosse salvate eseguite', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform(_edgeSwapL);

      exercise.check();

      expect(exercise.report!.saved, [_lines("L'", defaultEdgeAlgorithm, 'L')]);
      expect(exercise.report!.otherConvention, isFalse);
    });

    test('con una scorciatoia le salvate sono solo la scorciatoia', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      final shortcut = defaultEdgeShortcuts['A']![1];
      await perform(shortcut);

      exercise.check();

      final text = SetupAlgorithm.parse(shortcut).toString();
      expect(exercise.report!.performed, _algorithmLine(text));
      expect(exercise.report!.saved, [_algorithmLine(text)]);
      expect(exercise.report!.otherConvention, isFalse);
    });

    test('con le wide le mosse eseguite e salvate differiscono', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await perform(_edgeSwapAOnCube);

      exercise.check();

      final report = exercise.report!;
      expect(
        report.performed,
        _lines("R2 U' L2", "R D R' D' R' B R2 D' R' D' R D R' B'", 'L2 U R2'),
      );
      expect(report.saved, [
        _lines("Lw2 D' L2", defaultEdgeAlgorithm, 'L2 D Lw2'),
      ]);
      expect(report.otherConvention, isTrue);
    });

    test('una scorciatoia con x e wide segnala la convenzione', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      final shortcut = defaultEdgeShortcuts['A']![0];
      await performCube(onCube(shortcut));

      exercise.check();

      final report = exercise.report!;
      expect(report.performed, _algorithmLine(onCubeText(shortcut)));
      expect(report.saved, [
        _algorithmLine(SetupAlgorithm.parse(shortcut).toString()),
      ]);
      expect(report.otherConvention, isTrue);
    });

    test('senza setup il resoconto ha la sola riga dello scambio', () async {
      await connectCube();
      final exercise = asking(_edgeD);
      await perform(defaultEdgeAlgorithm);

      exercise.check();

      final line = _algorithmLine(defaultEdgeAlgorithm);
      expect(exercise.report!.performed, line);
      expect(exercise.report!.saved, [line]);
    });

    test('per gli angoli il resoconto ha le tre parti', () async {
      await connectCube();
      final exercise = asking(_cornerG, category: ExerciseCategory.corners);
      await perform(_cornerSwapG);

      exercise.check();

      final lines = _lines("F'", defaultCornerAlgorithm, 'F');
      expect(exercise.report!.performed, lines);
      expect(exercise.report!.saved, [lines]);
    });

    test('una cancellazione sul confine non divide le mosse', () async {
      await connectCube();
      data = data.replaced(_edgeL, SetupAlgorithm.parse("R'"));
      final exercise = asking(_edgeL);
      await perform("U R' U' R' F R2 U' R' U' R U R' F' R");

      final outcome = exercise.check();

      expect(outcome, ExerciseOutcome.correct);
      expect(exercise.report!.performed, const [
        ExerciseLine(text: "U R' U' R' F R2 U' R' U' R U R' F' R"),
      ]);
      expect(exercise.report!.saved, [_lines("R'", defaultEdgeAlgorithm, 'R')]);
    });

    test('una risposta sbagliata non divide le mosse eseguite', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L'");

      exercise.check();

      expect(exercise.report!.performed, const [ExerciseLine(text: "L'")]);
    });

    test('una risposta sbagliata dà tutti i modi accettati', () async {
      await connectCube();
      final exercise = asking(_edgeA);
      await perform('R U');

      exercise.check();

      final shortcuts = defaultEdgeShortcuts['A']!;
      final report = exercise.report!;
      expect(report.saved, [
        _lines("Lw2 D' L2", defaultEdgeAlgorithm, 'L2 D Lw2'),
        _algorithmLine(SetupAlgorithm.parse(shortcuts[0]).toString()),
        _algorithmLine(SetupAlgorithm.parse(shortcuts[1]).toString()),
      ]);
      expect(report.otherConvention, isFalse);
    });

    test('mostrare le mosse senza eseguirne lascia vuote le eseguite', () {
      final exercise = asking(_edgeL);

      exercise.reveal();

      expect(exercise.report!.performed, isEmpty);
      expect(exercise.report!.saved, [_lines("L'", defaultEdgeAlgorithm, 'L')]);
    });

    test('mostrare le mosse a metà non divide le eseguite', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L' R");

      exercise.reveal();

      expect(exercise.report!.performed, const [ExerciseLine(text: "L' R")]);
      expect(exercise.report!.otherConvention, isFalse);
    });

    test('la domanda nuova toglie il resoconto', () async {
      await connectCube();
      final exercise = asking(_edgeL);
      await perform("L'");
      exercise.check();
      expect(exercise.report, isNotNull);

      exercise.next();

      expect(exercise.report, isNull);
    });
  });

  group('SetupMovesExercise: mosse mostrate e punteggio', () {
    test('mostrare le mosse chiude la domanda come sbagliata', () {
      final exercise = asking(_edgeL);

      final outcome = exercise.reveal();

      expect(outcome, ExerciseOutcome.revealed);
      expect(exercise.outcome, ExerciseOutcome.revealed);
      expect(exercise.isAnswered, isTrue);
      expect(exercise.answered, 1);
      expect(exercise.correct, 0);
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
      await perform(_edgeSwapL);
      exercise.check();
      exercise.next();
      exercise.reveal();
      exercise.next();
      final written = exercise.question!.alternatives.first.written;
      await performCube(onCube(written.toString()));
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
