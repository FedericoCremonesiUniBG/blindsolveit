import 'package:blindsolveit/entities/block_kind.dart';
import 'package:blindsolveit/entities/block_split.dart' show BlockPart;
import 'package:blindsolveit/entities/data_category.dart';
import 'package:blindsolveit/entities/data_package.dart';
import 'package:blindsolveit/entities/letter_comparison.dart';
import 'package:blindsolveit/entities/letter_pair.dart'
    show LetterFace, LetterPair;
import 'package:blindsolveit/entities/outcome.dart';
import 'package:blindsolveit/entities/overview_page.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/entities/solve_diagnosis.dart';
import 'package:blindsolveit/entities/tutorial_step.dart';
import 'package:blindsolveit/interface_adapters/presenters/data_transfer_view_state.dart'
    show DataTransferNotice, DataTransferNoticeKind;
import 'package:blindsolveit/use_cases/data_transfer_service.dart'
    show ImportSummary;
import 'package:blindsolveit/use_cases/exercise_question.dart'
    show ExerciseCategory;
import 'package:blindsolveit/use_cases/interruption_reason.dart';
import 'package:blindsolveit/use_cases/move_transcription_service.dart'
    show RewriteResult;
import 'package:blindsolveit/use_cases/setup_moves_editor.dart'
    show SetupMovesSaveResult;
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart'
    show ExerciseOutcome;
import 'package:blindsolveit/use_cases/word_association_exercise.dart'
    show AssociationDirection;
import 'package:blindsolveit/use_cases/word_association_manager.dart'
    show WordAssociationSaveResult;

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

  /// Il suggerimento sotto il titolo: il cubo si gira anche con le dita (card
  /// #82). Orizzontale è `y`, verticale è `x`, la torsione è `z`.
  static const viewRotationHint =
      'Girare il cubo anche con le dita: scorrere in orizzontale per y, in '
      'verticale per x, ruotare due dita per z.';
  static String viewRotate(String move) => 'Ruotare la vista con $move';
  static const viewReset = 'Ripristinare la vista';

  /// La nota sotto il ripristino quando la vista non è nello standard: durante
  /// memo ed esecuzione porta all'orientamento scelto per il tentativo
  /// ([orientation], come lo scrive `orientationLabel`).
  static String viewResetNote(String orientation) =>
      "Ripristinare porta all'orientamento scelto: $orientation";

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
  static const attemptReview = 'Rivedi la solve';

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

  /// I nomi delle due rotelle con cui si sceglie l'orientamento.
  static const orientationWheelTop = 'Faccia in alto';
  static const orientationWheelFront = 'Faccia davanti';

  /// L'esito di un tentativo, come lo scrivono il risultato, lo storico e la
  /// revisione.
  static String outcomeLabel(Outcome outcome) => switch (outcome) {
    Outcome.success => attemptResultSuccess,
    Outcome.plusTwo => attemptResultPlusTwo,
    Outcome.dnf => attemptResultDnf,
  };

  // Schermata di revisione della solve (card #73)
  static const reviewTitle = 'Revisione della solve';
  static const reviewNotFound = 'Solve non trovata nel database.';
  static const reviewUnavailable =
      'La revisione non è disponibile: impossibile leggere il database.';
  static String reviewSavedAt(String date) => 'Salvata il $date';

  // Riproduzione sulla vista 3D
  static const reviewReplayTitle = 'Riproduzione';
  static const reviewNoMoves =
      'Nessuna mossa eseguita: la solve non è cominciata.';
  static String reviewPosition(int position, int length) =>
      'Mossa $position di $length';
  static const reviewPlay = 'Riprodurre';
  static const reviewPause = 'Mettere in pausa';
  static const reviewStepBack = 'Mossa precedente';
  static const reviewStepForward = 'Mossa successiva';
  static const reviewRestart = "Tornare all'inizio";
  static const reviewSpeedTitle = 'Velocità';

  /// La velocità di riproduzione: `0,5x`, `1x`, `2x`.
  static String reviewSpeed(double speed) {
    if (speed == speed.roundToDouble()) {
      return '${speed.round()}x';
    }
    return '${speed.toString().replaceAll('.', ',')}x';
  }

  // Mosse per blocco
  static const reviewMovesTitle = 'Mosse';
  static const reviewMovesHint =
      'Toccare un blocco o una mossa per portare la riproduzione a quel punto.';
  static String reviewBlockEdge(String? letter) =>
      letter == null ? 'Spigoli' : 'Spigoli: $letter';
  static String reviewBlockCorner(String? letter) =>
      letter == null ? 'Angoli' : 'Angoli: $letter';
  static const reviewBlockParity = 'Parità';
  static const reviewBlockUnrecognized = 'Mosse non riconosciute';
  static const reviewBlockShortcut = 'scorciatoia';
  static String reviewBlockVariant(int variant) => 'variante ${variant + 1}';
  static String reviewBlockTiming(String start, String duration) =>
      'Da $start, dura $duration';
  static const reviewBlockHasError = 'Contiene un errore possibile';

  // Lettere eseguite e attese
  static const reviewLettersTitle = 'Lettere e parità';
  static const reviewLettersEdges = 'Spigoli';
  static const reviewLettersParity = 'Parità';
  static const reviewLettersCorners = 'Angoli';
  static const reviewLettersNone = 'Nessuna lettera';
  static const reviewLettersAllRight =
      'Tutte le lettere e la parità sono giuste.';

  /// Il confronto tra una lettera della memo e quella eseguita.
  static String reviewLetter(
    LetterEditKind kind,
    String? expected,
    String? observed,
  ) => switch (kind) {
    LetterEditKind.match => '$expected: giusta',
    LetterEditKind.substitution => 'Attesa $expected, eseguita $observed',
    LetterEditKind.unrecognized => 'Attesa $expected, blocco non riconosciuto',
    LetterEditKind.missing => 'Attesa $expected, non eseguita',
    LetterEditKind.extra => 'Eseguita $observed, non prevista',
  };

  /// Se la parità serviva e quante volte è stata eseguita, sotto il suo
  /// titolo "Parità".
  static String reviewParityStatus({
    required bool expected,
    required int performed,
  }) {
    final when = expected ? 'Serviva' : 'Non serviva';
    if (performed == 0) {
      return '$when e non è stata eseguita.';
    }
    if (performed == 1) {
      return '$when ed è stata eseguita.';
    }
    return '$when ed è stata eseguita $performed volte.';
  }

  // Esito e cause
  static const reviewDiagnosisTitle = 'Esito e cause';
  static const reviewSuccessNoErrors = 'Nessun errore: la solve è riuscita.';
  static String reviewPlusTwoExtra(int count) => count == 1
      ? "Il cubo era risolto prima dell'ultima mossa: senza la mossa "
            'evidenziata sarebbe un successo.'
      : 'Il cubo era risolto $count mosse prima della fine: senza le mosse '
            'evidenziate sarebbe un successo.';
  static String reviewPlusTwoMissing(String move) =>
      'Il cubo era a una mossa dalla soluzione: eseguendo $move dopo '
      "l'ultima mossa sarebbe un successo.";
  static const reviewHypothesesHint =
      'Sono possibilità compatibili con le mosse eseguite, non certezze.';
  static const reviewUnexplained =
      'Nessuna delle cause note spiega questo errore: guardare le mosse '
      'nella riproduzione.';

  /// Il nome di una causa possibile di errore.
  static String reviewCause(ErrorCause cause) => switch (cause) {
    ErrorCause.memo => 'Memorizzazione',
    ErrorCause.forgottenPieces => 'Pezzi dimenticati',
    ErrorCause.recall => 'Richiamo',
    ErrorCause.wrongSetup => 'Setup sbagliato',
    ErrorCause.parityError => 'Parità',
    ErrorCause.setupExecution => 'Esecuzione del setup',
    ErrorCause.algorithmExecution => "Esecuzione dell'algoritmo",
  };

  /// Una riga che spiega una causa.
  static String reviewCauseHint(ErrorCause cause) => switch (cause) {
    ErrorCause.memo => 'Una lettera è stata memorizzata sbagliata.',
    ErrorCause.forgottenPieces =>
      'Restano pezzi non risolti che le lettere non coprono.',
    ErrorCause.recall =>
      "Durante l'esecuzione è stata ricordata una lettera sbagliata, "
          'anche se la memo era giusta.',
    ErrorCause.wrongSetup =>
      "La lettera era giusta, ma è stato eseguito il setup di un'altra.",
    ErrorCause.parityError =>
      "L'algoritmo di parità è stato dimenticato, eseguito senza che "
          'servisse o eseguito nel posto sbagliato.',
    ErrorCause.setupExecution =>
      'Le mosse del setup o del suo annullamento non sono quelle di '
          'nessuna lettera.',
    ErrorCause.algorithmExecution =>
      "Le mosse dell'algoritmo sono state eseguite in modo errato: una in "
          'più, una in meno o una diversa.',
  };

  /// Dove si verifica un errore: il tipo di blocco, la lettera e che cosa era
  /// atteso e che cosa è stato eseguito.
  static String reviewPoint(ErrorPoint point) {
    final kind = point.kind;
    if (kind == null) {
      return 'Tratto di mosse non riconosciuto';
    }
    if (kind == BlockKind.parity) {
      return switch (point.parityFault) {
        ParityFault.forgotten => 'Algoritmo di parità non eseguito',
        ParityFault.unneeded =>
          'Algoritmo di parità eseguito senza che servisse',
        ParityFault.misplaced =>
          'Algoritmo di parità eseguito nel posto sbagliato',
        null => 'Algoritmo di parità',
      };
    }
    final name = kind == BlockKind.edge ? 'Spigoli' : 'Angoli';
    final index = point.letterIndex;
    final place = index == null ? name : '$name, lettera ${index + 1}';
    final expected = point.expected.join(' ');
    final observed = point.observed.join(' ');
    final details = [
      if (expected.isNotEmpty) 'attesa $expected',
      if (observed.isNotEmpty) 'eseguita $observed',
    ];
    return details.isEmpty ? place : '$place (${details.join(', ')})';
  }

  // Nota dell'utente sulla solve, nella revisione (card #73).
  static const reviewNoteTitle = 'La tua nota';
  static const reviewNoteLabel = 'Nota';
  static const reviewNoteHint = 'Che cosa è successo in questa solve?';
  static const reviewNoteCauseLabel = 'Cause che ritieni più adatte';
  static const reviewNoteCausesHint =
      'Puoi sceglierne più di una: valgono per tutta la solve, non per un '
      'errore solo. Nessuna causa scelta è una scelta valida.';
  static const reviewNoteSave = 'Salva la nota';
  static const reviewNoteSaved = 'Nota salvata.';
  static const reviewNoteNotSaved = 'Nota non salvata: errore del database.';

  // Storico delle solve (card #73).
  static const historyEmpty =
      'Nessuna solve salvata. Le solve del tentativo cronometrato compaiono '
      'qui, con data, esito e tempi.';
  static const historyUnavailable =
      'Lo storico non si può leggere: errore del database.';
  static const historyHasNote = 'Con nota';

  /// Il titolo di una voce dello storico: l'esito e, se c'è, il tempo
  /// ufficiale già scritto in [officialTime] (un DNF non ne ha).
  static String historyTitle(Outcome outcome, String? officialTime) {
    final label = outcomeLabel(outcome);
    return officialTime == null ? label : '$label, $officialTime';
  }

  /// I tempi di una voce dello storico, già scritti.
  static String historyTimes(String memo, String execution, String total) =>
      'Memo $memo, esecuzione $execution, totale $total';

  /// Le cause scelte dall'utente, nella voce dello storico: `Causa: Richiamo`
  /// o `Cause: Memorizzazione, Richiamo`, nell'ordine di [ErrorCause].
  static String historyCauses(Set<ErrorCause> causes) {
    final names = [
      for (final cause in ErrorCause.values)
        if (causes.contains(cause)) reviewCause(cause),
    ];
    return '${names.length == 1 ? 'Causa' : 'Cause'}: ${names.join(', ')}';
  }

  // Miglioramenti della revisione, fuori da card e milestone: scramble, parti
  // dei blocchi, copia negli appunti ed eliminazione di una solve.
  static const reviewScrambleTitle = 'Scramble';
  static const reviewPartSetup = 'Setup';
  static const reviewPartAlgorithm = 'Algoritmo';
  static const reviewPartUndo = 'Undo setup';

  /// Il nome di una parte di un blocco.
  static String reviewPart(BlockPart part) => switch (part) {
    BlockPart.setup => reviewPartSetup,
    BlockPart.algorithm => reviewPartAlgorithm,
    BlockPart.undo => reviewPartUndo,
  };

  static const reviewCopyScramble = 'Copiare lo scramble';
  static const reviewCopyMoves = 'Copiare le mosse eseguite';
  static const reviewCopySection = 'Copiare questa sezione';
  static const reviewCopyAll = 'Copia intera solve';
  static const reviewCopied = 'Copiato negli appunti.';

  /// Una riga del testo copiato: l'etichetta, i due punti e il valore.
  static String reviewShareLine(String label, String value) => '$label: $value';
  static const reviewShareOrientation = 'Orientamento';
  static const reviewShareOutcome = 'Esito';
  static const reviewShareTimes = 'Tempi';
  static const reviewShareMoves = 'Mosse eseguite';
  static const reviewShareSetupMoves = 'Analisi con le setup moves';
  static const reviewShareSetupMovesCurrent =
      'attuali, non quelle salvate nel tentativo';

  // Scelta delle setup moves e degli algoritmi con cui la revisione analizza la
  // solve (card #83).
  static const reviewSetupMovesTitle = 'Analisi con le setup moves';
  static const reviewSetupMovesAttempt = 'Del tentativo';
  static const reviewSetupMovesCurrent = 'Attuali';
  static const reviewSetupMovesAttemptHint =
      'Setup moves e algoritmi salvati con il tentativo, cioè quelli di '
      'quando la solve è stata fatta.';
  static const reviewSetupMovesCurrentHint =
      'Setup moves e algoritmi in uso adesso: servono a rivedere una solve '
      'fatta prima di cambiarli. La solve salvata non cambia.';

  static const deleteAttempt = 'Eliminare la solve';
  static const deleteAttemptButton = 'Elimina la solve';
  static const deleteConfirmTitle = 'Eliminare la solve?';
  static const deleteConfirmBody =
      'La solve, con le sue mosse e la sua nota, sarà eliminata per sempre.';
  static const deleteConfirm = 'Elimina';
  static const deleteCancel = 'Annulla';
  static const deleteDone = 'Solve eliminata.';
  static const deleteFailed = 'Solve non eliminata: errore del database.';

  /// Le mosse di un punto d'errore, contate da 1: `mossa 4` o `mosse 4-9`.
  static String reviewMoveRange(int firstMove, int endMove) =>
      endMove - firstMove == 1
      ? 'mossa ${firstMove + 1}'
      : 'mosse ${firstMove + 1}-$endMove';

  // Errori della revisione, con le loro cause (card #84).

  /// L'intestazione di un errore: il numero, dove si verifica e le sue mosse,
  /// per esempio `Errore 3: Spigoli (eseguita F), mosse 180-198`. Un errore
  /// senza mosse (una lettera dimenticata, la parità mancante) non le ha.
  static String reviewErrorHeading(int number, ErrorPoint point) {
    final where = point.moveCount > 0
        ? '${reviewPoint(point)}, '
              '${reviewMoveRange(point.firstMove, point.endMove)}'
        : reviewPoint(point);
    return 'Errore $number: $where';
  }

  /// Le mosse eseguite in un errore, già scritte.
  static String reviewErrorMoves(String moves) => 'Mosse eseguite: $moves';

  // Tastiera della notazione (card #74)
  static const notationLabel = 'Mosse';
  static const notationBackspace = "Cancellare l'ultimo carattere";
  static const notationClear = 'Cancellare tutto';
  static const notationKeyWide = 'Mossa wide: la faccia e lo strato accanto';
  static const notationKeyPrime = 'Apostrofo: giro antiorario';
  static const notationKeyTwice = 'Mezzo giro';
  static const notationKeyThrice = 'Tre quarti di giro';

  // Schermata della trascrizione delle mosse (card #74)
  static const transcriptionIdleHint =
      'Scegliere come si tiene il cubo, toccare il pulsante ed eseguire le '
      'mosse sul cubo: compaiono scritte in notazione, pronte da copiare.';
  static const transcriptionOrientationLabel =
      'Come si tiene il cubo durante la trascrizione (le mosse si scrivono '
      'con il nome della faccia che si vede: U in alto, R a destra)';
  static const transcriptionStart = 'Iniziare la trascrizione';
  static const transcriptionCubeNotConnected =
      'Cubo non connesso: connettere il cubo dalla schermata iniziale per '
      'iniziare la trascrizione.';
  static const transcriptionRecording = 'Trascrizione in corso';
  static const transcriptionWaiting =
      'Eseguire le mosse sul cubo: compariranno qui.';
  static const transcriptionFinish = 'Finire la trascrizione';
  static const transcriptionFinished = 'Trascrizione finita';
  static const transcriptionEmpty = 'Nessuna mossa trascritta.';
  static const transcriptionCopy = 'Copiare la trascrizione';
  static const transcriptionStopped =
      'Il cubo si è disconnesso: la trascrizione si è chiusa con le mosse '
      'arrivate fin lì.';
  static const transcriptionRewriteHint =
      'Per scrivere le mosse in un altro modo (wide, strati centrali, '
      'rotazioni), cambiare il testo con la tastiera e toccare "Applicare la '
      'scrittura": il testo nuovo deve fare sul cubo le stesse mosse.';
  static const transcriptionKeyboardLabel = 'Scrittura da applicare';
  static const transcriptionRewrite = 'Applicare la scrittura';
  static const transcriptionRewriteAccepted = 'Trascrizione riscritta.';
  static const transcriptionRewriteNotEquivalent =
      'La scrittura non fa le stesse mosse del cubo: la trascrizione non è '
      'cambiata.';
  static const transcriptionRewriteInvalid =
      'Il testo contiene qualcosa che non è una mossa: la trascrizione non è '
      'cambiata.';
  static const transcriptionNew = 'Nuova trascrizione';
  static const transcriptionUse = 'Inserire queste mosse';
  static const transcriptionUseHint =
      'Per mettere queste mosse nella voce che si sta modificando, toccare '
      '"Inserire queste mosse".';

  /// Il numero di mosse della trascrizione: `1 mossa`, `0 mosse`, `5 mosse`.
  static String transcriptionMoveCount(int count) =>
      count == 1 ? '1 mossa' : '$count mosse';

  /// Il testo che dice come è andata una riscrittura, o `null` se non c'è
  /// niente da dire: a trascrizione non finita la riscrittura non si offre,
  /// quindi quell'esito non arriva mai alla schermata.
  static String? transcriptionRewriteResult(RewriteResult result) =>
      switch (result) {
        RewriteResult.accepted => transcriptionRewriteAccepted,
        RewriteResult.notEquivalent => transcriptionRewriteNotEquivalent,
        RewriteResult.invalidNotation => transcriptionRewriteInvalid,
        RewriteResult.notFinished => null,
      };

  // Sezione delle setup moves e degli algoritmi (card #75)
  static const setupMovesIntro =
      'Le setup moves e gli algoritmi in uso. Toccare una voce per cambiarla: '
      'le mosse nuove valgono per i tentativi che cominciano dopo, mentre '
      'quelli già salvati conservano le mosse che avevano.';
  static const setupMovesNoMoves = 'Nessuna mossa';
  static const setupMovesCustomized = 'Modificata';

  /// Il titolo di una sezione dell'elenco: lo stesso nome dell'ambito nella
  /// scelta dell'esercizio, cioè `Spigoli`, `Angoli`, `Soli algoritmi`.
  static String setupMovesSection(ExerciseCategory category) =>
      setupExerciseCategory(category);

  /// Il nome di una voce: `Spigoli, lettera L`, `Algoritmo degli angoli`,
  /// `Parità, variante 2`. Le varianti si contano da 1.
  static String setupMovesEntryLabel(SetupMovesEntry entry) =>
      switch (entry.kind) {
        SetupMovesKind.edgeSetup => 'Spigoli, lettera ${entry.letter}',
        SetupMovesKind.cornerSetup => 'Angoli, lettera ${entry.letter}',
        SetupMovesKind.edgeShortcut =>
          'Scorciatoia, lettera ${entry.letter}, variante ${entry.variant + 1}',
        SetupMovesKind.edgeAlgorithm => 'Algoritmo degli spigoli',
        SetupMovesKind.cornerAlgorithm => 'Algoritmo degli angoli',
        SetupMovesKind.parityAlgorithm =>
          'Parità, variante ${entry.variant + 1}',
      };

  static const setupMovesEditHint =
      'Scrivere le mosse con la tastiera, oppure eseguirle sul cubo, e poi '
      'salvare.';
  static const setupMovesEmptyAllowed =
      'Questa voce può non avere mosse: lo sticker sta già nel bersaglio.';
  static const setupMovesEmptyNotAllowed =
      'Questa voce deve avere almeno una mossa.';
  static const setupMovesEmptyNotAllowedLetter =
      'Questa voce deve avere almeno una mossa: lo sticker non è nel '
      'bersaglio.';

  /// La riga che dice se la [entry] può non avere mosse: sì per la lettera
  /// del bersaglio ([allowsEmpty] vero), altrimenti serve almeno una mossa.
  /// Per le altre lettere il testo dice anche perché: il loro sticker non è
  /// nel bersaglio, nemmeno quando sta sul pezzo del bersaglio.
  static String setupMovesEmptyNote(
    SetupMovesEntry entry, {
    required bool allowsEmpty,
  }) {
    if (allowsEmpty) {
      return setupMovesEmptyAllowed;
    }
    return switch (entry.kind) {
      SetupMovesKind.edgeSetup ||
      SetupMovesKind.cornerSetup => setupMovesEmptyNotAllowedLetter,
      SetupMovesKind.edgeShortcut ||
      SetupMovesKind.edgeAlgorithm ||
      SetupMovesKind.cornerAlgorithm ||
      SetupMovesKind.parityAlgorithm => setupMovesEmptyNotAllowed,
    };
  }

  /// La riga con le mosse di default di una voce.
  static String setupMovesDefaultLine(String notation) =>
      'Predefinito: ${notation.isEmpty ? setupMovesNoMoves : notation}';

  static const setupMovesUseDefault = 'Usare il predefinito';
  static const setupMovesWriteWithCube = 'Scrivere con il cubo';
  static const setupMovesSave = 'Salvare';
  static const setupMovesSaved = 'Salvato.';
  static const setupMovesNotPersisted =
      'Mosse in uso ma non salvate sul telefono: errore del database.';
  static const setupMovesNotChanged = 'Nessun cambiamento: mosse non valide.';

  /// Il testo che dice come è andato un salvataggio.
  static String setupMovesSaveResult(SetupMovesSaveResult result) =>
      switch (result) {
        SetupMovesSaveResult.saved => setupMovesSaved,
        SetupMovesSaveResult.notPersisted => setupMovesNotPersisted,
        SetupMovesSaveResult.empty ||
        SetupMovesSaveResult.invalid ||
        SetupMovesSaveResult.missing => setupMovesNotChanged,
      };

  // Esercizio sulle setup moves e sugli algoritmi (card #75)
  static const setupExerciseOpen = 'Esercitarsi';
  static const setupExerciseTitle = 'Esercizio sulle mosse';
  static const setupExerciseChoicePrompt =
      'Scegliere che cosa esercitare con il cubo.';
  static const setupExerciseWaiting = 'Eseguire le mosse sul cubo.';
  static const setupExerciseCubeNotConnected =
      'Cubo non connesso: connetterlo dalla schermata iniziale.';
  static const setupExerciseCheck = 'Controllare';
  static const setupExerciseRetry = 'Cancellare le mosse';
  static const setupExerciseReveal = 'Rinunciare: mostrare la soluzione';
  static const setupExerciseNext = 'Prossima domanda';
  static const setupExerciseNone =
      'Nessuna voce di questo esercizio ha mosse da chiedere.';
  static const setupExercisePerformedHeading = 'Mosse eseguite sul cubo';
  static const setupExerciseNoMovesPerformed = 'Nessuna mossa eseguita.';
  static const setupExerciseConvention =
      'Le due liste di mosse coincidono: cambia soltanto la convenzione con '
      'cui sono scritte (per esempio le mosse wide o le rotazioni del cubo).';

  /// Il nome dell'ambito dell'esercizio, per la scelta e per la barra:
  /// `Spigoli`, `Angoli`, `Soli algoritmi`.
  static String setupExerciseCategory(ExerciseCategory category) =>
      switch (category) {
        ExerciseCategory.edges => 'Spigoli',
        ExerciseCategory.corners => 'Angoli',
        ExerciseCategory.algorithms => 'Soli algoritmi',
      };

  /// Che cosa si esegue in un ambito, sotto il suo nome nella scelta.
  static String setupExerciseCategoryHint(ExerciseCategory category) =>
      switch (category) {
        ExerciseCategory.edges =>
          'Lo scambio completo di una lettera: setup, algoritmo e '
              'annullamento del setup, oppure una scorciatoia.',
        ExerciseCategory.corners =>
          'Lo scambio completo di una lettera: setup, algoritmo e '
              'annullamento del setup.',
        ExerciseCategory.algorithms =>
          'Gli algoritmi da soli: scambio degli spigoli, scambio degli '
              'angoli e parità.',
      };

  /// Il titolo della schermata dell'esercizio di un ambito.
  static String setupExerciseScreenTitle(ExerciseCategory category) =>
      '$setupExerciseTitle: ${setupExerciseCategory(category).toLowerCase()}';

  /// Che cosa eseguire sul cubo, prima del nome della voce. Per le lettere si
  /// esegue lo scambio intero, così il cubo resta circa risolto.
  static String setupExercisePrompt(ExerciseCategory category) =>
      switch (category) {
        ExerciseCategory.algorithms => "Eseguire l'algoritmo:",
        _ => 'Eseguire lo scambio completo di:',
      };

  /// Come tenere il cubo: le mosse in uso valgono per la presa scelta per i
  /// tentativi. [orientation] è il nome dell'orientamento (colori dei centri).
  static String setupExerciseHold(String orientation) =>
      'Tenere il cubo così: $orientation.';

  /// Il nome della voce nella domanda: come `setupMovesEntryLabel`, ma senza
  /// la variante, perché l'esercizio accetta qualunque alternativa e non ne
  /// chiede una in particolare (`Spigoli, lettera L`, `Parità`).
  static String setupExerciseLabel(SetupMovesEntry entry) =>
      switch (entry.kind) {
        SetupMovesKind.parityAlgorithm => 'Parità',
        _ => setupMovesEntryLabel(entry),
      };

  /// Il punteggio dell'insieme di domande: `Giuste: 3 su 5`.
  static String setupExerciseScore(int correct, int answered) => answered == 0
      ? 'Nessuna risposta ancora'
      : 'Giuste: $correct su $answered';

  /// Il conto delle mosse eseguite: `1 mossa`, `5 mosse`.
  static String setupExerciseMoveCount(int count) =>
      count == 1 ? '1 mossa' : '$count mosse';

  /// L'intestazione delle mosse salvate in app dopo la risposta: con più modi
  /// accettati dice che vale uno qualsiasi.
  static String setupExerciseSavedHeading(int count) => count == 1
      ? 'Mosse salvate in app'
      : 'Mosse salvate in app (vale uno qualsiasi)';

  /// Una riga del resoconto: le mosse di una parte con il suo nome, per
  /// esempio `Setup: R U`, o le sole mosse se non sono divise in parti.
  static String setupExerciseLine(BlockPart? part, String text) =>
      part == null ? text : '${reviewPart(part)}: $text';

  /// Il testo con cui si dice come è andata una risposta.
  static String setupExerciseResult(ExerciseOutcome outcome) =>
      switch (outcome) {
        ExerciseOutcome.correct => 'Giusto.',
        ExerciseOutcome.wrong => 'Sbagliato.',
        ExerciseOutcome.revealed =>
          'Soluzione mostrata: la domanda conta come sbagliata.',
      };

  // Associazioni tra coppie di lettere e parole (card #76)
  static const associationsFirst = 'Prima lettera';
  static const associationsSecond = 'Seconda lettera';
  static const associationsTable = 'Tabella';
  static const associationsTableTitle = 'Tabella delle associazioni';
  static const associationsTableHint =
      'Rosso: coppia senza parola. Toccare una cella per modificarla.';
  static const associationsWordLabel = 'Parola';
  static const associationsWordHint = 'Lasciare vuoto per cancellare.';
  static const associationsSave = 'Salvare';
  static const associationsSaved = 'Salvata.';
  static const associationsCleared = 'Cancellata.';
  static const associationsNotPersisted =
      'In uso ma non salvata sul telefono: errore del database.';
  static const associationsTooLong =
      'Parola troppo lunga: massimo 40 caratteri.';
  static const associationsUnavailable =
      'Associazioni non disponibili: errore nella lettura dei dati.';
  static const associationsRetry = 'Riprovare';
  static const associationsDeselect = 'Deselezionare le lettere';
  static const associationsExerciseOpen = 'Esercitarsi';
  static const associationsExerciseSection = 'Esercizio';
  static const associationsExerciseSectionHint =
      'Mettere alla prova le associazioni già compilate.';
  static const associationsExerciseTitle = 'Esercizio sulle associazioni';
  static const associationsExerciseChoicePrompt =
      "Scegliere il verso dell'esercizio.";
  static const associationsExerciseRight = 'Giusto';
  static const associationsExerciseWrong = 'Sbagliato';
  static const associationsExerciseNone =
      "Compilare almeno un'associazione per esercitarsi.";
  static const associationsExerciseManyPairs =
      'Più coppie hanno questa parola: vale una qualsiasi.';

  /// Il conto delle coppie compilate: `Compilate: 12 su 576`.
  static String associationsCount(int filled, int total) =>
      'Compilate: $filled su $total';

  /// Il nome di una faccia di lettere, dalla prima all'ultima: `A-D`.
  static String associationsFaceLabel(LetterFace face) =>
      '${face.letters.first}-${face.letters.last}';

  /// La coppia di lettere scelta, con uno spazio in mezzo: `W F`.
  static String associationsPair(LetterPair pair) =>
      '${pair.first} ${pair.second}';

  /// Il nome di un verso dell'esercizio, anche titolo della sua schermata.
  static String associationsExerciseDirection(AssociationDirection direction) =>
      switch (direction) {
        AssociationDirection.pairToWord => 'Dalla coppia alla parola',
        AssociationDirection.wordToPair => 'Dalla parola alla coppia',
      };

  /// La spiegazione di un verso dell'esercizio, nella scelta.
  static String associationsExerciseDirectionHint(
    AssociationDirection direction,
  ) => switch (direction) {
    AssociationDirection.pairToWord =>
      'Dalla coppia di lettere ricordare la parola.',
    AssociationDirection.wordToPair =>
      'Dalla parola ricordare la coppia di lettere.',
  };

  /// Il pulsante che mostra la risposta, secondo il verso.
  static String associationsExerciseReveal(AssociationDirection direction) =>
      switch (direction) {
        AssociationDirection.pairToWord => 'Mostrare la parola',
        AssociationDirection.wordToPair => 'Mostrare la coppia',
      };

  /// Il punteggio dell'insieme di domande: `Giuste: 3 su 5`.
  static String associationsExerciseScore(int correct, int answered) =>
      answered == 0
      ? 'Nessuna risposta ancora'
      : 'Giuste: $correct su $answered';

  /// Il testo con cui si dice come è andata la scrittura di una parola.
  static String associationsSaveResult(WordAssociationSaveResult result) =>
      switch (result) {
        WordAssociationSaveResult.saved => associationsSaved,
        WordAssociationSaveResult.cleared => associationsCleared,
        WordAssociationSaveResult.notPersisted => associationsNotPersisted,
        WordAssociationSaveResult.tooLong => associationsTooLong,
      };

  // Dati: esportazione e importazione per categoria (card #76)
  static const dataIntro =
      'Un file per categoria. Importare le solve aggiunge quelle nuove, senza '
      'duplicati; per le altre categorie il file sostituisce i dati attuali.';
  static const dataExport = 'Esportare';
  static const dataImport = 'Importare';
  static const dataUnavailable =
      'Dati non disponibili: errore nella lettura dei dati.';
  static const dataRetry = 'Riprovare';
  static const dataConfirmCancel = 'Annullare';
  static const dataConfirmReplace = 'Sostituire';
  static const dataExported = 'File salvato.';
  static const dataExportFailed = 'Esportazione non riuscita.';
  static const dataUnreadableFile = 'File non leggibile.';
  static const dataImportFailed =
      'Importazione non riuscita: i dati non sono cambiati.';
  static const dataImportedGeneric = 'Importazione completata.';
  static const dataPreferencesImported = 'Preferenze importate.';
  static const dataSetupMovesImported = 'Setup moves e algoritmi importati.';

  /// Il nome di una categoria di dati, titolo della sua scheda.
  static String dataCategoryName(DataCategory category) => switch (category) {
    DataCategory.solves => 'Solve salvate',
    DataCategory.preferences => 'Preferenze',
    DataCategory.setupMoves => 'Setup moves e algoritmi in uso',
    DataCategory.associations => 'Associazioni tra lettere e parole',
  };

  /// Che cosa contiene una categoria e che cosa fa importarla.
  static String dataCategoryHint(DataCategory category) => switch (category) {
    DataCategory.solves =>
      'Lo storico con mosse, tempi, note e cause. Importare aggiunge le solve '
          'nuove, senza duplicati.',
    DataCategory.preferences =>
      'Metodo, schema di lettere e orientazione del cubo. Importare '
          'sostituisce quelle attuali.',
    DataCategory.setupMoves =>
      'Setup moves, scorciatoie e algoritmi. Importare sostituisce quelli '
          'attuali.',
    DataCategory.associations =>
      'La parola di ogni coppia di lettere. Importare sostituisce quelle '
          'attuali.',
  };

  /// Il titolo della conferma prima di importare [category].
  static String dataConfirmTitle(DataCategory category) => switch (category) {
    DataCategory.solves => 'Aggiungere le solve?',
    DataCategory.preferences => 'Sostituire le preferenze?',
    DataCategory.setupMoves => 'Sostituire le setup moves e gli algoritmi?',
    DataCategory.associations => 'Sostituire le associazioni?',
  };

  /// Il testo della conferma prima di importare i dati di [package].
  static String dataConfirmBody(DataPackage package) => switch (package) {
    SolvesPackage(:final solves) =>
      'Le solve del file (${solves.length}) si aggiungono a quelle già '
          'salvate, senza duplicati.',
    PreferencesPackage() =>
      'Le preferenze del file sostituiscono quelle attuali, che non si '
          'potranno ripristinare.',
    SetupMovesPackage() =>
      'Le setup moves e gli algoritmi del file sostituiscono quelli attuali, '
          'che non si potranno ripristinare.',
    AssociationsPackage(:final associations) =>
      'Le associazioni del file (${associations.filledCount}) sostituiscono '
          'quelle attuali, che non si potranno ripristinare.',
  };

  /// Il testo di quando non c'è niente da esportare per [category].
  static String dataNothingToExport(DataCategory category) =>
      switch (category) {
        DataCategory.solves => 'Nessuna solve salvata da esportare.',
        DataCategory.associations =>
          'Nessuna associazione compilata da esportare.',
        DataCategory.preferences ||
        DataCategory.setupMoves => 'Niente da esportare.',
      };

  /// Il testo di un'importazione riuscita.
  static String dataImported(ImportSummary summary) {
    switch (summary.category) {
      case DataCategory.solves:
        final added = switch (summary.count) {
          0 => 'Nessuna solve importata',
          1 => '1 solve importata',
          _ => '${summary.count} solve importate',
        };
        final duplicates = summary.duplicates;
        if (duplicates == 0) {
          return '$added.';
        }
        final already = duplicates == 1
            ? '1 già presente'
            : '$duplicates già presenti';
        return '$added ($already).';
      case DataCategory.preferences:
        return dataPreferencesImported;
      case DataCategory.setupMoves:
        return dataSetupMovesImported;
      case DataCategory.associations:
        return summary.count == 1
            ? '1 associazione importata.'
            : '${summary.count} associazioni importate.';
    }
  }

  /// Il testo con cui si dice com'è finita un'esportazione o un'importazione.
  static String dataNotice(DataTransferNotice notice) {
    final detail = notice.detail;
    switch (notice.kind) {
      case DataTransferNoticeKind.exported:
        return dataExported;
      case DataTransferNoticeKind.nothingToExport:
        return dataNothingToExport(notice.category);
      case DataTransferNoticeKind.exportFailed:
        return dataExportFailed;
      case DataTransferNoticeKind.imported:
        final summary = notice.summary;
        return summary == null ? dataImportedGeneric : dataImported(summary);
      case DataTransferNoticeKind.invalidFile:
        return detail == null || detail.isEmpty
            ? 'File non valido.'
            : 'File non valido: $detail';
      case DataTransferNoticeKind.unreadableFile:
        return dataUnreadableFile;
      case DataTransferNoticeKind.importFailed:
        return dataImportFailed;
    }
  }

  // Tutorial del metodo Old Pochmann (card #77)
  static const tutorialTitle = 'Tutorial: Old Pochmann';
  static const tutorialPrevious = 'Passo precedente';
  static const tutorialNext = 'Passo successivo';
  static const tutorialFlatNetTitle = 'Sviluppo piatto';
  static const tutorialFlatNetHint =
      'Mostra anche gli sticker che il cubo in 3D nasconde. Le lettere sono '
      'quelle dello schema Speffz e stanno sugli sticker, non sui posti: ogni '
      'sticker ha la lettera del posto in cui sta a cubo risolto, e quando le '
      'mosse lo spostano la lettera si sposta con lui.';
  static const tutorialMovesTitle = 'Mosse del passo';
  static const tutorialNoMoves =
      'In questo passo non ci sono mosse: guardare il cubo.';
  static const tutorialDefaultsNote =
      'Il tutorial spiega il metodo con i dati di base (lettere Speffz, '
      'bianco in alto e verde davanti), non con le impostazioni in uso.';

  /// Il numero del passo mostrato: `Passo 3 di 10`.
  static String tutorialStepOf(int number, int total) =>
      'Passo $number di $total';

  /// Il titolo di un passo del tutorial: lo scramble che risolve e che cosa
  /// si fa, con il tipo di pezzo e le lettere. Per esempio `Scramble 1 -
  /// Setup spigolo L` o `Scramble 1 - Setup, scambio e undo setup angoli W e
  /// D`. Il passo sul cubo risolto non ha lo scramble.
  static String tutorialStepTitle(TutorialStep step) {
    final target = _tutorialTarget(step);
    final whole = 'Setup, scambio e undo setup $target';
    final action = switch (step.topic) {
      TutorialTopic.letters => 'Le lettere e i buffer',
      TutorialTopic.buffer => 'Memo di spigoli e angoli',
      TutorialTopic.setup => 'Setup $target',
      TutorialTopic.swap => 'Scambio $target',
      TutorialTopic.undo => 'Undo setup $target',
      TutorialTopic.repeat => whole,
      TutorialTopic.corners => whole,
      TutorialTopic.sideEffects => whole,
      TutorialTopic.parity => 'Parità',
      TutorialTopic.finish => whole,
    };
    final scramble = step.scramble;
    return scramble == null ? action : 'Scramble $scramble - $action';
  }

  /// Il tipo di pezzo e le lettere di un passo: `spigolo L`, `angoli W e D`.
  /// Le lettere sono quelle delle parti del passo, senza ripetizioni.
  static String _tutorialTarget(TutorialStep step) {
    final letters = <String>[];
    BlockKind? kind;
    for (final part in step.parts) {
      final letter = part.letter;
      if (letter != null && !letters.contains(letter)) {
        letters.add(letter);
        kind ??= part.kind;
      }
    }
    if (letters.isEmpty) return '';
    final many = letters.length > 1;
    final String noun;
    if (kind == BlockKind.edge) {
      noun = many ? 'spigoli' : 'spigolo';
    } else {
      noun = many ? 'angoli' : 'angolo';
    }
    final last = letters.removeLast();
    final list = letters.isEmpty ? last : '${letters.join(', ')} e $last';
    return '$noun $list';
  }

  /// Il nome di una parte delle mosse di un passo, con la lettera a cui
  /// appartiene: `Setup, lettera L`, `T-perm, lettera L`, `Ra-perm (parità)`.
  static String tutorialPartLabel(TutorialPart part) {
    final name = switch ((part.kind, part.part)) {
      (BlockKind.parity, _) => 'Ra-perm (parità)',
      (BlockKind.edge, BlockPart.algorithm) => 'T-perm',
      (BlockKind.corner, BlockPart.algorithm) => 'Y-perm ridotta',
      (_, BlockPart.setup) => 'Setup',
      (_, BlockPart.undo) => 'Annullamento del setup',
    };
    final letter = part.letter;
    return letter == null ? name : '$name, lettera $letter';
  }

  /// Il testo che spiega un passo del tutorial, con le lettere e le mosse
  /// del passo.
  static String tutorialText(TutorialStep step) {
    String movesOf(BlockPart role) =>
        step.parts.where((part) => part.part == role).first.moves.join(' ');
    final edges = step.edgeMemo.join(', ');
    final corners = step.cornerMemo.join(', ');
    final letter = step.parts.isEmpty ? '' : step.parts.first.letter ?? '';
    return switch (step.topic) {
      TutorialTopic.letters =>
        'Ogni sticker ha la sua lettera, da A a X (schema Speffz): una serie '
            'per gli spigoli e una per gli angoli. La lettera è quella del '
            'posto in cui lo sticker sta a cubo risolto e lo segue quando le '
            'mosse lo spostano: a cubo mescolato le lettere non sono in '
            'ordine. Il buffer è il pezzo che si scambia a ogni lettera e non '
            'cambia mai. Per gli spigoli è lo spigolo UR, con lo sticker B '
            "(quello sulla faccia U). Per gli angoli è l'angolo LBU, con lo "
            'sticker E (quello sulla faccia L), che il cubo in 3D nasconde: si '
            'vede nello sviluppo piatto. Sono i due sticker in evidenza.',
      TutorialTopic.buffer =>
        'Il cubo è mescolato, quindi le lettere sugli sticker non sono in '
            'ordine. Per ogni lettera si guarda lo sticker che sta nel '
            'buffer: la sua lettera è il posto in cui deve andare, ed è la '
            "lettera da memorizzare. Nel buffer degli spigoli c'è lo sticker "
            '${step.edgeMemo.first}: va nel posto ${step.edgeMemo.first}. '
            "Nel buffer degli angoli c'è lo sticker ${step.cornerMemo.first}: "
            'va nel posto ${step.cornerMemo.first}. Poi si guarda lo sticker '
            'che sta in quel posto: la sua lettera è la successiva, e così '
            'via finché il ciclo si chiude. La memo degli spigoli è $edges e '
            'quella degli angoli è $corners. In evidenza ci sono gli sticker '
            'toccati dai due cicli: il buffer e i posti delle lettere della '
            'memo, per gli spigoli e per gli angoli. Le memo si fanno tutte '
            'prima di eseguire qualsiasi mossa.',
      TutorialTopic.setup =>
        'Il bersaglio è il posto D, cioè lo sticker sulla faccia U dello '
            "spigolo UL: l'algoritmo scambia il buffer con lo sticker che "
            'sta lì. Lo sticker del buffer deve andare nel posto $letter, '
            'quindi il setup porta nel bersaglio lo sticker che ora sta nel '
            'posto $letter, senza spostare gli angoli UBR e URF: quello '
            'sticker è in evidenza e si segue mentre si sposta. Per $letter '
            'il setup è ${movesOf(BlockPart.setup)}.',
      TutorialTopic.swap =>
        "L'algoritmo per gli spigoli è la T-perm "
            '(${movesOf(BlockPart.algorithm)}): scambia lo spigolo del '
            'buffer con quello del bersaglio, i due in evidenza. Lo sticker '
            '$letter, quello del buffer, arriva così nel bersaglio. Ogni '
            'T-perm scambia anche gli angoli UBR e URF.',
      TutorialTopic.undo =>
        'Il setup si annulla con le sue mosse al contrario '
            '(${movesOf(BlockPart.undo)}): lo sticker $letter, che sta nel '
            'bersaglio ed è in evidenza, arriva al suo posto, il posto '
            '$letter, girato nel verso giusto, e il resto del cubo torna '
            "com'era.",
      TutorialTopic.repeat =>
        'Per ogni altra lettera si ripetono gli stessi tre passi: setup, '
            "T-perm, annullamento del setup. Ora nel buffer c'è lo sticker "
            '$letter, che va nel posto $letter: il setup è '
            '${movesOf(BlockPart.setup)}. Si eseguono tutte le lettere degli '
            'spigoli ($edges), poi quelle degli angoli ($corners), o '
            "all'inverso, ma mai mescolate.",
      TutorialTopic.corners =>
        "Per gli angoli il buffer è E (l'angolo LBU) e il bersaglio è V, "
            "lo sticker D dell'angolo DFR. In evidenza ci sono il buffer e "
            'lo sticker che sta nel posto della prima lettera, che il setup '
            "porta nel bersaglio. L'algoritmo è la Y-perm senza la prima e "
            "l'ultima mossa, che scambia LBU e DFR. Il setup non deve "
            "spostare gli spigoli UB e UL, che l'algoritmo scambia ogni "
            'volta. Anche qui, per ogni lettera ($corners): setup, '
            'algoritmo, annullamento del setup. Alla fine il cubo è '
            'risolto.',
      TutorialTopic.sideEffects =>
        'Questo è un altro scramble, con una lettera per gli spigoli '
            '($edges) e una per gli angoli ($corners). Ogni T-perm scambia '
            'anche gli angoli UBR e URF, e ogni Y-perm ridotta gli spigoli '
            'UB e UL. Con un numero pari di lettere questi scambi si '
            'annullano a due a due, ma qui la lettera è una sola. In '
            'evidenza ci sono i due sticker degli spigoli che la T-perm '
            'scambia volutamente (il buffer e lo sticker che il setup '
            'porta nel bersaglio) e i due angoli interi UBR e URF, che la '
            'T-perm scambia senza volerlo: dopo la T-perm restano '
            'scambiati.',
      TutorialTopic.parity =>
        'Con un numero dispari di lettere gli scambi non si annullano. Tra '
            "l'esecuzione degli spigoli e quella degli angoli si esegue la "
            'Ra-perm (${movesOf(BlockPart.algorithm)}), che scambia proprio '
            'gli angoli UBR e URF e gli spigoli UB e UL, in evidenza. Dopo '
            'la Ra-perm gli angoli UBR e URF sono a posto e gli spigoli UB e '
            'UL restano scambiati: li rimette a posto la Y-perm ridotta '
            'della lettera degli angoli, nel passo dopo.',
      TutorialTopic.finish =>
        'Resta la lettera degli angoli ($corners): il setup, la Y-perm '
            "ridotta e l'annullamento del setup rimettono a posto i due "
            'angoli e, scambiando di nuovo UB e UL, anche i due spigoli. In '
            'evidenza ci sono i due sticker degli angoli che la Y-perm '
            'scambia volutamente (il buffer e lo sticker che il setup '
            'porta nel bersaglio) e i due spigoli interi UB e UL, che scambia '
            'senza volerlo. Alla fine il cubo è risolto.',
    };
  }

  // Guida: panoramica delle schermate (card #77)
  static const guideOverviewHeading = 'Panoramica';
  static const guideOverviewIntro =
      'Che cosa si può fare in ogni schermata. Scegliere una schermata: una '
      'replica con dati di esempio ne mostra le zone, una alla volta.';
  static const guideTutorialHeading = 'Tutorial';
  static const guideTutorialSummary =
      'Il metodo Old Pochmann passo per passo, con il cubo in 3D';
  static const overviewPreviousZone = 'Zona precedente';
  static const overviewNextZone = 'Zona successiva';
  static const overviewReplicaNote =
      'La replica usa dati di esempio: i pulsanti non si possono toccare, il '
      'cubo in 3D non si gira e non è quello connesso.';

  /// Il numero della zona in evidenza: `Zona 2 di 4`.
  static String overviewZoneOf(int number, int total) =>
      'Zona $number di $total';

  /// Il titolo di una schermata della panoramica: quello che la schermata ha
  /// nella sua barra, dove c'è (la schermata iniziale ha il nome dell'app).
  static String overviewPageTitle(OverviewPage page) => switch (page) {
    OverviewPage.home => 'Schermata iniziale',
    OverviewPage.connection => connectionTitle,
    OverviewPage.cube => sectionCube,
    OverviewPage.attempt => sectionAttempt,
    OverviewPage.history => sectionReview,
    OverviewPage.review => reviewTitle,
    OverviewPage.transcription => sectionTranscription,
    OverviewPage.algorithms => sectionAlgorithms,
    OverviewPage.associations => sectionAssociations,
    OverviewPage.data => sectionData,
  };

  /// La riga che dice a che cosa serve una schermata della panoramica.
  static String overviewPageSummary(OverviewPage page) => switch (page) {
    OverviewPage.home =>
      'Il punto di partenza: la scheda del cubo e le sezioni',
    OverviewPage.connection => 'Cercare il cubo e confermarne lo stato',
    OverviewPage.cube => 'Il cubo connesso, in 3D',
    OverviewPage.attempt => 'Scramble, memo ed esecuzione, con il tempo',
    OverviewPage.history => 'Le solve salvate, una voce ciascuna',
    OverviewPage.review =>
      'Una solve rivista in 3D, con mosse, lettere e cause',
    OverviewPage.transcription =>
      'Scrivere in notazione le mosse fatte con il cubo',
    OverviewPage.algorithms => 'Elenco, modifica ed esercizio',
    OverviewPage.associations => 'Una parola per ogni coppia di lettere',
    OverviewPage.data => 'Esportare e importare per categoria',
  };

  /// L'etichetta breve di una zona, scritta dentro la sua scatola nello
  /// schema.
  static String overviewZoneLabel(OverviewZone zone) => switch (zone) {
    OverviewZone.homeConnection => 'Scheda del cubo',
    OverviewZone.homeSections => 'Le sezioni',
    OverviewZone.connectionSearch => 'Cubi trovati',
    OverviewZone.connectionStatus => 'Stato della connessione',
    OverviewZone.connectionConfirm => 'Stato del cubo',
    OverviewZone.cubeBluetooth => 'Pulsante Bluetooth',
    OverviewZone.cubeView => 'Cubo in 3D',
    OverviewZone.cubeRotation => 'Rotazione della vista',
    OverviewZone.attemptOrientation => 'Orientamento',
    OverviewZone.attemptStart => 'Nuovo tentativo',
    OverviewZone.attemptScramble => 'Scramble',
    OverviewZone.attemptMemoExecution => 'Memo ed esecuzione',
    OverviewZone.attemptResult => 'Risultato',
    OverviewZone.historyList => 'Elenco delle solve',
    OverviewZone.historyEntry => 'Dentro una voce',
    OverviewZone.historyOpen => 'Aprire la revisione',
    OverviewZone.reviewHeader => 'Esito e tempi',
    OverviewZone.reviewReplay => 'Riproduzione in 3D',
    OverviewZone.reviewSections => 'Mosse, lettere, esito',
    OverviewZone.reviewNote => 'Causa e nota',
    OverviewZone.transcriptionOrientation => 'Come si tiene il cubo',
    OverviewZone.transcriptionStart => 'Iniziare',
    OverviewZone.transcriptionMoves => 'Mosse trascritte',
    OverviewZone.transcriptionRewrite => 'Riscrittura',
    OverviewZone.algorithmsList => 'Elenco delle voci',
    OverviewZone.algorithmsEdit => 'Modifica di una voce',
    OverviewZone.algorithmsExercise => 'Esercizio',
    OverviewZone.associationsLetters => 'Scelta della coppia',
    OverviewZone.associationsWord => 'Parola',
    OverviewZone.associationsTable => 'Tabella',
    OverviewZone.associationsExercise => 'Esercizio',
    OverviewZone.dataCategories => 'Una scheda per categoria',
    OverviewZone.dataExport => 'Esportare',
    OverviewZone.dataImport => 'Importare',
  };

  /// Il testo che spiega una zona di una schermata della panoramica.
  static String overviewZoneText(OverviewZone zone) => switch (zone) {
    OverviewZone.homeConnection =>
      'In alto la scheda dice se il cubo è connesso, con il nome e la '
          'batteria. Toccarla apre la schermata di connessione.',
    OverviewZone.homeSections =>
      "Una scheda per ogni sezione dell'app, con una riga che dice a che "
          'cosa serve. Toccarne una per aprirla.',
    OverviewZone.connectionSearch =>
      'La ricerca elenca i cubi Bluetooth vicini. Toccare il nome del proprio '
          'cubo per connettersi; se la ricerca non riesce, si può cercare di '
          'nuovo.',
    OverviewZone.connectionStatus =>
      'Dice se il cubo non è connesso, si sta connettendo o è connesso, con '
          "la batteria. Quando è connesso c'è il pulsante per disconnetterlo; "
          'se la connessione non riesce, dice come riprovare.',
    OverviewZone.connectionConfirm =>
      "Appena connesso, l'app legge lo stato del cubo e chiede di "
          'confermarlo: coincide con il cubo in mano? È risolto? La vista 3D '
          'e il tentativo partono da questa conferma.',
    OverviewZone.cubeBluetooth =>
      'Il pulsante del Bluetooth nella barra in alto apre la connessione, '
          'per connettere il cubo o controllarne lo stato.',
    OverviewZone.cubeView =>
      'Il cubo connesso, in 3D, che segue le mosse una per una. Se il cubo '
          'non è connesso, o il suo stato è sconosciuto, la vista lo dice. Si '
          'gira anche con le dita, al centro del cubo: uno scorrimento '
          'orizzontale dà y, uno verticale x, una torsione con due dita z, e '
          'ogni gesto fa un quarto di giro. Lì la pagina non scorre.',
    OverviewZone.cubeRotation =>
      'Pulsanti per girare la vista del cubo e per ripristinarla. Sotto ogni '
          'lettera una freccia mostra il verso del giro. Girano solo la '
          'vista: il cubo vero non cambia. In memo ed esecuzione il '
          "ripristino porta all'orientamento scelto.",
    OverviewZone.attemptOrientation =>
      'Si sceglie come si tiene il cubo durante memo ed esecuzione, con due '
          'rotelle: una per il colore in alto e una per quello davanti. '
          'Davanti non compaiono né il colore in alto né il suo opposto. Lo '
          'scramble resta con il bianco in alto e il verde davanti, e il cubo '
          "in 3D si gira nell'orientamento scelto quando parte il tempo.",
    OverviewZone.attemptStart =>
      'Il pulsante fa partire un tentativo da cubo risolto. Serve il cubo '
          'connesso.',
    OverviewZone.attemptScramble =>
      "Lo scramble si esegue sul cubo e l'app ne segue le mosse. Se una "
          'mossa è sbagliata, mostra quali mosse fare per tornare al punto '
          'raggiunto.',
    OverviewZone.attemptMemoExecution =>
      'Dopo lo scramble il tempo scorre in due fasi, memo ed esecuzione, con '
          'il cubo in 3D e i comandi per girarne la vista. Il tentativo si '
          'chiude toccando lo schermo, anche sul cubo: per girare la vista con '
          'le dita basta scorrere il dito.',
    OverviewZone.attemptResult =>
      "Alla fine compare l'esito (successo, +2 o DNF) con i tempi: memo, "
          'esecuzione, totale e tempo ufficiale. Il tentativo si salva e si '
          'può rivedere subito.',
    OverviewZone.historyList =>
      'Una voce per ogni solve salvata. Se non ce ne sono, lo storico lo '
          'dice.',
    OverviewZone.historyEntry =>
      "Ogni voce mostra l'esito con il tempo ufficiale, la data, i tempi di "
          "memo, esecuzione e totale, le cause scelte e un'icona se c'è una "
          "nota. L'icona del cestino elimina la solve, dopo una conferma.",
    OverviewZone.historyOpen =>
      'Toccare una voce apre la revisione di quella solve.',
    OverviewZone.reviewHeader =>
      "In alto l'esito, la data di salvataggio e i tempi della solve, con i "
          'pulsanti per copiare la solve negli appunti e per eliminarla.',
    OverviewZone.reviewReplay =>
      'La solve rivista sul cubo in 3D: mossa avanti e indietro, barra, '
          'riproduzione continua e velocità. Sotto ci sono i comandi per '
          'girare la vista, che si gira anche con le dita, e lo scramble.',
    OverviewZone.reviewSections =>
      'Sopra le viste si sceglie con quali setup moves analizzare la solve: '
          '$reviewSetupMovesAttempt, cioè quelle salvate con la solve, oppure '
          '$reviewSetupMovesCurrent, cioè quelle in uso adesso; la solve '
          'salvata non cambia. Le viste sono tre: le mosse divise in blocchi '
          '(toccare un blocco porta la riproduzione a quel punto), le lettere '
          "eseguite confrontate con quelle attese, e l'esito con le cause.",
    OverviewZone.reviewNote =>
      "Nella vista dell'esito si scelgono le cause che si ritengono più "
          'adatte, anche più di una, e si scrive una nota sulla solve.',
    OverviewZone.transcriptionOrientation =>
      'Si sceglie come si tiene il cubo, con due rotelle: una per il colore '
          'in alto e una per quello davanti. Le mosse si scrivono con il nome '
          'della faccia che si vede.',
    OverviewZone.transcriptionStart =>
      'Il pulsante fa partire la trascrizione. Serve il cubo connesso.',
    OverviewZone.transcriptionMoves =>
      'Le mosse eseguite sul cubo compaiono scritte in notazione, con il '
          'loro numero. Finita la trascrizione, il testo si può copiare.',
    OverviewZone.transcriptionRewrite =>
      'A trascrizione finita le mosse si possono scrivere in un altro modo '
          '(wide, strati centrali, rotazioni) con la tastiera della '
          'notazione: il testo nuovo deve fare le stesse mosse. Se si arriva '
          'da una voce da modificare, le mosse si inseriscono lì.',
    OverviewZone.algorithmsList =>
      'Le setup moves, le scorciatoie e gli algoritmi in uso. Si sceglie una '
          'delle tre sezioni (spigoli, angoli, soli algoritmi) e sotto '
          'compaiono le sue voci. Le voci modificate sono segnate; toccarne '
          'una per cambiarla.',
    OverviewZone.algorithmsEdit =>
      'Le mosse si scrivono con la tastiera oppure eseguendole sul cubo, poi '
          'si salva; si può anche tornare al predefinito. Le mosse nuove '
          'valgono per i tentativi successivi.',
    OverviewZone.algorithmsExercise =>
      'Il pulsante Esercitarsi propone una domanda alla volta su spigoli, '
          'angoli o soli algoritmi: si risponde eseguendo le mosse sul cubo e '
          'poi con Controllare (giusto in verde, sbagliato in rosso). '
          'Cancellare le mosse fa ricominciare la risposta; rinunciare mostra '
          'la soluzione, e la domanda conta come sbagliata.',
    OverviewZone.associationsLetters =>
      'In alto un conto dice quante coppie sono compilate. Si sceglie la '
          'prima e la seconda lettera, per gruppi di lettere (A-D, E-H e così '
          'via).',
    OverviewZone.associationsWord =>
      'Per la coppia scelta si scrive la parola e si salva; lasciare il '
          'campo vuoto per cancellarla.',
    OverviewZone.associationsTable =>
      'La tabella di tutte le coppie: quelle senza parola sono in rosso. '
          'Toccare una cella per modificarla.',
    OverviewZone.associationsExercise =>
      'Mette alla prova le associazioni già compilate, dalla coppia alla '
          'parola o dalla parola alla coppia.',
    OverviewZone.dataCategories =>
      'Solve salvate, preferenze, setup moves e algoritmi, associazioni: '
          'ogni categoria ha la sua scheda e il suo file.',
    OverviewZone.dataExport =>
      "Salva un file con i dati della categoria, nella cartella scelta "
          "dall'utente.",
    OverviewZone.dataImport =>
      'Legge un file e, dopo una conferma, aggiunge le solve nuove senza '
          'duplicati; per le altre categorie sostituisce i dati attuali.',
  };
}
