import 'dart:async';
import 'dart:math';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_equivalence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_algorithm.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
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

/// Una domanda dell'esercizio: una voce di cui l'utente deve eseguire le mosse
/// sul cubo, con tutte le alternative che si accettano.
///
/// Le scorciatoie di una stessa lettera e gli algoritmi di parità hanno più
/// varianti: l'esercizio non ne chiede una in particolare, accetta
/// qualunque. Le [alternatives] sono perciò tutte le mosse in uso del gruppo
/// ([entry] ne è il rappresentante, la prima variante).
final class ExerciseQuestion {
  /// Crea la domanda di [entry], con le mosse accettate [alternatives].
  const ExerciseQuestion({required this.entry, required this.alternatives});

  /// La voce chiesta; per un gruppo di varianti, la prima.
  final SetupMovesEntry entry;

  /// Le mosse accettate, nella forma scritta: una per ogni variante in uso
  /// che abbia almeno una mossa. Mai vuota.
  final List<SetupAlgorithm> alternatives;

  /// Le mosse accettate, in notazione.
  List<String> get notations => [
    for (final alternative in alternatives) alternative.toString(),
  ];
}

/// L'esercizio sulle setup moves e sugli algoritmi, con una sola modalità:
/// l'utente esegue le mosse sul cubo e l'app controlla che coincidano con
/// quelle in uso.
///
/// Realizza l'esercizio del componente SetupMovesManager e, come
/// `MoveTranscriptionService`, ascolta le mosse di [ConnectionManager] senza
/// conoscere Bluetooth né schermate.
///
/// **Le domande.** Ogni domanda è una voce scelta a caso, mai uguale alla
/// precedente se ce n'è un'altra. Le voci senza mosse (i setup delle lettere
/// il cui sticker sta già nel bersaglio) non si chiedono. Le voci con
/// varianti (le scorciatoie di una lettera, la parità) sono una domanda sola
/// che accetta qualunque variante: l'utente esegue quella che preferisce e non
/// gli si chiede mai "la variante 2". Le mosse giuste sono quelle in uso al
/// momento della domanda.
///
/// **Il confronto.** Finché la domanda è aperta le mosse del cubo si
/// accumulano. Con [check] si confrontano, nella forma del cubo, con quelle di
/// ogni alternativa, convertita con l'orientamento con cui l'utente tiene il
/// cubo: bastano le stesse mosse a meno dell'equivalenza di
/// `MoveEquivalence` (`R R` è `R2`, facce opposte in qualunque ordine).
/// Come per la trascrizione, il cubo non comunica le rotazioni: non si
/// controllano.
///
/// Le domande chiuse si contano ([answered]) e quelle giuste anche
/// ([correct]); i contatori valgono per la sessione e non si salvano.
class SetupMovesExercise {
  /// Crea l'esercizio e sceglie la prima domanda. Le mosse in uso si leggono
  /// con [_readData] a ogni domanda. [initialOrientation] è come l'utente
  /// tiene il cubo (di norma la sua preferenza). Con [nextInt] (da 0 escluso
  /// il massimo) si sceglie tra le domande possibili: senza, a caso.
  SetupMovesExercise(
    this._manager,
    this._readData, {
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

  final ConnectionManager _manager;
  final SetupMovesData Function() _readData;
  final int Function(int max) _nextInt;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();
  final List<Move> _performed = [];

  final Orientation _orientation;
  ExerciseQuestion? _question;
  ExerciseOutcome? _outcome;
  int _correct = 0;
  int _answered = 0;

  /// La domanda in corso, o null se nessuna voce ha mosse da chiedere.
  ExerciseQuestion? get question => _question;

  /// L'esito della domanda, o null finché è aperta.
  ExerciseOutcome? get outcome => _outcome;

  /// Vero se la domanda in corso è chiusa (con un controllo o mostrando le
  /// mosse).
  bool get isAnswered => _outcome != null;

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

  /// Le risposte giuste della sessione.
  int get correct => _correct;

  /// Le domande chiuse nella sessione, giuste o no.
  int get answered => _answered;

  /// Un evento a ogni cambiamento: una mossa, una domanda, un esito, la
  /// connessione. Flusso broadcast.
  Stream<void> get changes => _changes.stream;

  List<FaceMove> get _performedWritten =>
      MoveTranscriptionService.transcribe(_performed, _orientation);

  /// Le domande possibili con le mosse [data]: una per voce, con le varianti
  /// raggruppate, e solo quelle che hanno almeno una mossa. Nell'ordine in cui
  /// [SetupMovesData.entries] dà le voci.
  static List<ExerciseQuestion> questionsOf(SetupMovesData data) {
    final groups = <String, List<SetupMovesEntry>>{};
    for (final entry in data.entries) {
      (groups[_groupOf(entry)] ??= []).add(entry);
    }
    final questions = <ExerciseQuestion>[];
    for (final entries in groups.values) {
      final alternatives = [
        for (final entry in entries)
          if (!data.algorithmOf(entry)!.isEmpty) data.algorithmOf(entry)!,
      ];
      if (alternatives.isNotEmpty) {
        questions.add(
          ExerciseQuestion(entry: entries.first, alternatives: alternatives),
        );
      }
    }
    return questions;
  }

  /// Il gruppo di alternative di [entry]: le varianti di una scorciatoia hanno
  /// la stessa lettera, quelle della parità sono tutte insieme.
  static String _groupOf(SetupMovesEntry entry) => switch (entry.kind) {
    SetupMovesKind.edgeShortcut => 'shortcut-${entry.letter}',
    SetupMovesKind.parityAlgorithm => 'parity',
    _ => '${entry.kind.name}-${entry.letter ?? ''}',
  };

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

  /// Passa alla domanda seguente: una voce con almeno una mossa, diversa dalla
  /// precedente se ce n'è un'altra. Non fa nulla finché la domanda in corso
  /// non è chiusa.
  void next() {
    if (_question != null && _outcome == null) {
      return;
    }
    final candidates = questionsOf(_readData());
    if (candidates.length > 1) {
      candidates.removeWhere((question) => question.entry == _question?.entry);
    }
    _outcome = null;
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
    final matches = question.alternatives.any(
      (alternative) => alternative
          .toMoveSequence(start: _orientation)
          .cubeMoves
          .isEquivalentTo(_performed),
    );
    final outcome = matches ? ExerciseOutcome.correct : ExerciseOutcome.wrong;
    _close(outcome);
    return outcome;
  }

  /// Mostra le mosse in uso senza controllare: la domanda si chiude e conta
  /// come sbagliata. Dà [ExerciseOutcome.revealed], o null se non c'è una
  /// domanda aperta.
  ExerciseOutcome? reveal() {
    if (_question == null || isAnswered) {
      return null;
    }
    _close(ExerciseOutcome.revealed);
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

  void _close(ExerciseOutcome outcome) {
    _outcome = outcome;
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
