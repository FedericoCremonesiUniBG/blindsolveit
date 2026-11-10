/// Perché un tentativo si è interrotto prima di finire.
///
/// Un tentativo interrotto si scarta e non si salva. Il motivo arriva da
/// `SessionOrchestrator.interruptions` e resta in
/// `SessionOrchestrator.interruption`, perché la schermata lo spieghi
/// all'utente (i testi sono in `AppStrings`).
enum InterruptionReason {
  /// Il cubo si è disconnesso.
  disconnected,

  /// Lo stato noto del cubo è tornato sconosciuto durante lo scramble, la
  /// memo, l'esecuzione o l'attesa della fine. Succede quando il connettore
  /// non riesce a recuperare delle mosse perse: senza quelle il tentativo non
  /// si potrebbe valutare, e l'app non sa più in che stato sia il cubo.
  unknownState,

  /// L'utente ha lasciato la schermata del tentativo.
  leftScreen,

  /// L'app è passata in background.
  appInBackground,

  /// Lo scramble non si è trovato: il tentativo non è nemmeno cominciato. La
  /// causa tecnica è in `SessionOrchestrator.scrambleError`.
  scrambleUnavailable,
}
