import 'package:flutter/widgets.dart';

import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';

/// L'esito dell'ultimo salvataggio della nota, per la riga sotto il pulsante.
enum NoteSaveStatus { none, saved, failed }

/// Quello che l'utente scrive sulla solve: un testo libero e la causa che
/// ritiene più adatta, scelta tra tutte e sette (non solo tra quelle che l'app
/// suggerisce).
///
/// Lo stato sta fuori dai campi, perché la schermata li mostra in punti
/// diversi (la causa sotto il titolo delle cause, il testo in fondo) e li
/// toglie dallo schermo quando si cambia sezione: quello che l'utente ha
/// scritto, e non ha ancora salvato, resta finché la schermata è aperta.
///
/// Parte dalla nota già salvata, [note] e [cause]. Si può salvare solo quando
/// qualcosa è cambiato rispetto all'ultimo salvataggio ([changed]) e il
/// salvataggio scrive nel deposito con [saveNote]. Un testo vuoto senza causa
/// toglie la nota. Se il salvataggio fallisce lo dice e lascia quello che
/// l'utente ha scritto, per riprovare.
///
/// Una solve riuscita non ha errori, quindi non ha una causa: con
/// [canHaveCause] falso la causa è sempre `null`, anche se nel deposito ce
/// n'è una (di una versione che la lasciava scegliere), e il primo
/// salvataggio la toglie.
final class ReviewNoteState extends ChangeNotifier {
  ReviewNoteState({
    required this.attemptId,
    required String note,
    required ErrorCause? cause,
    required this.canHaveCause,
    required this.saveNote,
  }) : _savedNote = note,
       _savedCause = canHaveCause ? cause : null,
       _cause = canHaveCause ? cause : null,
       text = TextEditingController(text: note);

  /// L'id della solve a cui appartiene la nota.
  final int attemptId;

  /// Falso per una solve riuscita, che non ha una causa d'errore.
  final bool canHaveCause;

  /// Il testo della nota, nel campo di testo.
  final TextEditingController text;

  /// Chi scrive la nota nel deposito.
  final SaveNote saveNote;

  String _savedNote;
  ErrorCause? _savedCause;
  ErrorCause? _cause;
  bool _saving = false;
  bool _disposed = false;
  NoteSaveStatus _status = NoteSaveStatus.none;

  /// La causa scelta, o `null` se non ce n'è.
  ErrorCause? get cause => _cause;

  /// Vero mentre il salvataggio è in corso.
  bool get saving => _saving;

  /// L'esito dell'ultimo salvataggio, finché l'utente non cambia qualcosa.
  NoteSaveStatus get status => _status;

  /// Vero se il testo o la causa sono diversi da quelli salvati.
  bool get changed => text.text != _savedNote || _cause != _savedCause;

  /// Vero se il pulsante "Salva la nota" può essere premuto.
  bool get canSave => changed && !_saving;

  /// Sceglie la causa ([cause] `null` per nessuna). Non fa niente se la solve
  /// non può avere una causa.
  void chooseCause(ErrorCause? cause) {
    if (!canHaveCause) {
      return;
    }
    _cause = cause;
    _status = NoteSaveStatus.none;
    notifyListeners();
  }

  /// Da chiamare quando l'utente cambia il testo: toglie la riga dell'esito e
  /// aggiorna il pulsante.
  void textChanged() {
    _status = NoteSaveStatus.none;
    notifyListeners();
  }

  /// Scrive la nota nel deposito. Non fa niente se non c'è niente da salvare
  /// o se un salvataggio è già in corso.
  Future<void> save() async {
    if (!canSave) {
      return;
    }
    final note = text.text;
    final cause = _cause;
    _saving = true;
    _status = NoteSaveStatus.none;
    notifyListeners();
    var written = false;
    try {
      written = await saveNote(attemptId, note: note, cause: cause);
    } on Object {
      written = false;
    }
    if (_disposed) {
      return;
    }
    _saving = false;
    if (written) {
      _savedNote = note;
      _savedCause = cause;
    }
    _status = written ? NoteSaveStatus.saved : NoteSaveStatus.failed;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    text.dispose();
    super.dispose();
  }
}
