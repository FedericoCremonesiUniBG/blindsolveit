import 'package:sqflite/sqflite.dart';

/// Un passo della storia dello schema del database: porta il database da una
/// versione alla successiva. Il passo di indice 0 crea lo schema della
/// versione 1, quello di indice 1 lo porta alla versione 2, e così via.
typedef UserDatabaseMigration = Future<void> Function(Database database);

/// Il database SQLite dei dati dell'utente: dove si trova il file, come si
/// apre e com'è fatto lo schema.
///
/// La versione dello schema è il numero dei passi di migrazione. Un database
/// nuovo li esegue tutti, nell'ordine; un database già sul telefono, creato da
/// una versione più vecchia dell'app, esegue solo i passi che gli mancano e
/// conserva i suoi dati. Quando lo schema cambia, quindi, si aggiunge un passo
/// in fondo a [defaultMigrations] e non si tocca quelli già scritti: sul
/// telefono ci sono database fatti con quelli.
///
/// Le chiavi esterne sono attive a ogni apertura (SQLite le lascia spente se
/// non si chiede di accenderle), così una mossa non può restare senza il suo
/// tentativo.
///
/// Questa classe non conosce Riverpod né le entità: apre il database e basta.
/// Chi legge e scrive i dati è `SqfliteUserDataRepository`.
abstract final class UserDatabase {
  /// Il nome del file del database sul telefono.
  static const String fileName = 'blindsolveit.db';

  /// I passi di migrazione dell'app, nell'ordine: il primo crea lo schema
  /// della versione 1, il secondo aggiunge le note dei tentativi (versione 2),
  /// il terzo le preferenze salvate e le setup moves dei tentativi (versione
  /// 3).
  static final List<UserDatabaseMigration> defaultMigrations =
      List<UserDatabaseMigration>.unmodifiable([
        _createVersion1,
        _addNotesVersion2,
        _addPreferencesVersion3,
      ]);

  /// La versione dello schema dell'app, cioè il numero dei passi di
  /// [defaultMigrations].
  static int get version => defaultMigrations.length;

  /// Apre il database sul file [path] con la fabbrica [dbFactory], e lo crea
  /// se non c'è. Con [inMemoryDatabasePath] come percorso il database è in
  /// memoria e sparisce alla chiusura.
  ///
  /// [dbFactory] è `databaseFactory` sul telefono; i test passano quella di
  /// `sqflite_common_ffi`, che gira sul computer. Con [migrations] si
  /// sostituiscono i passi dell'app: lo fanno solo i test.
  ///
  /// Lancia un [ArgumentError] se [migrations] è vuota.
  static Future<Database> open(
    DatabaseFactory dbFactory,
    String path, {
    List<UserDatabaseMigration>? migrations,
  }) async {
    final steps = migrations ?? defaultMigrations;
    if (steps.isEmpty) {
      throw ArgumentError('Serve almeno un passo di migrazione');
    }
    return dbFactory.openDatabase(
      path,
      options: OpenDatabaseOptions(
        version: steps.length,
        onConfigure: _configure,
        onCreate: (database, version) => _migrate(database, steps, 0, version),
        onUpgrade: (database, oldVersion, newVersion) =>
            _migrate(database, steps, oldVersion, newVersion),
      ),
    );
  }

  /// Accende le chiavi esterne. Va fatto prima di ogni altra cosa, fuori dalle
  /// transazioni di creazione e di aggiornamento: dentro una transazione
  /// SQLite ignora il comando.
  static Future<void> _configure(Database database) =>
      database.execute('PRAGMA foreign_keys = ON');

  /// Esegue i passi da [from] (compreso) a [to] (escluso).
  static Future<void> _migrate(
    Database database,
    List<UserDatabaseMigration> steps,
    int from,
    int to,
  ) async {
    for (var step = from; step < to; step++) {
      await steps[step](database);
    }
  }

  /// Lo schema della versione 1: i tentativi e le loro mosse.
  ///
  /// `attempts`: un tentativo finito. Gli istanti (`memo_started_at`,
  /// `execution_started_at`, `ended_at`) sono in millisecondi sulla scala delle
  /// mosse del cubo, come in `Attempt`; `execution_started_at` è vuoto se
  /// l'utente ha chiuso il tentativo senza muovere il cubo. `saved_at` è il
  /// momento del salvataggio, in millisecondi dal 1970 (UTC). `outcome` è il
  /// nome di un valore di `Outcome`. Metodo, schema di lettere e orientamento
  /// sono la copia delle preferenze con cui il tentativo è stato fatto: sono
  /// testi, nei formati di `AttemptCodec` (per esempio `old_pochmann`,
  /// `speffz` e `U-F`).
  ///
  /// `attempt_moves`: le mosse dell'esecuzione di un tentativo, con il loro
  /// istante, in ordine di `position` (da 0). Cancellare un tentativo cancella
  /// le sue mosse.
  static Future<void> _createVersion1(Database database) async {
    await database.execute('''
CREATE TABLE attempts (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  saved_at INTEGER NOT NULL,
  scramble TEXT NOT NULL,
  method TEXT NOT NULL,
  letter_scheme TEXT NOT NULL,
  orientation TEXT NOT NULL,
  memo_started_at INTEGER NOT NULL,
  execution_started_at INTEGER,
  ended_at INTEGER NOT NULL,
  outcome TEXT NOT NULL CHECK (outcome IN ('success', 'plusTwo', 'dnf'))
)''');
    await database.execute('''
CREATE TABLE attempt_moves (
  attempt_id INTEGER NOT NULL REFERENCES attempts (id) ON DELETE CASCADE,
  position INTEGER NOT NULL,
  move TEXT NOT NULL,
  timestamp INTEGER NOT NULL,
  PRIMARY KEY (attempt_id, position)
)''');
  }

  /// Lo schema della versione 2: la nota dell'utente su ogni tentativo.
  ///
  /// `attempts.note`: il testo libero, vuoto se l'utente non ha scritto
  /// niente; i tentativi già salvati restano con la nota vuota.
  /// `attempts.user_cause`: la causa che l'utente ritiene più adatta, come
  /// la scrive `AttemptCodec.encodeCause`, o vuota se non l'ha scelta. Non ha
  /// un vincolo sui valori ammessi, a differenza di `outcome`: una causa nuova
  /// nell'app non richiederebbe di rifare la tabella, che SQLite non sa
  /// modificare sul posto. Dalla card #85 la colonna può avere più cause, i
  /// nomi separati da una virgola (`AttemptCodec.encodeCauses`): le righe con
  /// un nome solo restano valide e si leggono come una causa sola, e non serve
  /// un passo di migrazione.
  static Future<void> _addNotesVersion2(Database database) async {
    await database.execute(
      "ALTER TABLE attempts ADD COLUMN note TEXT NOT NULL DEFAULT ''",
    );
    await database.execute('ALTER TABLE attempts ADD COLUMN user_cause TEXT');
  }

  /// Lo schema della versione 3: le preferenze salvate dell'utente e le setup
  /// moves e gli algoritmi dei tentativi.
  ///
  /// `user_preferences`: una riga per ogni dato salvato, con la `key` e il
  /// `value` come testo. Le chiavi sono `method`, `letter_scheme` e
  /// `orientation`, nei formati di `AttemptCodec`, e `setup_moves`, nel
  /// formato di `SetupMovesCodec`: le preferenze e le setup moves sono due
  /// categorie, e l'esportazione lavora per categoria. Una chiave assente
  /// vale il valore di default.
  ///
  /// `attempts.setup_moves`: la copia delle setup moves e degli algoritmi con
  /// cui il tentativo è stato fatto, nel formato di `SetupMovesCodec`. È null
  /// per i tentativi salvati prima della versione 3, che contano come fatti
  /// con i dati di default di Old Pochmann.
  static Future<void> _addPreferencesVersion3(Database database) async {
    await database.execute('ALTER TABLE attempts ADD COLUMN setup_moves TEXT');
    await database.execute('''
CREATE TABLE user_preferences (
  key TEXT PRIMARY KEY NOT NULL,
  value TEXT NOT NULL
)''');
  }
}
