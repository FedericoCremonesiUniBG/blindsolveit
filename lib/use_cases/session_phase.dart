/// Le fasi di un tentativo cronometrato, nell'ordine in cui si susseguono.
///
/// Per ora ci sono l'avvio e lo scramble. Le fasi seguenti (memo, esecuzione,
/// fine con l'attesa delle mosse in ritardo, risultato) si aggiungono con le
/// card che le realizzano.
enum SessionPhase {
  /// Nessun tentativo in corso.
  idle,

  /// Il tentativo è stato richiesto, ma l'app non sa in che stato sia il
  /// cubo. L'utente lo risolve e lo conferma con "Cubo risolto".
  needsSolvedConfirmation,

  /// Il tentativo è stato richiesto e l'app sa che il cubo non è risolto.
  /// L'utente lo risolve e l'app se ne accorge da sola, mossa dopo mossa; può
  /// anche dire con "Cubo risolto" che l'app si sbaglia.
  needsSolvedCube,

  /// L'utente ha sbagliato una mossa dello scramble. Lo scramble è scartato e
  /// l'app aspetta che l'utente risolva il cubo, come in [needsSolvedCube], per
  /// ricominciare con un nuovo scramble.
  scrambleMistake,

  /// Il cubo è risolto e le preferenze sono state lette: l'utente esegue lo
  /// scramble, che prima compare dopo un istante di calcolo.
  scramble;

  /// Vero nelle fasi in cui l'app aspetta che il cubo sia risolto.
  bool get isStarting =>
      this == needsSolvedConfirmation ||
      this == needsSolvedCube ||
      this == scrambleMistake;
}
