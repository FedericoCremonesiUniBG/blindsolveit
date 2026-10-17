import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/gan_driver/gan_constants.dart';

void main() {
  test('chiave e IV di base sono da 16 byte (AES-128)', () {
    expect(GanGen4.baseKey, hasLength(16));
    expect(GanGen4.baseIv, hasLength(16));
  });

  test('gli UUID sono in minuscolo, come li restituisce universal_ble', () {
    for (final uuid in [
      GanGen4.service,
      GanGen4.commandCharacteristic,
      GanGen4.stateCharacteristic,
    ]) {
      expect(uuid, uuid.toLowerCase());
    }
  });
}
