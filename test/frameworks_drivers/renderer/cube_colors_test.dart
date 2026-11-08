import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';

void main() {
  test('ogni faccia del cubo ha un colore', () {
    expect(cubeFaceColors.keys, unorderedEquals(Face.values));
  });

  test('i sei colori sono diversi tra loro', () {
    expect(cubeFaceColors.values.toSet(), hasLength(6));
  });

  test('seguono lo schema standard: bianco in alto, verde davanti', () {
    expect(cubeFaceColors, const {
      Face.up: Colors.white,
      Face.right: Colors.red,
      Face.front: Colors.green,
      Face.down: Colors.yellow,
      Face.left: Colors.orange,
      Face.back: Colors.blue,
    });
  });
}
