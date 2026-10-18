import 'package:flutter_test/flutter_test.dart';

import 'gan_i4_capture.dart';

void main() {
  final capture = GanI4Capture.load();

  test('contiene il MAC del cubo registrato', () {
    expect(capture.mac, '0C:3D:5E:BD:A2:6E');
  });

  test('contiene 161 pacchetti cifrati da 20 byte', () {
    expect(capture.notifications, hasLength(161));
    for (final packet in capture.notifications) {
      expect(packet, hasLength(20));
    }
  });

  test('contiene 30 mosse: due T-perm consecutive', () {
    const tPerm = "R U R' U' R' F R R U' R' U' R U R' F'";
    expect(capture.moves.map((m) => m.move).join(' '), '$tPerm $tPerm');
  });

  test('contiene 11 stati del cubo e la batteria al 37%', () {
    expect(capture.facelets, hasLength(11));
    expect(capture.batteryLevel, 37);
  });
}
