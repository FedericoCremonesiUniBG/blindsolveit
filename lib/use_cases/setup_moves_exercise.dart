import 'dart:async';
import 'dart:math';

import 'package:blindsolveit/entities/block_split.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_equivalence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/block_splitter.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/exercise_report.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';

/// L'esito di una domanda dell'esercizio sulle setup moves e sugli algoritmi.
enum ExerciseOutcome {
  /// Le mosse eseguite sul cubo coincidono con quelle in uso, o con una delle
  /// alternative in uso.
  correct,

  /// Le mosse eseguite sul cubo non coincidono con nessuna di quelle in uso.
  wrong,

  /// L'utente ha chiesto di vedere le mosse senza controllare.
  revealed;

  /// Vero se la risposta è giusta.
  bool get isRight => this == correct;
}

/// L'esercizio sulle setup moves e sugli algoritmi, per un ambito: gli
/// spigoli, gli angoli oppure i soli algoritmi. L'utente esegue sul cubo lo
/// scambio completo e l'app controlla che coincida con quello in uso.
///
/// Realizza l'esercizio del componente SetupMovesManager e, come
/// `MoveTranscriptionService`, ascolta le mosse di [ConnectionManager] senza
/// conoscere Bluetooth né schermate.
///
/// **Le domande.** Ogni domanda è scelta a caso tra quelle dell'[category],
/// mai uguale alla precedente se ce n'è un'altra (vedi
/// `ExerciseQuestion.of`). Per una lettera si esegue lo scambio intero: il
/// setup, l'algoritmo e l'annullamento del setup, così il cubo resta circa
/// risolto; le scorciatoie e le varianti della parità si accettano al posto
/// della sequenza classica, e non si chiede mai una variante in particolare.
/// Le mosse giuste sono quelle in uso al momento della domanda.
///
/// **Il confronto.** Finché la domanda è aperta le mosse del cubo si
/// accumulano. Con [check] si confrontano, nella forma del cubo, con quelle di
/// ogni alternativa, convertita in una volta sola con l'orientamento con cui
/// l'utente tiene il cubo: bastano le stesse mosse a meno dell'equivalenza di
/// `MoveEquivalence` (`R R` è `R2`, facce opposte in qualunque ordine). Come
/// per la trascrizione, il cubo non comunica le rotazioni e non si controllano,
/// e non si controlla nemmeno lo stato del cubo: se lo scambio è sbagliato il
/// cubo resta rovinato e l'app non aiuta a rimetterlo a posto.
///
/// **Il resoconto.** Chiusa la domanda, [report] mette a confronto le mosse
/// eseguite sul cubo e quelle salvate in app (vedi `ExerciseReport`).
///
/// Le domande chiuse si contano ([answered]) e quelle giuste anche
/// ([correct]); i contatori valgono per questo esercizio e non si salvano.
class SetupMovesExercise {
  /// Crea l'esercizio dell'[category] e sceglie la prima domanda. Le mosse in
  /// uso si leggono con [_readData] a ogni domanda. [initialOrientation] è
  /// come l'utente tiene il cubo (di norma la sua preferenza). Con [nextInt]
  /// (da 0 escluso il massimo) si sceglie tra le domande possibili: senza, a
  /// caso.
  SetupMovesExercise(
    this._manager,
    this._readData, {
    required this.category,
    Orientation initialOrientation = Orientation.standard,
    int Function(int max)? nextInt,
  }) : _orientation = initialOrientation,
       _nextInt = nextInt ?? Random().nextInt {
    _subscriptions.addAll([
      _manager.moves.listen(_onMove),
      _manager.statusChanges.listen((_) => _notify()),
    ]);
    next();
  }

  /// L'ambito dell'esercizio.
  final ExerciseCategory category;

  final ConnectionManager _manager;
  final SetupMovesData Function() _readData;
  final int Function(int max) _nextInt;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final List<Move> _performed = [];

  final Orientation _orientation;
  ExerciseQuestion? _question;
  ExerciseOutcome? _outcome;
  ExerciseReport? _report;
  int _correct = 0;
  int _answered = 0;

  /// La domanda in corso, o null se l'ambito non ha niente da chiedere.
  ExerciseQuestion? get question => _question;

  /// L'esito della domanda, o null finché è aperta.
  ExerciseOutcome? get outcome => _outcome;

  /// Vero se la domanda in corso è chiusa (con un controllo o mostrando le
  /// mosse).
  bool get isAnswered => _outcome != null;

  /// Il resoconto della domanda chiusa, o null finché è aperta.
  ExerciseReport? get report => _report;

  /// Come l'utente tiene il cubo (di norma la sua preferenza): le mosse
  /// eseguite si scrivono con i nomi che vede lui, e le mosse in uso si
  /// convertono a partire da qui. Non cambia durante l'esercizio.
  Orientation get orientation => _orientation;

  /// Vero se il cubo è connesso, cioè se le mosse possono arrivare.
  bool get isConnected => _manager.status is Connected;

  /// Le mosse che il cubo ha comunicato durante la domanda, come quarti di
  /// giro nella forma del cubo.
  List<Move> get performedCubeMoves => List<Move>.unmodifiable(_performed);

  /// Le mosse eseguite, scritte con i nomi dell'utente e con le mosse di fila
  /// sulla stessa faccia unite (come nella trascrizione).
  String get performedText => _performedWritten.join(' ');

  /// Quante mosse ha [performedText].
  int get performedCount => _performedWritten.length;

  /// Le risposte giuste dell'esercizio.
  int get correct => _correct;

  /// Le domande chiuse nell'esercizio, giuste o no.
  int get answered => _answered;

  /// Un evento a ogni cambiamento: una mossa, una domanda, un esito, la
  /// connessione. Flusso broadcast.
  Stream<void> get changes => _changes.stream;

  List<FaceMove> get _performedWritten =>
      MoveTranscriptionService.transcribe(_performed, _orientation);

  /// Toglie le mosse eseguite finora e lascia la domanda aperta, per
  /// ricominciare. Non fa niente se la domanda è chiusa o non c'è nulla da
  /// togliere. Non conta come risposta.
  void retry() {
    if (_question == null || isAnswered || _performed.isEmpty) {
      return;
    }
    _performed.clear();
    _notify();
  }

  /// Passa alla domanda seguente, diversa dalla precedente se ce n'è
  /// un'altra. Non fa nulla finché la domanda in corso non è chiusa.
  void next() {
    if (_question != null && _outcome == null) {
      return;
    }
    final candidates = ExerciseQuestion.of(_readData(), category);
    if (candidates.length > 1) {
      candidates.removeWhere((question) => question.entry == _question?.entry);
    }
    _outcome = null;
    _report = null;
    _performed.clear();
    _question = candidates.isEmpty
        ? null
        : candidates[_nextInt(candidates.length)];
    _notify();
  }

  /// Confronta le mosse eseguite con quelle in uso e chiude la domanda. Dà
  /// l'esito, o null se non c'è una domanda aperta o non è stata eseguita
  /// nessuna mossa (non c'è niente da controllare).
  ExerciseOutcome? check() {
    final question = _question;
    if (question == null || isAnswered || _performed.isEmpty) {
      return null;
    }
    final matched = _matching(question);
    final outcome = matched == null
        ? ExerciseOutcome.wrong
        : ExerciseOutcome.correct;
    _close(outcome, _reportOf(question, matched));
    return outcome;
  }

  /// Mostra le mosse in uso senza controllare: la domanda si chiude e conta
  /// come sbagliata. Dà [ExerciseOutcome.revealed], o null se non c'è una
  /// domanda aperta.
  ExerciseOutcome? reveal() {
    final question = _question;
    if (question == null || isAnswered) {
      return null;
    }
    _close(ExerciseOutcome.revealed, _reportOf(question, null));
    return ExerciseOutcome.revealed;
  }

  /// Smette di ascoltare il [ConnectionManager] e chiude [changes]. Non
  /// chiude la connessione con il cubo.
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _changes.close();
  }

  /// La prima alternativa di [question] che le mosse eseguite eguagliano, o
  /// null se nessuna.
  ExerciseSequence? _matching(ExerciseQuestion question) {
    for (final alternative in question.alternatives) {
      final cubeMoves = alternative.moveSequence(_orientation).cubeMoves;
      if (cubeMoves.isEquivalentTo(_performed)) {
        return alternative;
      }
    }
    return null;
  }

  /// Il resoconto di [question]: con [matched] la risposta è giusta, senza no.
  ExerciseReport _reportOf(
    ExerciseQuestion question,
    ExerciseSequence? matched,
  ) {
    if (matched == null) {
      return ExerciseReport(
        performed: _unsplitLines(),
        saved: [for (final entry in question.alternatives) _linesOf(entry)],
        otherConvention: false,
      );
    }
    return ExerciseReport(
      performed: _splitLines(question, matched) ?? _unsplitLines(),
      saved: [_linesOf(matched)],
      otherConvention: matched.usesOtherConvention,
    );
  }

  /// Le mosse salvate di [sequence], una riga per parte.
  List<ExerciseLine> _linesOf(ExerciseSequence sequence) {
    return [
      for (final (part, algorithm) in sequence.parts)
        ExerciseLine(part: part, text: algorithm.toString()),
    ];
  }

  /// Le mosse eseguite in una riga sola, senza parti; nessuna riga se non ce
  /// ne sono.
  List<ExerciseLine> _unsplitLines() {
    return _performed.isEmpty ? const [] : [ExerciseLine(text: performedText)];
  }

  /// Le mosse eseguite divise nelle parti di [matched], o null se non si
  /// riesce a dividerle con certezza.
  ///
  /// Si divide con `BlockSplitter`, come nella revisione della solve, e poi
  /// si controlla che ogni pezzo sia equivalente alla parte del modello: se
  /// due parti vicine si sono annullate sul confine, o l'utente ha fatto lo
  /// scambio in un altro ordine, il confronto non regge e le mosse si
  /// mostrano senza dividerle.
  List<ExerciseLine>? _splitLines(
    ExerciseQuestion question,
    ExerciseSequence matched,
  ) {
    final pattern = matched.pattern(question.kind, _orientation);
    final split = const BlockSplitter().split(pattern, _performed);
    final model = pattern.moves;
    final setupEnd = pattern.setupLength;
    final undoStart = model.length - pattern.undoLength;
    final performedEnd = split.setup + split.algorithm;
    final pieces = {
      BlockPart.setup: (
        _performed.sublist(0, split.setup),
        model.sublist(0, setupEnd),
      ),
      BlockPart.algorithm: (
        _performed.sublist(split.setup, performedEnd),
        model.sublist(setupEnd, undoStart),
      ),
      BlockPart.undo: (
        _performed.sublist(performedEnd),
        model.sublist(undoStart),
      ),
    };
    final lines = <ExerciseLine>[];
    for (final MapEntry(key: part, value: (observed, expected))
        in pieces.entries) {
      if (!observed.isEquivalentTo(expected)) {
        return null;
      }
      final text = MoveTranscriptionService.transcribe(
        observed,
        _orientation,
      ).join(' ');
      if (text.isNotEmpty) {
        lines.add(ExerciseLine(part: part, text: text));
      }
    }
    return lines;
  }

  void _close(ExerciseOutcome outcome, ExerciseReport report) {
    _outcome = outcome;
    _report = report;
    _answered++;
    if (outcome.isRight) {
      _correct++;
    }
    _notify();
  }

  void _onMove(TimedMove timed) {
    if (_question == null || isAnswered) {
      return;
    }
    _performed.add(timed.move);
    _notify();
  }

  void _notify() {
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }
}
