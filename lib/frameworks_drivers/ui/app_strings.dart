import 'package:blindsolveit/use_cases/interruption_reason.dart';

abstract final class AppStrings {
  static const appTitle = 'BlindSolveIT';

  // Sezioni della schermata iniziale (card #56)
  static const sectionCube = 'Vista del cubo';
  static const sectionCubeHint = 'Il cubo connesso in 3D, mossa per mossa';
  static const sectionAttempt = 'Tentativo cronometrato';
  static const sectionAttemptHint = 'Memo ed esecuzione, con la valutazione';
  static const sectionReview = 'Storico e revisione';
  static const sectionReviewHint = 'Le solve fatte e le cause degli errori';
  static const sectionTranscription = 'Trascrizione delle mosse';
  static const sectionTranscriptionHint = 'Scrivere le mosse fatte con il cubo';
  static const sectionAlgorithms = 'Setup moves e algoritmi';
  static const sectionAlgorithmsHint = 'Elenco, inserimento ed esercizio';
  static const sectionAssociations = 'Associazioni';
  static const sectionAssociationsHint = 'Lettere e parole, con esercizio';
  static const sectionData = 'Dati';
  static const sectionDataHint = 'Esportare e importare per categoria';
  static const sectionGuide = 'Guida';
  static const sectionGuideHint = 'Panoramica e tutorial del metodo';
  static const homeSoon = 'In arrivo';

  // Vista del cubo connesso (card #56)
  static const liveCubeDisconnected =
      'Cubo non connesso: la vista non segue nessun cubo.';
  static const liveCubeUnknownState =
      'Stato del cubo sconosciuto: la vista non mostra il cubo reale. '
      'Confermare lo stato nella schermata di connessione.';

  // Rotazione della vista (card #57)
  static const viewRotationTitle = 'Rotazione della vista';
  static String viewRotate(String move) => 'Ruotare la vista con $move';
  static const viewReset = 'Ripristinare la vista';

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

  // Tentativo interrotto (card #62)
  static const attemptInterruptedDisconnected =
      'Cubo disconnesso: tentativo interrotto e non salvato.';
  static const attemptInterruptedUnknownState =
      "Alcune mosse non sono arrivate e l'app non conosce più lo stato del "
      "cubo: tentativo interrotto e non salvato. Risolvere il cubo e "
      "confermarlo prima di riprovare.";
  static const attemptInterruptedLeftScreen =
      'Schermata chiusa: tentativo interrotto e non salvato.';
  static const attemptInterruptedInBackground =
      'App andata in secondo piano: tentativo interrotto e non salvato.';
  static const attemptInterruptedNoScramble =
      'Scramble non disponibile: tentativo interrotto. Riprovare.';

  /// Il testo che spiega all'utente perché il tentativo si è interrotto.
  static String attemptInterruption(InterruptionReason reason) {
    return switch (reason) {
      InterruptionReason.disconnected => attemptInterruptedDisconnected,
      InterruptionReason.unknownState => attemptInterruptedUnknownState,
      InterruptionReason.leftScreen => attemptInterruptedLeftScreen,
      InterruptionReason.appInBackground => attemptInterruptedInBackground,
      InterruptionReason.scrambleUnavailable => attemptInterruptedNoScramble,
    };
  }

  // Schermata del tentativo cronometrato (card #66)
  static const attemptStart = 'Nuovo tentativo';
  static const attemptIdleHint =
      'Il tentativo parte da cubo risolto: scramble, memo ed esecuzione, con '
      'il tempo preso al tocco.';
  static const attemptCubeNotConnected =
      'Cubo non connesso: connettere il cubo dalla schermata iniziale per '
      'iniziare un tentativo.';
  static const attemptUnavailable =
      'Il tentativo non è disponibile: impossibile aprire il database.';
  static const attemptConfirmSolved =
      'Stato del cubo sconosciuto: risolvere il cubo e toccare "Cubo risolto".';
  static const attemptNeedsSolved =
      'Il cubo non è risolto: risolverlo per continuare. Se è già risolto, '
      'toccare "Cubo risolto".';
  static const attemptMistake =
      'Il cubo non è nello stato atteso: risolverlo per ricominciare con un '
      'nuovo scramble. Se è già risolto, toccare "Cubo risolto".';
  static const attemptCorrectionHint =
      'Mossa sbagliata. Eseguire queste mosse per tornare al punto raggiunto: '
      'poi lo scramble riprende.';
  static const attemptScrambleLoading = 'Calcolo dello scramble';
  static const attemptScrambleHint =
      'Eseguire lo scramble con il bianco in alto e il verde davanti.';
  static const attemptMemo = 'Memo';
  static const attemptExecution = 'Esecuzione';
  static const attemptFinishHint =
      'Toccare lo schermo per chiudere il tentativo.';
  static const attemptEnding = 'Attesa delle ultime mosse';
  static const attemptResultSuccess = 'Successo';
  static const attemptResultPlusTwo = '+2';
  static const attemptResultDnf = 'DNF';
  static const attemptTimeMemo = 'Memo';
  static const attemptTimeExecution = 'Esecuzione';
  static const attemptTimeTotal = 'Totale';
  static const attemptTimeOfficial = 'Tempo ufficiale';
  static const attemptSaved = 'Tentativo salvato.';
  static const attemptNotSaved = 'Tentativo non salvato: errore del database.';

  // Scelta dell'orientamento del cubo (card #68).
  static const attemptOrientationLabel =
      'Orientamento del cubo da memo ed esecuzione (lo scramble resta con il '
      'bianco in alto e il verde davanti)';
  static const colorWhite = 'bianco';
  static const colorYellow = 'giallo';
  static const colorGreen = 'verde';
  static const colorBlue = 'blu';
  static const colorRed = 'rosso';
  static const colorOrange = 'arancione';
  static String orientationOption(String top, String front) =>
      '$top in alto, $front davanti';
}
