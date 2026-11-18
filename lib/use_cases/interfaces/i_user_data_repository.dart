import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';

/// Il deposito dei dati dell'utente sul telefono: i tentativi e tutto ciò che
/// deve restare dopo la chiusura dell'app.
///
/// I casi d'uso lo usano senza sapere dove e come i dati sono scritti: in
/// produzione lo realizza `SqfliteUserDataRepository`, con un database
/// SQLite. Le operazioni sui dati si aggiungono qui con le card che le usano:
/// il salvataggio e la lettura del tentativo con la card #64, lo storico e le
/// note con la card #73, le preferenze e le setup moves in F8.
abstract interface class IUserDataRepository {
  /// Salva [attempt] con il suo [outcome] e dà l'id con cui si ritrova.
  ///
  /// Si salva tutto il tentativo: lo scramble, le preferenze con cui è stato
  /// fatto (metodo, schema di lettere, orientazione), i tre istanti e ogni
  /// mossa dell'esecuzione con il suo istante, nell'ordine. Il salvataggio è
  /// completo o non avviene: se fallisce non resta niente a metà.
  ///
  /// L'esito lo dà chi chiama, di norma quello di `AttemptEvaluator`: il
  /// deposito non lo ricalcola.
  ///
  /// Gli id sono numeri interi che crescono a ogni salvataggio e non si
  /// riusano, nemmeno se un tentativo viene tolto.
  Future<int> saveAttempt(Attempt attempt, Outcome outcome);

  /// Il tentativo salvato con l'[id], o `null` se non esiste.
  ///
  /// Dà lo stesso tentativo che è stato salvato: le preferenze, le mosse con
  /// il loro istante e gli istanti di memo, esecuzione e fine. Porta anche la
  /// nota e la causa scelta dall'utente, se ci sono.
  Future<SavedAttempt?> loadAttempt(int id);

  /// I riepiloghi di tutti i tentativi salvati, dal più recente al più
  /// vecchio.
  ///
  /// Sono quanto serve all'elenco dello storico (data, esito, tempi, nota) e
  /// non si leggono le mosse: per rivedere una solve si usa [loadAttempt] con
  /// l'id del riepilogo. Se non c'è nessun tentativo l'elenco è vuoto.
  Future<List<AttemptSummary>> loadSummaries();

  /// Scrive la nota del tentativo con l'[id]: il testo libero [note] e, se
  /// l'utente l'ha scelta, la [cause] che ritiene più adatta.
  ///
  /// Sostituisce la nota che c'era: per toglierla basta dare [note] vuota e
  /// [cause] `null`. Il testo si scrive com'è, senza tagliare gli spazi.
  ///
  /// Dà `true` se il tentativo esiste e la nota è stata scritta, `false` se
  /// non esiste nessun tentativo con quell'id.
  Future<bool> saveNote(int id, {required String note, ErrorCause? cause});

  /// Toglie dal deposito il tentativo con l'[id], con le sue mosse, la sua
  /// nota e la sua causa. Non si può annullare.
  ///
  /// Gli altri tentativi non cambiano, e gli id già usati non tornano a
  /// essere dati. Dà `true` se il tentativo esisteva ed è stato tolto,
  /// `false` se non esiste nessun tentativo con quell'id.
  Future<bool> deleteAttempt(int id);

  /// Chiude il deposito e libera le sue risorse. Si può chiamare più volte;
  /// dopo la chiusura le altre operazioni non si possono più usare.
  Future<void> close();
}
