/// Ricava il MAC di un cubo GAN dai dati del produttore del suo annuncio BLE.
///
/// Traduzione di `extractMAC` di gan-web-bluetooth (Andy Fedotov, licenza MIT).
/// I cubi GAN usano un identificativo di produttore che termina con 0x01 e
/// trasmettono il MAC al contrario negli ultimi 6 dei primi 9 byte.
/// Restituisce null se i dati non sono di un cubo GAN o sono troppo corti.
String? ganMacFromManufacturerData(int companyId, List<int> payload) {
  if ((companyId & 0xFF) != 0x01) {
    return null;
  }
  final bytes = payload.take(9).toList();
  if (bytes.length < 6) {
    return null;
  }
  final macBytes = bytes.sublist(bytes.length - 6).reversed;
  return macBytes
      .map((b) => b.toRadixString(16).toUpperCase().padLeft(2, '0'))
      .join(':');
}
