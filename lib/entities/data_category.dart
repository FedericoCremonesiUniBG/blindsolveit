/// Una categoria di dati dell'utente, come l'esportazione e l'importazione le
/// trattano: ognuna ha il suo file, e si esporta e si importa da sola.
///
/// Le categorie sono quattro: le solve salvate (con le mosse, i tempi, le note
/// e le cause), le preferenze (metodo, schema di lettere e orientazione), le
/// setup moves con gli algoritmi e le associazioni tra lettere e parole.
///
/// Importare le solve le aggiunge a quelle che ci sono, senza duplicati:
/// togliere una solve dallo storico è una scelta a parte, e importare non deve
/// farlo. Importare una delle altre tre categorie sostituisce tutti i dati
/// attuali di quella categoria con quelli del file ([replacesData]).
enum DataCategory {
  /// Le solve salvate nello storico.
  solves('solves', replacesData: false),

  /// Il metodo, lo schema di lettere e l'orientazione del cubo.
  preferences('preferences', replacesData: true),

  /// Le setup moves e gli algoritmi in uso.
  setupMoves('setup_moves', replacesData: true),

  /// Le associazioni tra coppie di lettere e parole.
  associations('associations', replacesData: true);

  const DataCategory(this.key, {required this.replacesData});

  /// Il nome con cui la categoria sta nell'intestazione del file e nel nome
  /// del file: non cambia con la lingua né con le correzioni dei testi.
  final String key;

  /// Vero se importare la categoria sostituisce i dati attuali, falso se li
  /// completa (le solve).
  final bool replacesData;

  /// La categoria che ha la chiave [key], o `null` se nessuna.
  static DataCategory? withKey(String key) {
    for (final category in values) {
      if (category.key == key) {
        return category;
      }
    }
    return null;
  }
}
