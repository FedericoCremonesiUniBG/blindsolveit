import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_mac.dart';

void main() {
  group('ganMacFromManufacturerData', () {
    test('ricava il MAC dagli ultimi 6 dei primi 9 byte, al contrario', () {
      const payload = [0x00, 0x00, 0x00, 0x6E, 0xA2, 0xBD, 0x5E, 0x3D, 0x0C];
      expect(ganMacFromManufacturerData(0x0001, payload), '0C:3D:5E:BD:A2:6E');
    });

    test('ignora i byte oltre il nono', () {
      const payload = [
        0x00,
        0x00,
        0x00,
        0x6E,
        0xA2,
        0xBD,
        0x5E,
        0x3D,
        0x0C,
        0xFF,
        0xFF,
      ];
      expect(ganMacFromManufacturerData(0x0001, payload), '0C:3D:5E:BD:A2:6E');
    });

    test('accetta ogni identificativo di produttore che termina con 0x01', () {
      const payload = [0x00, 0x00, 0x00, 0x6E, 0xA2, 0xBD, 0x5E, 0x3D, 0x0C];
      expect(ganMacFromManufacturerData(0xA501, payload), '0C:3D:5E:BD:A2:6E');
    });

    test('restituisce null se il produttore non è GAN', () {
      const payload = [0x00, 0x00, 0x00, 0x6E, 0xA2, 0xBD, 0x5E, 0x3D, 0x0C];
      expect(ganMacFromManufacturerData(0x004C, payload), isNull);
    });

    test('restituisce null se i dati sono troppo corti', () {
      expect(ganMacFromManufacturerData(0x0001, [0x01, 0x02, 0x03]), isNull);
    });
  });
}
