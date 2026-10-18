import 'dart:typed_data';

import 'package:pointycastle/export.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_constants.dart';

/// Cifratura dei messaggi dei cubi GAN: AES-128 in modalità CBC, con chiave e
/// IV di base "salati" con il MAC del cubo.
///
/// Traduzione di `GanGen2CubeEncrypter` di gan-web-bluetooth (Andy Fedotov,
/// licenza MIT), che Gen3 e Gen4 riusano senza modifiche.
class GanEncrypter {
  GanEncrypter._(this._key, this._iv);

  /// Crea la cifratura del cubo con questo MAC, nel formato "0C:3D:5E:BD:A2:6E".
  factory GanEncrypter.forMac(String mac) {
    final salt = _saltFromMac(mac);
    final key = Uint8List.fromList(GanGen4.baseKey);
    final iv = Uint8List.fromList(GanGen4.baseIv);
    for (var i = 0; i < 6; i++) {
      // Modulo 255 e non 256, come nella libreria originale.
      key[i] = (key[i] + salt[i]) % 0xFF;
      iv[i] = (iv[i] + salt[i]) % 0xFF;
    }
    return GanEncrypter._(key, iv);
  }

  final Uint8List _key;
  final Uint8List _iv;

  /// Decifra un messaggio ricevuto dal cubo.
  Uint8List decrypt(Uint8List data) {
    _checkLength(data);
    final result = Uint8List.fromList(data);
    if (result.length > 16) {
      _processChunk(result, result.length - 16, forEncryption: false);
    }
    _processChunk(result, 0, forEncryption: false);
    return result;
  }

  /// Cifra un messaggio da inviare al cubo.
  Uint8List encrypt(Uint8List data) {
    _checkLength(data);
    final result = Uint8List.fromList(data);
    _processChunk(result, 0, forEncryption: true);
    if (result.length > 16) {
      _processChunk(result, result.length - 16, forEncryption: true);
    }
    return result;
  }

  /// Cifra o decifra i 16 byte di [buffer] che iniziano da [offset].
  void _processChunk(
    Uint8List buffer,
    int offset, {
    required bool forEncryption,
  }) {
    final cipher = CBCBlockCipher(AESEngine())
      ..init(forEncryption, ParametersWithIV(KeyParameter(_key), _iv));
    final chunk = Uint8List(16);
    cipher.processBlock(buffer, offset, chunk, 0);
    buffer.setRange(offset, offset + 16, chunk);
  }

  static void _checkLength(Uint8List data) {
    if (data.length < 16) {
      throw ArgumentError('Il messaggio deve essere lungo almeno 16 byte');
    }
  }

  /// Il sale sono i 6 byte del MAC in ordine inverso.
  static Uint8List _saltFromMac(String mac) {
    final bytes = mac.split(':').map((part) => int.parse(part, radix: 16));
    if (bytes.length != 6) {
      throw ArgumentError('MAC non valido: $mac');
    }
    return Uint8List.fromList(bytes.toList().reversed.toList());
  }
}
