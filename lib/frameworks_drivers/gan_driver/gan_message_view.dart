import 'dart:typed_data';

/// Lettura di numeri a partire da un bit qualsiasi di un messaggio GAN.
///
/// Traduzione di `GanProtocolMessageView` di gan-web-bluetooth (Andy Fedotov,
/// licenza MIT). I campi dei messaggi Gen4 non sono allineati ai byte: per
/// esempio il verso di una mossa occupa 2 bit e la faccia i 6 successivi.
class GanMessageView {
  GanMessageView(this._message);

  final Uint8List _message;

  /// Legge [bitLength] bit a partire dal bit [startBit]; il bit 0 è il più
  /// significativo del primo byte. Ammesse lunghezze fino a 8 bit, oppure 16 e
  /// 32 bit, che si leggono a byte e possono essere little endian.
  int getBitWord(int startBit, int bitLength, {bool littleEndian = false}) {
    if (bitLength <= 8) {
      return _readBits(startBit, bitLength);
    }
    if (bitLength != 16 && bitLength != 32) {
      throw ArgumentError('Lunghezza non supportata: $bitLength bit');
    }
    final byteCount = bitLength ~/ 8;
    var result = 0;
    for (var i = 0; i < byteCount; i++) {
      final byte = _readBits(startBit + 8 * i, 8);
      final position = littleEndian ? i : byteCount - 1 - i;
      result |= byte << (8 * position);
    }
    return result;
  }

  int _readBits(int startBit, int bitLength) {
    var result = 0;
    for (var i = 0; i < bitLength; i++) {
      final bit = startBit + i;
      final value = (_message[bit ~/ 8] >> (7 - bit % 8)) & 1;
      result = (result << 1) | value;
    }
    return result;
  }
}
