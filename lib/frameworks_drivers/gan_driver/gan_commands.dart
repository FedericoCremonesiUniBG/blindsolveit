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

/// Il massimo di mosse che [buildGanGen4HistoryCommand] può chiedere. Con gli
/// arrotondamenti la richiesta arriva a 24 mosse, il massimo che il cubo manda
/// in un solo pacchetto: oltre, divide la risposta in due pacchetti e il
/// secondo ha il numero di serie sbagliato.
const ganMaxHistoryRequest = 22;

/// Costruisce la richiesta delle ultime [count] mosse, la più recente delle
/// quali ha il numero di serie [newestSerial] (da 0 a 255), in chiaro: prima
/// di inviarla va cifrata con `GanEncrypter.encrypt`.
///
/// Il cubo risponde bene solo se il numero di partenza è dispari e il numero
/// di mosse è pari (prova della card #35 su un GAN i4): con una partenza pari
/// il numero di serie della risposta è sbagliato. Perciò se [newestSerial] è
/// pari si parte da quello successivo (il primo posto della risposta è vuoto)
/// e il numero di mosse si porta al pari successivo, senza oltrepassare lo 0.
/// La risposta può quindi contenere una mossa in più delle [count] chieste,
/// ma sempre con il numero di serie giusto.
///
/// Lancia [RangeError] se [newestSerial] non è tra 0 e 255 o se [count] non è
/// tra 1 e [ganMaxHistoryRequest].
Uint8List buildGanGen4HistoryCommand({
  required int newestSerial,
  required int count,
}) {
  RangeError.checkValueInInterval(newestSerial, 0, 255, 'newestSerial');
  RangeError.checkValueInInterval(count, 1, ganMaxHistoryRequest, 'count');
  final start = newestSerial.isEven ? newestSerial + 1 : newestSerial;
  var wanted = count + start - newestSerial;
  if (wanted.isOdd) {
    wanted++;
  }
  if (wanted > start + 1) {
    wanted = start + 1;
  }
  return Uint8List(20)..setAll(0, [0xD1, 0x04, start, 0x00, wanted, 0x00]);
}
