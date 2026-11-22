/// Una schermata dell'app descritta dalla panoramica della guida (card #77),
/// nell'ordine in cui la guida le elenca.
///
/// La panoramica mostra ogni schermata come una replica con dati d'esempio,
/// divisa nelle sue [zones], una alla volta in evidenza.
enum OverviewPage {
  /// La schermata iniziale: la scheda del cubo e le sezioni.
  home,

  /// La connessione al cubo.
  connection,

  /// La vista del cubo connesso in 3D.
  cube,

  /// Il tentativo cronometrato.
  attempt,

  /// L'elenco delle solve salvate.
  history,

  /// La revisione di una solve.
  review,

  /// La trascrizione delle mosse.
  transcription,

  /// Le setup moves e gli algoritmi.
  algorithms,

  /// Le associazioni tra coppie di lettere e parole.
  associations,

  /// L'esportazione e l'importazione dei dati.
  data;

  /// Le zone della schermata, dall'alto in basso: è anche l'ordine in cui la
  /// guida le spiega.
  List<OverviewZone> get zones => [
    for (final zone in OverviewZone.values)
      if (zone.page == this) zone,
  ];
}

/// Una zona di una schermata della panoramica: una parte della schermata che
/// serve a una cosa sola.
///
/// L'ordine dei valori è quello dall'alto in basso dentro ogni schermata, e le
/// zone di una schermata stanno una dopo l'altra. I testi di ogni zona sono in
/// `AppStrings`.
enum OverviewZone {
  // Schermata iniziale
  homeConnection(OverviewPage.home),
  homeSections(OverviewPage.home),

  // Connessione al cubo
  connectionSearch(OverviewPage.connection),
  connectionStatus(OverviewPage.connection),
  connectionConfirm(OverviewPage.connection),

  // Vista del cubo
  cubeBluetooth(OverviewPage.cube),
  cubeView(OverviewPage.cube),
  cubeRotation(OverviewPage.cube),

  // Tentativo cronometrato
  attemptOrientation(OverviewPage.attempt),
  attemptStart(OverviewPage.attempt),
  attemptScramble(OverviewPage.attempt),
  attemptMemoExecution(OverviewPage.attempt),
  attemptResult(OverviewPage.attempt),

  // Storico delle solve
  historyList(OverviewPage.history),
  historyEntry(OverviewPage.history),
  historyOpen(OverviewPage.history),

  // Revisione della solve
  reviewHeader(OverviewPage.review),
  reviewReplay(OverviewPage.review),
  reviewSections(OverviewPage.review),
  reviewNote(OverviewPage.review),

  // Trascrizione delle mosse
  transcriptionOrientation(OverviewPage.transcription),
  transcriptionStart(OverviewPage.transcription),
  transcriptionMoves(OverviewPage.transcription),
  transcriptionRewrite(OverviewPage.transcription),

  // Setup moves e algoritmi
  algorithmsList(OverviewPage.algorithms),
  algorithmsEdit(OverviewPage.algorithms),
  algorithmsExercise(OverviewPage.algorithms),

  // Associazioni
  associationsLetters(OverviewPage.associations),
  associationsWord(OverviewPage.associations),
  associationsTable(OverviewPage.associations),
  associationsExercise(OverviewPage.associations),

  // Dati
  dataCategories(OverviewPage.data),
  dataExport(OverviewPage.data),
  dataImport(OverviewPage.data);

  const OverviewZone(this.page);

  /// La schermata a cui appartiene la zona.
  final OverviewPage page;
}
