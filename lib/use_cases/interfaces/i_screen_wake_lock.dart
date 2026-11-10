/// Il blocco dello spegnimento dello schermo del telefono.
///
/// Durante un tentativo la memo può durare minuti senza che l'utente tocchi lo
/// schermo, e un telefono che si spegne nasconde il cronometro e lo scramble.
/// Il `SessionOrchestrator` tiene lo schermo acceso con questa interfaccia,
/// che in produzione realizza `WakelockPlusScreenWakeLock`.
///
/// Il blocco è una comodità: il sistema operativo lo può togliere in qualunque
/// momento e le richieste possono fallire. Chi le usa non deve dipendere dal
/// loro esito.
abstract interface class IScreenWakeLock {
  /// Chiede che lo schermo non si spenga da solo.
  Future<void> enable();

  /// Lascia che lo schermo si spenga da solo, come prima di [enable].
  Future<void> disable();
}
