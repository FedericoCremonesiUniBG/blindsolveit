import 'dart:async';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_equivalence.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';

/// A che punto è la trascrizione.
enum TranscriptionPhase {
  /// Non è cominciata: si può scegliere l'orientamento e avviarla.
  idle,

  /// Le mosse del cubo si scrivono man mano che arrivano.
  recording,

  /// È finita: le mosse non arrivano più e la trascrizione si può riscrivere.
  finished,
}

/// L'esito di una riscrittura della trascrizione.
enum RewriteResult {
  /// La nuova scrittura dà le stesse mosse sul cubo e ha preso il posto della
  /// trascrizione.
  accepted,

  /// Il testo contiene qualcosa che non è una mossa.
  invalidNotation,

  /// Il testo è una notazione valida, ma sul cubo non fa le stesse mosse della
  /// trascrizione.
  notEquivalent,

  /// La trascrizione non è finita: si riscrive solo a trascrizione finita.
  notFinished,
}

/// Il caso d'uso della trascrizione di una sequenza di mosse: l'utente esegue
/// mosse sul cubo e l'app le scrive, in notazione, perché si possano copiare.
///
/// Realizza il componente MoveTranscriptionService del diagramma dei componenti.
/// Ascolta le mosse di [ConnectionManager] e non conosce Bluetooth né
/// schermate.
///
/// **Il ciclo.** Si parte da [TranscriptionPhase.idle] e si sceglie
/// l'orientamento ([chooseOrientation]); [start] avvia la trascrizione, che
/// resta in ascolto finché [finish] la chiude, o finché il cubo si disconnette
/// ([stoppedByDisconnection]); [reset] la toglie e torna a riposo, con
/// l'orientamento di prima. Le mosse che arrivano fuori da
/// [TranscriptionPhase.recording] si ignorano. Per tutta la durata è l'unica
/// attività sulle mosse: la regola di concorrenza la fanno rispettare la
/// navigazione e il presenter.
///
/// **Che cosa scrive.** Il cubo comunica solo quarti di giro di facce nominate
/// dal colore dei centri, quindi la trascrizione contiene solo mosse di
/// faccia: una `Uw` arriva come `D`, e `M` come `R L'`. Ogni mossa si scrive
/// con i nomi che l'utente vede, secondo l'orientamento scelto
/// ([Orientation.writtenFor]). Le mosse di fila sulla stessa faccia si
/// uniscono sommando i quarti di giro: `R R` è `R2`, `R' R'` è `R2`,
/// `R R R` è `R'`, e `R R'` sparisce, come nella forma canonica di
/// `MoveEquivalence`. Mosse su facce opposte non si uniscono: `R L R` resta
/// com'è.
///
/// **Riscrittura.** A trascrizione finita l'utente può riscriverla con le
/// mosse wide, gli strati centrali o le rotazioni. [rewrite] accetta la
/// nuova scrittura solo se, convertita nelle mosse del cubo con
/// l'orientamento scelto, è equivalente alle mosse che il cubo ha comunicato
/// (`MoveEquivalence.isEquivalentTo`): per esempio `Uw R U R' U' Uw'` al
/// posto di `D B U B' U' D'`. Una rotazione in più non cambia le mosse del
/// cubo, quindi è accettata. Dopo la riscrittura [text] e [moves] danno la
/// nuova scrittura.
class MoveTranscriptionService {
  /// Crea il servizio e si mette in ascolto delle mosse e della connessione
  /// di [_manager]. [initialOrientation] è l'orientamento di partenza (di
  /// norma la scelta salvata dell'utente).
  MoveTranscriptionService(
    this._manager, {
    Orientation initialOrientation = Orientation.standard,
  }) : _orientation = initialOrientation {
    _subscriptions.addAll([
      _manager.moves.listen(_onMove),
      _manager.statusChanges.listen(_onStatus),
    ]);
  }

  final ConnectionManager _manager;
  final List<StreamSubscription<Object?>> _subscriptions = [];
  final StreamController<void> _changes = StreamController<void>.broadcast();

  TranscriptionPhase _phase = TranscriptionPhase.idle;
  Orientation _orientation;
  final List<Move> _cubeMoves = [];
  List<FaceMove> _transcribed = const [];
  List<WrittenMove>? _rewritten;
  bool _stoppedByDisconnection = false;

  /// A che punto è la trascrizione.
  TranscriptionPhase get phase => _phase;

  /// L'orientamento con cui l'utente tiene il cubo: le mosse si scrivono con
  /// i nomi che vede lui.
  Orientation get orientation => _orientation;

  /// Le mosse che il cubo ha comunicato, in ordine, come quarti di giro nella
  /// forma del cubo. È ciò con cui si confronta ogni riscrittura.
  List<Move> get cubeMoves => List<Move>.unmodifiable(_cubeMoves);

  /// Le mosse della trascrizione: quelle di faccia scritte dal servizio, o la
  /// riscrittura accettata.
  List<WrittenMove> get moves =>
      List<WrittenMove>.unmodifiable(_rewritten ?? _transcribed);

  /// La trascrizione in notazione, con le mosse separate da uno spazio.
  String get text => moves.join(' ');

  /// Vero se la trascrizione è stata riscritta ([rewrite]).
  bool get isRewritten => _rewritten != null;

  /// Vero se la trascrizione si è chiusa perché il cubo si è disconnesso: le
  /// mosse scritte fino a lì restano.
  bool get stoppedByDisconnection => _stoppedByDisconnection;

  /// Un evento a ogni cambiamento: di fase, di orientamento, delle mosse e
  /// della riscrittura. Flusso broadcast.
  Stream<void> get changes => _changes.stream;

  /// Sceglie come l'utente tiene il cubo. Vale solo a riposo, prima di
  /// cominciare: dà falso, senza cambiare niente, se la trascrizione è
  /// cominciata.
  bool chooseOrientation(Orientation orientation) {
    if (_phase != TranscriptionPhase.idle) {
      return false;
    }
    if (orientation != _orientation) {
      _orientation = orientation;
      _notify();
    }
    return true;
  }

  /// Avvia la trascrizione, da zero. Dà falso, senza fare niente, se non è a
  /// riposo o se il cubo non è connesso.
  bool start() {
    if (_phase != TranscriptionPhase.idle || _manager.status is! Connected) {
      return false;
    }
    _phase = TranscriptionPhase.recording;
    _notify();
    return true;
  }

  /// Chiude la trascrizione: le mosse non arrivano più e si può riscrivere.
  /// Non fa niente se non è in corso.
  void finish() {
    if (_phase != TranscriptionPhase.recording) {
      return;
    }
    _phase = TranscriptionPhase.finished;
    _notify();
  }

  /// Toglie la trascrizione, anche finita, e torna a riposo. L'orientamento
  /// scelto resta.
  void reset() {
    if (_phase == TranscriptionPhase.idle) {
      return;
    }
    _phase = TranscriptionPhase.idle;
    _cubeMoves.clear();
    _transcribed = const [];
    _rewritten = null;
    _stoppedByDisconnection = false;
    _notify();
  }

  /// Prova a sostituire la trascrizione con [notation], scritta con le mosse
  /// che l'utente preferisce (wide, strati centrali, rotazioni). Vedi
  /// [RewriteResult] per gli esiti; solo con [RewriteResult.accepted] la
  /// trascrizione cambia.
  RewriteResult rewrite(String notation) {
    if (_phase != TranscriptionPhase.finished) {
      return RewriteResult.notFinished;
    }
    final List<WrittenMove> written;
    try {
      written = WrittenMove.parseAll(notation);
    } on FormatException {
      return RewriteResult.invalidNotation;
    }
    final converted = MoveSequence(written, start: _orientation);
    if (!converted.cubeMoves.isEquivalentTo(_cubeMoves)) {
      return RewriteResult.notEquivalent;
    }
    _rewritten = written;
    _notify();
    return RewriteResult.accepted;
  }

  /// Smette di ascoltare il [ConnectionManager] e chiude [changes]. Non
  /// chiude la connessione con il cubo.
  Future<void> dispose() async {
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    await _changes.close();
  }

  /// La trascrizione di [cubeMoves], con il cubo tenuto in [orientation]: ogni
  /// mossa con i nomi dell'utente e le mosse di fila sulla stessa faccia
  /// unite, sommando i quarti di giro.
  static List<FaceMove> transcribe(
    Iterable<Move> cubeMoves,
    Orientation orientation,
  ) {
    final merged = <FaceMove>[];
    for (final cubeMove in cubeMoves) {
      final move = orientation.writtenFor(cubeMove);
      if (merged.isEmpty || merged.last.face != move.face) {
        merged.add(move);
        continue;
      }
      final last = merged.removeLast();
      final quarters = (last.turn.quarters + move.turn.quarters) % 4;
      if (quarters != 0) {
        merged.add(FaceMove(move.face, _turnOf(quarters)));
      }
    }
    return merged;
  }

  /// Il giro che vale [quarters] quarti di giro orari, da 1 a 3.
  static Turn _turnOf(int quarters) {
    return Turn.values.singleWhere((turn) => turn.quarters == quarters);
  }

  void _onMove(TimedMove timed) {
    if (_phase != TranscriptionPhase.recording) {
      return;
    }
    _cubeMoves.add(timed.move);
    _transcribed = transcribe(_cubeMoves, _orientation);
    _notify();
  }

  void _onStatus(ConnectionStatus status) {
    if (_phase != TranscriptionPhase.recording || status is Connected) {
      return;
    }
    _phase = TranscriptionPhase.finished;
    _stoppedByDisconnection = true;
    _notify();
  }

  void _notify() {
    if (!_changes.isClosed) {
      _changes.add(null);
    }
  }
}
