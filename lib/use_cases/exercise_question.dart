import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/block_segmenter.dart';

/// Che cosa si allena nell'esercizio sulle setup moves e sugli algoritmi.
enum ExerciseCategory {
  /// Lo scambio completo di una lettera degli spigoli: setup, algoritmo e
  /// annullamento del setup, oppure una scorciatoia.
  edges,

  /// Lo scambio completo di una lettera degli angoli: setup, algoritmo e
  /// annullamento del setup.
  corners,

  /// Gli algoritmi da soli, senza setup: lo scambio degli spigoli (T-perm),
  /// quello degli angoli (Y-perm) e la parità.
  algorithms,
}

/// Un modo di rispondere a una domanda, nella forma scritta: le mosse che
/// l'utente deve eseguire sul cubo, divise nelle parti del blocco.
///
/// Lo scambio di una lettera ha tre parti: il setup che porta lo sticker nel
/// bersaglio, l'algoritmo che lo scambia con il buffer e l'annullamento del
/// setup, che rimette a posto il resto del cubo. Una scorciatoia o un
/// algoritmo da solo hanno la sola parte dell'algoritmo. Le parti senza mosse
/// non ci sono (il setup delle lettere D e V degli spigoli e degli angoli è
/// vuoto).
final class ExerciseSequence {
  /// Lo scambio di una lettera: il [setup], l'[algorithm] e l'annullamento del
  /// setup, che è l'inversa del setup.
  ExerciseSequence.withSetup(this.setup, this.algorithm) : undo = setup.inverse;

  /// Il solo [algorithm], senza setup né annullamento: una scorciatoia o un
  /// algoritmo eseguito da solo.
  ExerciseSequence.algorithmOnly(this.algorithm)
    : setup = SetupAlgorithm(const []),
      undo = SetupAlgorithm(const []);

  /// Le mosse del setup; vuote se non c'è.
  final SetupAlgorithm setup;

  /// Le mosse dell'algoritmo: mai vuote.
  final SetupAlgorithm algorithm;

  /// Le mosse dell'annullamento del setup; vuote se il setup lo è.
  final SetupAlgorithm undo;

  /// Tutte le mosse di fila nella forma scritta: setup, algoritmo e
  /// annullamento.
  SetupAlgorithm get written {
    return SetupAlgorithm([...setup.moves, ...algorithm.moves, ...undo.moves]);
  }

  /// Le parti che hanno mosse, nell'ordine in cui si eseguono, con le loro
  /// mosse nella forma scritta.
  List<(BlockPart, SetupAlgorithm)> get parts => [
    if (!setup.isEmpty) (BlockPart.setup, setup),
    (BlockPart.algorithm, algorithm),
    if (!undo.isEmpty) (BlockPart.undo, undo),
  ];

  /// Vero se la forma scritta usa mosse che il cubo non comunica come tali
  /// (wide, strati centrali, rotazioni): in quel caso le mosse eseguite sul
  /// cubo coincidono con quelle salvate ma si scrivono con un'altra
  /// convenzione.
  bool get usesOtherConvention =>
      written.moves.any((move) => move is! FaceMove);

  /// Tutta la sequenza convertita nella forma del cubo, per un cubo tenuto in
  /// [start]. Si converte in una volta sola, perché ogni wide o rotazione
  /// cambia il nome delle mosse che seguono.
  MoveSequence moveSequence(Orientation start) {
    return written.toMoveSequence(start: start);
  }

  /// Il modello della sequenza per dividere le mosse eseguite nelle sue parti
  /// (vedi `BlockSplitter`), per un cubo tenuto in [start]. Le lunghezze di
  /// setup e annullamento si contano in mosse del cubo, non in mosse scritte:
  /// una wide o uno strato centrale sono una o due mosse del cubo e una
  /// rotazione nessuna.
  BlockPattern pattern(BlockKind kind, Orientation start) {
    final sequence = moveSequence(start);
    final steps = sequence.cubeMovesByStep;
    final setupSteps = setup.moves.length;
    final algorithmSteps = algorithm.moves.length;
    var setupLength = 0;
    var undoLength = 0;
    for (var step = 0; step < steps.length; step++) {
      if (step < setupSteps) {
        setupLength += steps[step].length;
      } else if (step >= setupSteps + algorithmSteps) {
        undoLength += steps[step].length;
      }
    }
    return BlockPattern(
      kind: kind,
      moves: sequence.cubeMoves,
      setupLength: setupLength,
      undoLength: undoLength,
    );
  }
}

/// Una domanda dell'esercizio: una cosa da eseguire sul cubo, con tutti i modi
/// di eseguirla che si accettano.
///
/// Per una lettera degli spigoli le alternative sono lo scambio con setup,
/// algoritmo e annullamento e ognuna delle scorciatoie (Ja e Jb), che
/// sostituiscono tutto il blocco; per i soli algoritmi la parità ha una
/// alternativa per variante in uso. L'esercizio non chiede mai un'alternativa
/// in particolare: l'utente fa quella che preferisce.
final class ExerciseQuestion {
  /// Crea la domanda su [entry], di tipo [kind], con le [alternatives].
  const ExerciseQuestion({
    required this.entry,
    required this.kind,
    required this.alternatives,
  });

  /// Le domande possibili con le mosse di [data] per l'ambito [category].
  ///
  /// Nell'ambito degli spigoli e in quello degli angoli c'è una domanda per
  /// lettera, in ordine alfabetico, anche per le lettere senza setup (lo
  /// scambio è allora il solo algoritmo). Una lettera non ha domanda se non ha
  /// nessuna alternativa con mosse. Nei soli algoritmi ci sono, nell'ordine,
  /// quello degli spigoli, quello degli angoli e la parità, se hanno mosse.
  static List<ExerciseQuestion> of(
    SetupMovesData data,
    ExerciseCategory category,
  ) {
    return switch (category) {
      ExerciseCategory.edges => _edges(data),
      ExerciseCategory.corners => _corners(data),
      ExerciseCategory.algorithms => _algorithms(data),
    };
  }

  static List<ExerciseQuestion> _edges(SetupMovesData data) {
    final letters = {...data.edgeSetups.keys};
    letters.addAll(data.edgeShortcuts.keys);
    final questions = <ExerciseQuestion>[];
    for (final letter in [...letters]..sort()) {
      final setup = data.edgeSetups[letter];
      final shortcuts = data.edgeShortcuts[letter] ?? const <SetupAlgorithm>[];
      final alternatives = [
        if (setup != null && !data.edgeAlgorithm.isEmpty)
          ExerciseSequence.withSetup(setup, data.edgeAlgorithm),
        for (final shortcut in shortcuts)
          if (!shortcut.isEmpty) ExerciseSequence.algorithmOnly(shortcut),
      ];
      if (alternatives.isNotEmpty) {
        questions.add(
          ExerciseQuestion(
            entry: SetupMovesEntry.edgeSetup(letter),
            kind: BlockKind.edge,
            alternatives: alternatives,
          ),
        );
      }
    }
    return questions;
  }

  static List<ExerciseQuestion> _corners(SetupMovesData data) {
    if (data.cornerAlgorithm.isEmpty) {
      return <ExerciseQuestion>[];
    }
    return [
      for (final MapEntry(:key, :value) in data.cornerSetups.entries)
        ExerciseQuestion(
          entry: SetupMovesEntry.cornerSetup(key),
          kind: BlockKind.corner,
          alternatives: [
            ExerciseSequence.withSetup(value, data.cornerAlgorithm),
          ],
        ),
    ];
  }

  static List<ExerciseQuestion> _algorithms(SetupMovesData data) {
    final parity = [
      for (final algorithm in data.parityAlgorithms)
        if (!algorithm.isEmpty) ExerciseSequence.algorithmOnly(algorithm),
    ];
    return [
      if (!data.edgeAlgorithm.isEmpty)
        ExerciseQuestion(
          entry: const SetupMovesEntry.edgeAlgorithm(),
          kind: BlockKind.edge,
          alternatives: [ExerciseSequence.algorithmOnly(data.edgeAlgorithm)],
        ),
      if (!data.cornerAlgorithm.isEmpty)
        ExerciseQuestion(
          entry: const SetupMovesEntry.cornerAlgorithm(),
          kind: BlockKind.corner,
          alternatives: [ExerciseSequence.algorithmOnly(data.cornerAlgorithm)],
        ),
      if (parity.isNotEmpty)
        ExerciseQuestion(
          entry: const SetupMovesEntry.parityAlgorithm(0),
          kind: BlockKind.parity,
          alternatives: parity,
        ),
    ];
  }

  /// La cosa chiesta: la lettera degli spigoli o degli angoli (con la voce del
  /// suo setup, anche se la lettera non ha setup) oppure l'algoritmo da solo.
  /// Per la parità, la prima variante.
  final SetupMovesEntry entry;

  /// Se la domanda riguarda gli spigoli, gli angoli o la parità.
  final BlockKind kind;

  /// I modi accettati di eseguirla. Mai vuota.
  final List<ExerciseSequence> alternatives;
}
