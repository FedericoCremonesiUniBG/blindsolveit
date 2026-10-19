abstract final class AppStrings {
  static const appTitle = 'BlindSolveIT';
  static const underConstruction = 'In costruzione';

  // Schermata di prova del Bluetooth (provvisoria, card #7 e #9)
  static const bleTestTitle = 'Prova Bluetooth';
  static const bleTestStartScan = 'Avvia ricerca';
  static const bleTestStopScan = 'Ferma ricerca';
  static const bleTestNoDevices = 'Nessun cubo GAN trovato';
  static String bleTestScanAddress(String address) =>
      'Indirizzo della scansione: $address';
  static String bleTestAdvertisedMac(String? mac) =>
      'MAC dai dati del produttore: ${mac ?? 'non trovato'}';
  static String bleTestMacMatch(bool match) =>
      match ? 'I due indirizzi coincidono' : 'I due indirizzi NON coincidono';
  static String bleTestManufacturerData(String data) =>
      'Dati del produttore: $data';
  static String bleTestError(String error) => 'Errore: $error';
  static const bleTestCheckServices = 'Connetti e verifica servizi';
  static const bleTestConnecting = 'Connessione in corso...';
  static String bleTestGattCheck({
    required bool service,
    required bool command,
    required bool state,
  }) =>
      'Servizio Gen4: ${service ? 'sì' : 'no'}\n'
      'Caratteristica dei comandi: ${command ? 'sì' : 'no'}\n'
      'Caratteristica delle notifiche: ${state ? 'sì' : 'no'}';

  // Schermata del registro delle mosse (provvisoria, card #13 e #14)
  static const moveLogOpen = 'Registra mosse';
  static const moveLogTitle = 'Registro mosse';
  static const moveLogReady = 'Connesso: esegui le mosse sul cubo';
  static const moveLogDisconnected = 'Cubo disconnesso';
  static const moveLogEmpty = 'Nessuna mossa ricevuta';
  static const moveLogClear = 'Azzera';
  static const moveLogCopy = 'Copia';
  static const moveLogCopied = 'Registro copiato';
  static const moveLogStateLabel = 'Stato';
  static const moveLogBatteryLabel = 'Batteria';
  static const moveLogResetLabel = 'Reset';
  static String moveLogSent(String command) => 'Invio comando: $command';
  static String moveLogBatteryNote(int level) => 'Batteria: $level%';
  static String moveLogFaceletsNote(String facelets, {required bool solved}) {
    final faces = [
      for (var i = 0; i < facelets.length; i += 9) facelets.substring(i, i + 9),
    ];
    return 'Stato: ${faces.join(' ')} (${solved ? 'risolto' : 'non risolto'})';
  }

  static String moveLogSummary({required int count, required int lastSerial}) =>
      'Mosse ricevute: $count, ultimo numero di serie: #$lastSerial';
  static String moveLogNote(String text, int count) =>
      count == 1 ? text : '$text (x$count)';
  static String moveLogRow({
    required int message,
    required int serial,
    required String move,
    required int cubeTimestamp,
    required int? delta,
  }) =>
      'N$message  #$serial  ${move.padRight(2)}  '
      't=$cubeTimestamp  d=${delta ?? '-'}';

  // Schermata di prova di cuber (provvisoria, card #16)
  static const cuberTestTitle = 'Prova cuber';
  static const cuberTestStart = 'Risolvi cubi mescolati';
  static String cuberTestMode(String mode) => 'Modo: $mode';
  static String cuberTestRow({
    required int index,
    required int? moves,
    required int milliseconds,
  }) => '$index: ${moves ?? '-'} mosse, $milliseconds ms';
  static String cuberTestTotal(int milliseconds) => 'Totale: $milliseconds ms';
}
