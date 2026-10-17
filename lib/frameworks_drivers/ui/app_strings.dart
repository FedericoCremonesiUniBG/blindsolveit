abstract final class AppStrings {
  static const appTitle = 'BlindSolveIT';
  static const underConstruction = 'In costruzione';

  // Schermata di prova del Bluetooth (provvisoria, card #7)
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
}
