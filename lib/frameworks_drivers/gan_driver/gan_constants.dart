/// Costanti del protocollo GAN Gen4, usato dal GAN i4.
///
/// Tradotte da `gan-cube-definitions.ts` di gan-web-bluetooth
/// (Andy Fedotov, licenza MIT).
abstract final class GanGen4 {
  /// Prefisso del nome Bluetooth dei cubi GAN.
  static const namePrefix = 'GAN';

  /// Servizio BLE del protocollo Gen4.
  static const service = '00000010-0000-fff7-fff6-fff5fff4fff0';

  /// Caratteristica su cui l'app scrive i comandi per il cubo.
  static const commandCharacteristic = '0000fff5-0000-1000-8000-00805f9b34fb';

  /// Caratteristica da cui arrivano le notifiche del cubo.
  static const stateCharacteristic = '0000fff6-0000-1000-8000-00805f9b34fb';

  /// Chiave AES-128 di base, comune ai cubi GAN Gen2, Gen3 e Gen4.
  /// La chiave del singolo cubo si ottiene combinandola con il suo MAC.
  static const baseKey = <int>[
    0x01,
    0x02,
    0x42,
    0x28,
    0x31,
    0x91,
    0x16,
    0x07,
    0x20,
    0x05,
    0x18,
    0x54,
    0x42,
    0x11,
    0x12,
    0x53,
  ];

  /// Vettore di inizializzazione (IV) AES di base, salato con il MAC come la chiave.
  static const baseIv = <int>[
    0x11,
    0x03,
    0x32,
    0x28,
    0x21,
    0x01,
    0x76,
    0x27,
    0x20,
    0x95,
    0x78,
    0x14,
    0x32,
    0x12,
    0x02,
    0x43,
  ];
}
