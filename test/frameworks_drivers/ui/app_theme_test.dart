import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:blindsolveit/frameworks_drivers/ui/app_theme.dart';

/// Il rapporto di contrasto tra due colori, da 1 (uguali) a 21.
double _contrast(Color a, Color b) {
  final first = a.computeLuminance();
  final second = b.computeLuminance();
  final lighter = first > second ? first : second;
  final darker = first > second ? second : first;
  return (lighter + 0.05) / (darker + 0.05);
}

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

  group('SuccessColors: il verde nel tema', () {
    test('i due temi hanno il verde come estensione', () {
      expect(AppTheme.light().extension<SuccessColors>(), isNotNull);
      expect(AppTheme.dark().extension<SuccessColors>(), isNotNull);
    });

    test('il verde del tema chiaro è diverso da quello del tema scuro', () {
      final light = AppTheme.light().successColors;
      final dark = AppTheme.dark().successColors;

      expect(light, isNot(dark));
      expect(light.color, isNot(dark.color));
      expect(light.container, isNot(dark.container));
    });

    test('il verde è verde: la componente verde supera le altre', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final green = theme.successColors;

        for (final color in [green.color, green.container, green.onContainer]) {
          expect(color.g, greaterThan(color.r));
          expect(color.g, greaterThan(color.b));
        }
      }
    });

    test('il verde non è l\'indaco del tema', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        expect(theme.successColors.color, isNot(theme.colorScheme.primary));
        expect(
          theme.successColors.container,
          isNot(theme.colorScheme.primaryContainer),
        );
      }
    });

    test('il testo si legge sopra il verde, nei due temi', () {
      for (final theme in [AppTheme.light(), AppTheme.dark()]) {
        final green = theme.successColors;

        expect(
          _contrast(green.color, green.onColor),
          greaterThanOrEqualTo(4.5),
        );
        expect(
          _contrast(green.container, green.onContainer),
          greaterThanOrEqualTo(4.5),
        );
      }
    });

    test('un tema senza l\'estensione dà il verde della sua luminosità', () {
      expect(
        ThemeData.light().successColors,
        SuccessColors.forBrightness(Brightness.light),
      );
      expect(
        ThemeData.dark().successColors,
        SuccessColors.forBrightness(Brightness.dark),
      );
      expect(ThemeData.light().successColors, AppTheme.light().successColors);
      expect(ThemeData.dark().successColors, AppTheme.dark().successColors);
    });

    test("un tema con l'estensione usa quella", () {
      const own = SuccessColors(
        color: Color(0xFF111111),
        onColor: Color(0xFF222222),
        container: Color(0xFF333333),
        onContainer: Color(0xFF444444),
      );

      final theme = ThemeData(extensions: const [own]);

      expect(theme.successColors, own);
    });

    test('copyWith cambia solo i colori dati', () {
      const base = SuccessColors(
        color: Color(0xFF111111),
        onColor: Color(0xFF222222),
        container: Color(0xFF333333),
        onContainer: Color(0xFF444444),
      );

      final copy = base.copyWith(color: const Color(0xFF999999));

      expect(copy.color, const Color(0xFF999999));
      expect(copy.onColor, base.onColor);
      expect(copy.container, base.container);
      expect(copy.onContainer, base.onContainer);
      expect(base.copyWith(), base);
    });

    test("lerp a metà dà i colori a metà, con un'altra estensione no", () {
      const black = SuccessColors(
        color: Color(0xFF000000),
        onColor: Color(0xFF000000),
        container: Color(0xFF000000),
        onContainer: Color(0xFF000000),
      );
      const white = SuccessColors(
        color: Color(0xFFFFFFFF),
        onColor: Color(0xFFFFFFFF),
        container: Color(0xFFFFFFFF),
        onContainer: Color(0xFFFFFFFF),
      );

      final middle = black.lerp(white, 0.5);

      expect(middle.color, Color.lerp(black.color, white.color, 0.5));
      expect(middle.onColor, Color.lerp(black.onColor, white.onColor, 0.5));
      expect(
        middle.container,
        Color.lerp(black.container, white.container, 0.5),
      );
      expect(black.lerp(white, 0), black);
      expect(black.lerp(white, 1), white);
      expect(black.lerp(null, 0.5), black);
    });

    test('due verdi con gli stessi colori sono uguali', () {
      const first = SuccessColors(
        color: Color(0xFF111111),
        onColor: Color(0xFF222222),
        container: Color(0xFF333333),
        onContainer: Color(0xFF444444),
      );
      const second = SuccessColors(
        color: Color(0xFF111111),
        onColor: Color(0xFF222222),
        container: Color(0xFF333333),
        onContainer: Color(0xFF444444),
      );

      expect(first, second);
      expect(first.hashCode, second.hashCode);
      final other = first.copyWith(onContainer: const Color(0xFF555555));
      expect(first, isNot(other));
    });
  });
}
