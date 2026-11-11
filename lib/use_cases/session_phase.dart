/// Le fasi di un tentativo cronometrato, nell'ordine in cui si susseguono.
///
/// Dall'avvio al risultato: [idle], l'attesa del cubo risolto
/// ([needsSolvedConfirmation], [needsSolvedCube], [scrambleMistake]), lo
/// [scramble], la [memo], l'[execution], l'[ending] e infine [finished].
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

  /// Lo scramble non si può portare a termine: le correzioni di una mossa
  /// sbagliata non hanno riportato il cubo al punto raggiunto, oppure alla fine
  /// il cubo non è nello stato dello scramble. Lo scramble è scartato e l'app
  /// aspetta che l'utente risolva il cubo, come in [needsSolvedCube], per
  /// ricominciare con un nuovo scramble.
  scrambleMistake,

  /// Il cubo è risolto e le preferenze sono state lette: l'utente esegue lo
  /// scramble, che prima compare dopo un istante di calcolo.
  scramble,

  /// Lo scramble è finito e il cronometro corre: l'utente memorizza. Dura
  /// fino alla prima mossa del cubo.
  memo,

  /// L'utente ha fatto la prima mossa dopo lo scramble e risolve il cubo. Il
  /// cronometro corre fino al tocco.
  execution,

  /// L'utente ha toccato lo schermo per chiudere il tentativo e l'app aspetta
  /// un momento le mosse eseguite prima del tocco e arrivate in ritardo.
  ending,

  /// Il tentativo è finito e l'`Attempt` è pronto. Resta così finché
  /// l'utente non annulla o ne avvia un altro.
  finished;

  /// Vero nelle fasi in cui l'app aspetta che il cubo sia risolto.
  bool get isStarting =>
      this == needsSolvedConfirmation ||
      this == needsSolvedCube ||
      this == scrambleMistake;

  /// Vero in ogni fase in cui c'è un tentativo da portare avanti, dall'attesa
  /// del cubo risolto a [ending]. Falso in [idle] e in [finished]. Sono le fasi
  /// in cui lo schermo resta acceso e in cui un tentativo si può interrompere.
  bool get isActive => this != idle && this != finished;

  /// Vero dallo scramble al tentativo finito: le fasi in cui ci sono le
  /// preferenze e i dati del tentativo.
  bool get isAttempt =>
      this == scramble ||
      this == memo ||
      this == execution ||
      this == ending ||
      this == finished;
}
