abstract final class AppStrings {
  static const appTitle = 'BlindSolveIT';
  static const underConstruction = 'In costruzione';

  // Schermata di connessione (card #33)
  static const connectionOpen = 'Connettere il cubo';
  static const connectionTitle = 'Connessione al cubo';
  static const connectionStart = 'Connect';
  static const connectionDisconnected = 'Cubo non connesso';
  static const connectionInstructions =
      "Accendere il cubo e tenerlo vicino al telefono, poi toccare il suo "
      "nome nell'elenco.";
  static const connectionSearching = 'Ricerca in corso...';
  static const connectionNoCubes = 'Nessun cubo trovato finora';
  static const connectionStopSearch = 'Fermare la ricerca';
  static const connectionSearchFailed =
      "Ricerca non riuscita: controllare che il Bluetooth sia acceso e che "
      "l'app abbia il permesso di cercare dispositivi vicini.";
  static const connectionSearchAgain = 'Cercare di nuovo';
  static String connectionConnecting(String name) => 'Connessione a $name...';
  static String connectionConnected(String name) => 'Connesso a $name';
  static String connectionFailed(String name) =>
      'Connessione a $name non riuscita.';
  static const connectionFailedAdvice =
      "Controllare che il cubo sia acceso e vicino. Se è già connesso a "
      "un'altra app o a un altro telefono, chiudere quell'app o "
      "disconnetterlo, poi riprovare.";
  static const connectionDisconnect = 'Disconnettere';
  static String connectionBattery(int level) => 'Batteria: $level%';
  static const connectionRequestingState = 'Lettura dello stato del cubo...';
  static const connectionAskMatch =
      'Lo stato del cubo è questo? Confrontarlo con il cubo in mano.';
  static const connectionMatchYes = 'Sì, coincide';
  static const connectionMatchNo = 'No, non coincide';
  static const connectionAskSolved = 'Il cubo è risolto?';
  static const connectionSolvedYes = 'Sì, è risolto';
  static const connectionSolvedNo = 'No, non è risolto';
  static const connectionStateFailed =
      'Il cubo non ha risposto alla richiesta dello stato.';
  static const connectionRetry = 'Riprovare';
  static const connectionKnownState = 'Stato del cubo';
  static const connectionUnknownState = 'Stato del cubo sconosciuto';
  static const connectionSolved = 'Cubo risolto';

  // Schermata di prova di cuber (provvisoria, card #16)
  static const cuberTestTitle = 'Prova cuber';
  static const cuberTestStart = 'Risolvere cubi mescolati';
  static String cuberTestMode(String mode) => 'Modo: $mode';
  static String cuberTestRow({
    required int index,
    required int? moves,
    required int milliseconds,
  }) => '$index: ${moves ?? '-'} mosse, $milliseconds ms';
  static String cuberTestTotal(int milliseconds) => 'Totale: $milliseconds ms';
  static String cuberTestError(String error) => 'Errore: $error';
}
