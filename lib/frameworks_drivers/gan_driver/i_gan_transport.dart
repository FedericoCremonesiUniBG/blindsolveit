import 'dart:typed_data';

/// Un dispositivo Bluetooth visto dalla scansione.
final class ScannedDevice {
  const ScannedDevice({
    required this.id,
    required this.name,
    this.manufacturerData = const {},
  });

  /// L'identificativo con cui il trasporto riconosce il dispositivo. Su
  /// Android coincide con il MAC.
  final String id;

  /// Il nome Bluetooth, per esempio quello che inizia con "GAN".
  final String name;

  /// I dati del produttore dell'annuncio, per identificativo del produttore.
  final Map<int, List<int>> manufacturerData;
}

/// Il Bluetooth visto dal driver GAN: cerca i cubi, tiene il collegamento e
/// porta i byte da e verso il cubo, senza sapere cosa contengano.
///
/// La realizza `UniversalBleGanTransport`, che usa la radio del telefono; nei
/// test la sostituisce un trasporto finto. Cifratura e formato dei messaggi
/// restano al driver.
abstract interface class IGanTransport {
  /// Cerca i dispositivi il cui nome inizia con [namePrefix]. Il flusso emette
  /// ogni dispositivo trovato; la ricerca parte quando qualcuno si mette in
  /// ascolto e si ferma quando smette.
  Stream<ScannedDevice> scan({required String namePrefix});

  /// Si collega al dispositivo [deviceId] e si iscrive alle notifiche del
  /// cubo. Lancia un errore se il collegamento non riesce.
  Future<void> connect(String deviceId);

  /// Chiude il collegamento.
  Future<void> disconnect();

  /// I messaggi mandati dal cubo, così come arrivano (cifrati). Flusso
  /// broadcast valido per tutta la vita del trasporto, anche prima della
  /// connessione, così chi lo ascolta non perde i messaggi subito dopo.
  Stream<Uint8List> get notifications;

  /// Un evento ogni volta che il collegamento finisce, per iniziativa del cubo
  /// o dell'app. Flusso broadcast.
  Stream<void> get disconnections;

  /// Scrive [message] (già cifrato) sulla caratteristica dei comandi del cubo.
  Future<void> write(Uint8List message);
}
