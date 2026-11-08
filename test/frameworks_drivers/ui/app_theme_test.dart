import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';

void main() {
  group('AppTheme', () {
    test('il tema chiaro ha la luminosità chiara', () {
      expect(AppTheme.light().brightness, Brightness.light);
      expect(AppTheme.light().colorScheme.brightness, Brightness.light);
    });

    test('il tema scuro ha la luminosità scura', () {
      expect(AppTheme.dark().brightness, Brightness.dark);
      expect(AppTheme.dark().colorScheme.brightness, Brightness.dark);
    });

    test('i due temi hanno colori di sfondo diversi', () {
      expect(
        AppTheme.light().colorScheme.surface,
        isNot(AppTheme.dark().colorScheme.surface),
      );
    });

    test("il colore di partenza resta l'indaco di prima", () {
      expect(
        AppTheme.light().colorScheme.primary,
        ColorScheme.fromSeed(seedColor: Colors.indigo).primary,
      );
      expect(
        AppTheme.dark().colorScheme.primary,
        ColorScheme.fromSeed(
          seedColor: Colors.indigo,
          brightness: Brightness.dark,
        ).primary,
      );
    });
  });
}
