/// Il deposito dei dati dell'utente sul telefono: i tentativi e tutto ciò che
/// deve restare dopo la chiusura dell'app.
///
/// I casi d'uso lo usano senza sapere dove e come i dati sono scritti: in
/// produzione lo realizza `SqfliteUserDataRepository`, con un database
/// SQLite. Le operazioni sui dati si aggiungono qui con le card che le usano:
/// il salvataggio del tentativo con la card #64, lo storico e le note in F7,
/// le preferenze e le setup moves in F8.
abstract interface class IUserDataRepository {
  /// Chiude il deposito e libera le sue risorse. Si può chiamare più volte;
  /// dopo la chiusura le altre operazioni non si possono più usare.
  Future<void> close();
}
