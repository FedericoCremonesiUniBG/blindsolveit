import 'package:flutter/widgets.dart';

import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/frameworks_drivers/app/review_providers.dart';

/// L'esito dell'ultimo salvataggio della nota, per la riga sotto il pulsante.
enum NoteSaveStatus { none, saved, failed }

/// Quello che l'utente scrive sulla solve: un testo libero e le cause che
/// ritiene più adatte, nessuna, una o più, scelte tra tutte e sette (non solo
/// tra quelle che l'app suggerisce). Le cause sono della solve intera, non di
/// un errore in particolare.
///
/// Lo stato sta fuori dai campi, perché la schermata li mostra in punti
/// diversi (le cause sotto il titolo delle cause, il testo in fondo) e li
/// toglie dallo schermo quando si cambia sezione: quello che l'utente ha
/// scritto, e non ha ancora salvato, resta finché la schermata è aperta.
///
/// Parte dalla nota già salvata, [note] e [causes]. Si può salvare solo quando
/// qualcosa è cambiato rispetto all'ultimo salvataggio ([changed]) e il
/// salvataggio scrive nel deposito con [saveNote]. Un testo vuoto senza cause
/// toglie la nota. Se il salvataggio fallisce lo dice e lascia quello che
/// l'utente ha scritto, per riprovare.
///
/// Una solve riuscita non ha errori, quindi non ha cause: con [canHaveCause]
/// falso le cause sono sempre vuote, anche se nel deposito ce ne sono (di una
/// versione che le lasciava scegliere), e il primo salvataggio le toglie.
final class ReviewNoteState extends ChangeNotifier {
  ReviewNoteState({
    required this.attemptId,
    required String note,
    required Set<ErrorCause> causes,
    required this.canHaveCause,
    required this.saveNote,
  }) : _savedNote = note,
       _savedCauses = canHaveCause ? {...causes} : <ErrorCause>{},
       _causes = canHaveCause ? {...causes} : <ErrorCause>{},
       text = TextEditingController(text: note);

  /// L'id della solve a cui appartiene la nota.
  final int attemptId;

  /// Falso per una solve riuscita, che non ha cause d'errore.
  final bool canHaveCause;

  /// Il testo della nota, nel campo di testo.
  final TextEditingController text;

  /// Chi scrive la nota nel deposito.
  final SaveNote saveNote;

  String _savedNote;
  Set<ErrorCause> _savedCauses;
  final Set<ErrorCause> _causes;
  bool _saving = false;
  bool _disposed = false;
  NoteSaveStatus _status = NoteSaveStatus.none;

  /// Le cause scelte, vuote se non ce ne sono. È una copia: per cambiarle c'è
  /// [setCause].
  Set<ErrorCause> get causes => {..._causes};

  /// Vero se [cause] è tra quelle scelte.
  bool isChosen(ErrorCause cause) => _causes.contains(cause);

  /// Vero mentre il salvataggio è in corso.
  bool get saving => _saving;

  /// L'esito dell'ultimo salvataggio, finché l'utente non cambia qualcosa.
  NoteSaveStatus get status => _status;

  /// Vero se il testo o le cause sono diversi da quelli salvati.
  bool get changed =>
      text.text != _savedNote ||
      _causes.length != _savedCauses.length ||
      !_causes.containsAll(_savedCauses);

  /// Vero se il pulsante "Salva la nota" può essere premuto.
  bool get canSave => changed && !_saving;

  /// Sceglie [cause] con [chosen] vero, la toglie dalle scelte con [chosen]
  /// falso. Non fa niente se la solve non può avere cause o se la causa è già
  /// com'è chiesta.
  void setCause(ErrorCause cause, {required bool chosen}) {
    if (!canHaveCause) {
      return;
    }
    final didChange = chosen ? _causes.add(cause) : _causes.remove(cause);
    if (!didChange) {
      return;
    }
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
    final causes = this.causes;
    _saving = true;
    _status = NoteSaveStatus.none;
    notifyListeners();
    var written = false;
    try {
      written = await saveNote(attemptId, note: note, causes: causes);
    } on Object {
      written = false;
    }
    if (_disposed) {
      return;
    }
    _saving = false;
    if (written) {
      _savedNote = note;
      _savedCauses = causes;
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
