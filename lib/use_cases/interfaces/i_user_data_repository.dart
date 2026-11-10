import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';

/// Il deposito dei dati dell'utente sul telefono: i tentativi e tutto ciò che
/// deve restare dopo la chiusura dell'app.
///
/// I casi d'uso lo usano senza sapere dove e come i dati sono scritti: in
/// produzione lo realizza `SqfliteUserDataRepository`, con un database
/// SQLite. Le operazioni sui dati si aggiungono qui con le card che le usano:
/// il salvataggio e la lettura del tentativo con la card #64, lo storico e le
/// note in F7, le preferenze e le setup moves in F8.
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
  /// il loro istante e gli istanti di memo, esecuzione e fine.
  Future<SavedAttempt?> loadAttempt(int id);

  /// Chiude il deposito e libera le sue risorse. Si può chiamare più volte;
  /// dopo la chiusura le altre operazioni non si possono più usare.
  Future<void> close();
}
