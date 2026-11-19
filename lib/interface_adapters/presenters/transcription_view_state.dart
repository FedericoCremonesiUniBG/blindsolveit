import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart';

/// Tutto ciò che la schermata della trascrizione mostra, in un'istantanea.
///
/// La schermata sceglie cosa disegnare da [phase] e legge il resto solo dove
/// serve: l'orientamento e l'avviso del cubo non connesso a riposo, il testo e
/// il numero di mosse in corso e a trascrizione finita, la chiusura per
/// disconnessione a trascrizione finita.
final class TranscriptionViewState {
  const TranscriptionViewState({
    this.phase = TranscriptionPhase.idle,
    this.orientation = Orientation.standard,
    this.text = '',
    this.moveCount = 0,
    this.cubeNotConnected = false,
    this.stoppedByDisconnection = false,
  });

  /// A che punto è la trascrizione.
  final TranscriptionPhase phase;

  /// Come l'utente tiene il cubo: le mosse si scrivono con i nomi che vede
  /// lui. A riposo si può cambiare.
  final Orientation orientation;

  /// La trascrizione in notazione, con le mosse separate da uno spazio: quella
  /// scritta man mano, o la riscrittura accettata. Vuota se non ci sono mosse.
  final String text;

  /// Quante mosse ha la trascrizione, dopo l'unione delle mosse di fila sulla
  /// stessa faccia (`R R` è una mossa sola, `R2`).
  final int moveCount;

  /// Vero se l'utente ha chiesto di cominciare a cubo non connesso.
  final bool cubeNotConnected;

  /// Vero se la trascrizione si è chiusa perché il cubo si è disconnesso: le
  /// mosse scritte fino a lì restano.
  final bool stoppedByDisconnection;
}
