import 'dart:typed_data';

/// Comandi che l'app può inviare a un cubo GAN Gen4 (card #14).
enum GanCommand {
  /// Chiede lo stato del cubo; la risposta è un messaggio di stato (`0xED`).
  requestFacelets,

  /// Chiede il livello della batteria; la risposta è un messaggio `0xEF`.
  requestBattery,

  /// Chiede al cubo di considerare "risolto" il suo stato interno, senza
  /// muovere i pezzi.
  requestReset,
}

/// Costruisce il messaggio di 20 byte del [command], in chiaro: prima di
/// inviarlo va cifrato con `GanEncrypter.encrypt`.
///
/// I byte vengono da gan-web-bluetooth (Andy Fedotov, licenza MIT).
Uint8List buildGanGen4Command(GanCommand command) {
  final bytes = switch (command) {
    GanCommand.requestFacelets => const [0xDD, 0x04, 0x00, 0xED],
    GanCommand.requestBattery => const [0xDD, 0x04, 0x00, 0xEF],
    GanCommand.requestReset => const [
      0xD2,
      0x0D,
      0x05,
      0x39,
      0x77,
      0x00,
      0x00,
      0x01,
      0x23,
      0x45,
      0x67,
      0x89,
      0xAB,
      0x00,
      0x00,
      0x00,
    ],
  };
  return Uint8List(20)..setAll(0, bytes);
}
