import 'package:blindsolveit/entities/attempt.dart';
import 'package:blindsolveit/entities/attempt_summary.dart';
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/saved_attempt.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/user_preferences.dart';
import 'package:blindsolveit/entities/word_associations.dart';

/// Il deposito dei dati dell'utente sul telefono: i tentativi e tutto ciò che
/// deve restare dopo la chiusura dell'app.
///
/// I casi d'uso lo usano senza sapere dove e come i dati sono scritti: in
/// produzione lo realizza `SqfliteUserDataRepository`, con un database
/// SQLite. Le operazioni sui dati si aggiungono qui con le card che le usano:
/// il salvataggio e la lettura del tentativo con la card #64, lo storico e le
/// note con la card #73, le preferenze e le setup moves con la card #75, le
/// associazioni tra lettere e parole e il passaggio di tutte le solve da e
/// verso un file con la card #76.
abstract interface class IUserDataRepository {
  /// Salva [attempt] con il suo [outcome] e dà l'id con cui si ritrova.
  ///
  /// Si salva tutto il tentativo: lo scramble, le preferenze con cui è stato
  /// fatto (metodo, schema di lettere, orientazione, setup moves e
  /// algoritmi), i tre istanti e ogni mossa dell'esecuzione con il suo
  /// istante, nell'ordine. Il salvataggio è completo o non avviene: se
  /// fallisce non resta niente a metà.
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
  /// nota e la causa scelta dall'utente, se ci sono. Le setup moves e gli
  /// algoritmi dei tentativi salvati prima della F8 non ci sono
  /// (`AttemptPreferences.setupMoves` è null).
  Future<SavedAttempt?> loadAttempt(int id);

  /// I riepiloghi di tutti i tentativi salvati, dal più recente al più
  /// vecchio.
  ///
  /// Sono quanto serve all'elenco dello storico (data, esito, tempi, nota) e
  /// non si leggono le mosse: per rivedere una solve si usa [loadAttempt] con
  /// l'id del riepilogo. Se non c'è nessun tentativo l'elenco è vuoto.
  Future<List<AttemptSummary>> loadSummaries();

  /// Scrive la nota del tentativo con l'[id]: il testo libero [note] e le
  /// [causes] che l'utente ritiene più adatte, nessuna, una o più.
  ///
  /// Sostituisce la nota e le cause che c'erano: per toglierle basta dare
  /// [note] vuota e nessuna causa. Il testo si scrive com'è, senza tagliare
  /// gli spazi.
  ///
  /// Dà `true` se il tentativo esiste e la nota è stata scritta, `false` se
  /// non esiste nessun tentativo con quell'id.
  Future<bool> saveNote(
    int id, {
    required String note,
    Set<ErrorCause> causes = const {},
  });

  /// Toglie dal deposito il tentativo con l'[id], con le sue mosse, la sua
  /// nota e la sua causa. Non si può annullare.
  ///
  /// Gli altri tentativi non cambiano, e gli id già usati non tornano a
  /// essere dati. Dà `true` se il tentativo esisteva ed è stato tolto,
  /// `false` se non esiste nessun tentativo con quell'id.
  Future<bool> deleteAttempt(int id);

  /// Le preferenze salvate dell'utente (metodo, schema di lettere,
  /// orientazione), o `null` se l'utente non ne ha mai salvate.
  ///
  /// Un dato che manca tra quelli salvati vale il suo valore di default: Old
  /// Pochmann, lo schema Speffz, il bianco in alto e il verde davanti. Lancia
  /// un [FormatException] se un dato salvato non si legge.
  Future<UserPreferences?> loadPreferences();

  /// Salva le [preferences] al posto di quelle che c'erano. Il salvataggio è
  /// completo o non avviene. Le setup moves non fanno parte delle preferenze:
  /// si salvano con [saveSetupMoves].
  Future<void> savePreferences(UserPreferences preferences);

  /// Le setup moves e gli algoritmi salvati dall'utente, o `null` se non ne
  /// ha mai salvati (valgono quelli di default di Old Pochmann). Lancia un
  /// [FormatException] se i dati salvati non si leggono.
  Future<SetupMovesData?> loadSetupMoves();

  /// Salva le setup moves e gli algoritmi [data] al posto di quelli che
  /// c'erano. I tentativi già salvati non cambiano: ognuno tiene la sua copia.
  Future<void> saveSetupMoves(SetupMovesData data);

  /// Le associazioni tra coppie di lettere e parole salvate dall'utente. Se
  /// non ne ha mai salvate sono vuote: non ce ne sono di predefinite. Lancia
  /// un [FormatException] se i dati salvati non si leggono.
  Future<WordAssociations> loadWordAssociations();

  /// Salva le associazioni [associations] al posto di quelle che c'erano. Il
  /// salvataggio è completo o non avviene.
  Future<void> saveWordAssociations(WordAssociations associations);

  /// Tutte le solve salvate, con le mosse, la nota e la causa, dalla più
  /// vecchia alla più recente (a parità di istante di salvataggio, in ordine
  /// di id). Serve all'esportazione. Se non c'è nessun tentativo l'elenco è
  /// vuoto.
  ///
  /// Ogni tentativo ha lo stesso contenuto che dà [loadAttempt]. Lancia un
  /// [FormatException] se un dato salvato non si legge.
  Future<List<SavedAttempt>> loadAllAttempts();

  /// Aggiunge le solve [attempts] a quelle salvate, come fa l'importazione.
  /// Dà quante ne ha aggiunte.
  ///
  /// Ogni solve aggiunta ha un id nuovo (quello che porta in [attempts] non
  /// conta) e tiene l'istante di salvataggio, l'esito, la nota e la causa che
  /// ha. Una solve già presente non si aggiunge e non cambia quella che c'è:
  /// è già presente quella con lo stesso istante di salvataggio, lo stesso
  /// scramble, gli stessi tre istanti e lo stesso esito. Vale anche per due
  /// solve uguali dentro [attempts]: se ne aggiunge una sola.
  ///
  /// L'aggiunta è completa o non avviene: se fallisce non resta niente a
  /// metà.
  Future<int> addAttempts(List<SavedAttempt> attempts);

  /// Chiude il deposito e libera le sue risorse. Si può chiamare più volte;
  /// dopo la chiusura le altre operazioni non si possono più usare.
  Future<void> close();
}
