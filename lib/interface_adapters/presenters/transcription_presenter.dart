import 'dart:async';

import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/interface_adapters/presenters/transcription_view_state.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';

/// Il presenter della schermata della trascrizione delle mosse.
///
/// Sta tra la schermata e il [MoveTranscriptionService]: traduce le sue fasi e
/// il suo testo in un [TranscriptionViewState] e inoltra i comandi
/// dell'utente. Non decide niente della trascrizione: le regole (la fusione
/// delle mosse, l'equivalenza della riscrittura) sono del servizio.
///
/// **Una sola attività sulle mosse alla volta.** La schermata della
/// trascrizione è l'unica che comanda il servizio, e si apre sopra la
/// schermata iniziale: per cominciare un'altra attività bisogna chiuderla, e
/// chiuderla è [leave], che toglie la trascrizione in corso.
///
/// **Cambiamenti.** Ogni cambiamento del servizio (fase, orientamento, mosse,
/// riscrittura) dà un nuovo stato su [changes]; il presenter ne aggiunge uno
/// solo per l'avviso del cubo non connesso, che è suo e non del servizio.
final class TranscriptionPresenter {
  /// Crea il presenter sopra [_service] e si mette in ascolto dei suoi
  /// cambiamenti.
  TranscriptionPresenter(this._service) {
    _lastPhase = _service.phase;
    _subscription = _service.changes.listen((_) => _onServiceChanged());
  }

  final MoveTranscriptionService _service;
  late final StreamSubscription<void> _subscription;
  final StreamController<TranscriptionViewState> _changes =
      StreamController<TranscriptionViewState>.broadcast();

  /// Vero dopo un avvio rifiutato perché il cubo non è connesso.
  bool _startRefused = false;

  /// La fase dell'ultimo cambiamento del servizio: serve a riconoscere un
  /// cambio di fase, che toglie l'avviso del cubo non connesso.
  late TranscriptionPhase _lastPhase;

  /// Ciò che la schermata mostra adesso.
  TranscriptionViewState get state {
    final phase = _service.phase;
    return TranscriptionViewState(
      phase: phase,
      orientation: _service.orientation,
      text: _service.text,
      moveCount: _service.moves.length,
      cubeNotConnected: _startRefused && phase == TranscriptionPhase.idle,
      stoppedByDisconnection: _service.stoppedByDisconnection,
    );
  }

  /// Ogni nuova istantanea, a ogni cambiamento del servizio e a ogni avvio
  /// rifiutato. Flusso broadcast.
  Stream<TranscriptionViewState> get changes => _changes.stream;

  /// L'utente sceglie come tiene il cubo. Vale solo a riposo, prima di
  /// cominciare: a trascrizione cominciata non cambia niente.
  void chooseOrientation(Orientation orientation) {
    _service.chooseOrientation(orientation);
  }

  /// L'utente chiede di cominciare. Se il cubo non è connesso non parte e lo
  /// stato lo segnala con `cubeNotConnected`.
  void start() {
    final started = _service.start();
    if (!started && _service.phase == TranscriptionPhase.idle) {
      _startRefused = true;
      _emit();
    }
  }

  /// L'utente chiude la trascrizione: da qui in poi si può riscrivere.
  void finish() => _service.finish();

  /// L'utente chiede una trascrizione nuova: toglie quella finita e torna a
  /// riposo, con l'orientamento di prima.
  void reset() => _service.reset();

  /// L'utente chiede di sostituire la trascrizione con [notation]. Dà l'esito
  /// del servizio (vedi [RewriteResult]): solo se è accettata il testo
  /// cambia.
  RewriteResult rewrite(String notation) => _service.rewrite(notation);

  /// L'utente lascia la schermata: la trascrizione, in corso o finita, si
  /// toglie e tutto torna a riposo, perché alla prossima apertura la
  /// schermata riparta pulita.
  void leave() {
    _startRefused = false;
    _service.reset();
  }

  /// Smette di ascoltare il servizio e chiude [changes]. Non tocca il
  /// servizio, che ha un altro proprietario.
  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }

  void _onServiceChanged() {
    final phase = _service.phase;
    if (phase != _lastPhase) {
      _lastPhase = phase;
      _startRefused = false;
    }
    _emit();
  }

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(state);
    }
  }
}
