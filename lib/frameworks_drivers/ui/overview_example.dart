import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_pair.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/scramble_guide.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/word_associations.dart';
import 'package:blindsolveit/interface_adapters/presenters/attempt_view_state.dart';

/// Una solve d'esempio, come la mostrano lo storico e la revisione.
///
/// Sono dati inventati, solo per la panoramica della guida: non vengono né
/// dal database né dal cubo.
final class ExampleSolve {
  ExampleSolve({
    required this.outcome,
    required this.savedAt,
    required this.memo,
    required this.execution,
    this.officialExtra,
    this.causes = const {},
    this.note = '',
  });

  /// L'esito della solve.
  final Outcome outcome;

  /// L'istante del salvataggio, in UTC.
  final DateTime savedAt;

  /// I tempi di memo e di esecuzione.
  final Duration memo;
  final Duration execution;

  /// Il tempo aggiunto dalla penalità, per un +2; `null` negli altri casi.
  final Duration? officialExtra;

  /// Le cause scelte dall'utente, nessuna se non ne ha scelte.
  final Set<ErrorCause> causes;

  /// La nota dell'utente; vuota se non ne ha scritte.
  final String note;

  /// Il tempo totale: memo più esecuzione.
  Duration get total => memo + execution;

  /// Il tempo ufficiale: nessuno per un DNF, il totale con la penalità per
  /// un +2, il totale per un successo.
  Duration? get official => switch (outcome) {
    Outcome.dnf => null,
    Outcome.plusTwo => total + (officialExtra ?? Duration.zero),
    Outcome.success => total,
  };
}

/// I dati d'esempio che le repliche della panoramica mostrano al posto di
/// quelli veri. Stanno tutti qui, in un posto solo, perché si possano leggere
/// e cambiare senza toccare le repliche.
abstract final class OverviewExample {
  /// Il nome del cubo connesso.
  static const cubeName = 'GAN i4';

  /// Il nome di un altro cubo trovato dalla ricerca.
  static const otherCubeName = 'GAN i3';

  /// La batteria del cubo, in percentuale.
  static const battery = 80;

  /// Le mosse che separano il cubo d'esempio dal cubo risolto.
  static const cubeMoves = [
    Move(Face.right, Turn.clockwise),
    Move(Face.up, Turn.clockwise),
    Move(Face.right, Turn.counterclockwise),
    Move(Face.up, Turn.counterclockwise),
  ];

  /// Lo stato del cubo d'esempio: risolto, poi le [cubeMoves].
  static CubeState get cubeState =>
      cubeMoves.fold(CubeState.solved, (state, move) => state.apply(move));

  /// I passi di uno scramble a metà: i primi tre eseguiti, il quarto da fare.
  static const scrambleSteps = [
    ScrambleStep('R', ScrambleMoveStatus.done),
    ScrambleStep('U2', ScrambleMoveStatus.done),
    ScrambleStep("F'", ScrambleMoveStatus.done),
    ScrambleStep('D', ScrambleMoveStatus.pending),
    ScrambleStep('L2', ScrambleMoveStatus.pending),
    ScrambleStep('B', ScrambleMoveStatus.pending),
    ScrambleStep("R'", ScrambleMoveStatus.pending),
    ScrambleStep('U', ScrambleMoveStatus.pending),
  ];

  /// Lo scramble della solve rivista, in notazione.
  static const scramble = "R U2 F' D L2 B R' U";

  /// Il tempo che scorre in memo, nel cronometro d'esempio.
  static const timer = Duration(seconds: 41, milliseconds: 300);

  /// Il successo dello storico, che è anche il risultato del tentativo.
  static final successSolve = ExampleSolve(
    outcome: Outcome.success,
    savedAt: DateTime.utc(2026, 11, 20, 18, 30),
    memo: const Duration(seconds: 38, milliseconds: 412),
    execution: const Duration(seconds: 52, milliseconds: 736),
  );

  /// Il +2 dello storico.
  static final plusTwoSolve = ExampleSolve(
    outcome: Outcome.plusTwo,
    savedAt: DateTime.utc(2026, 11, 19, 21, 5),
    memo: const Duration(seconds: 40, milliseconds: 100),
    execution: const Duration(seconds: 53, milliseconds: 660),
    officialExtra: const Duration(seconds: 2),
  );

  /// Il DNF dello storico, con le cause e la nota: è la solve che mostra
  /// anche la revisione.
  static final dnfSolve = ExampleSolve(
    outcome: Outcome.dnf,
    savedAt: DateTime.utc(2026, 11, 18, 17, 42),
    memo: const Duration(seconds: 44, milliseconds: 870),
    execution: const Duration(minutes: 1, seconds: 2, milliseconds: 315),
    causes: {ErrorCause.memo, ErrorCause.recall},
    note: 'Ho dimenticato una lettera dopo il primo ciclo.',
  );

  /// Le tre solve dello storico, dalla più recente.
  static final solves = [successSolve, plusTwoSolve, dnfSolve];

  /// La posizione e la lunghezza della riproduzione d'esempio.
  static const replayPosition = 12;
  static const replayLength = 38;

  /// Le mosse dei due blocchi mostrati nella revisione: spigoli, lettera L, e
  /// angoli, lettera W.
  static const edgeBlockLetter = 'L';
  static const edgeBlockSetup = ["L'"];
  static const edgeBlockAlgorithm = [
    'R',
    'U',
    "R'",
    "U'",
    "R'",
    'F',
    'R2',
    "U'",
    "R'",
    "U'",
    'R',
    'U',
    "R'",
    "F'",
  ];
  static const edgeBlockUndo = ['L'];
  static const cornerBlockLetter = 'W';
  static const cornerBlockSetup = ["D'"];
  static const cornerBlockAlgorithm = [
    'R',
    "U'",
    "R'",
    "U'",
    'R',
    'U',
    "R'",
    "F'",
    'R',
    'U',
    "R'",
    "U'",
    "R'",
    'F',
    'R',
  ];
  static const cornerBlockUndo = ['D'];

  /// Le mosse di una trascrizione in corso o finita.
  static const transcription = "R U R' U' R' F R2";
  static const transcriptionMoves = 7;

  /// Le voci mostrate nell'elenco delle setup moves e degli algoritmi, con
  /// le loro mosse: due setup degli spigoli, uno degli angoli e l'algoritmo
  /// di scambio degli spigoli.
  static const setupRows = [
    (SetupMovesEntry.edgeSetup('L'), "L'"),
    (SetupMovesEntry.edgeSetup('R'), 'L'),
    (SetupMovesEntry.cornerSetup('W'), "D'"),
    (SetupMovesEntry.edgeAlgorithm(), "R U R' U' R' F R2 U' R' U' R U R' F'"),
  ];

  /// La voce di cui la replica mostra la modifica, con le sue mosse.
  static const editedEntry = SetupMovesEntry.edgeSetup('L');
  static const editedMoves = "L'";

  /// Le lettere della coppia mostrata nelle associazioni, e la sua parola.
  static const pairFirst = 'W';
  static const pairSecond = 'F';
  static const pairWord = 'Wafer';

  /// Le lettere delle righe e delle colonne della tabella d'esempio.
  static const tableLetters = ['A', 'B', 'C', 'D'];

  /// Le parole della tabella d'esempio, per le lettere A-D: una per cella, a
  /// righe; `null` è una coppia senza parola, in rosso.
  static const tableWords = [
    [null, 'Abete', 'Aceto', 'Addio'],
    ['Babà', null, 'Bacio', 'Banda'],
    [null, 'Cibo', null, 'Corda'],
    ['Dado', null, 'Dolce', null],
  ];

  /// Le associazioni d'esempio: le parole della tabella e quella della coppia
  /// mostrata, in tutto undici.
  static WordAssociations get associations => WordAssociations({
    for (var row = 0; row < tableLetters.length; row++)
      for (var column = 0; column < tableLetters.length; column++)
        LetterPair(tableLetters[row], tableLetters[column]):
            ?tableWords[row][column],
    LetterPair(pairFirst, pairSecond): pairWord,
  });
}
