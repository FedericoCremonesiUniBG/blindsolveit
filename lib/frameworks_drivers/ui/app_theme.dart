import 'package:flutter/material.dart';

/// Le misure di spazio dell'app, in pixel logici. Ogni schermata le usa al
/// posto di numeri sparsi, così distanze e margini sono gli stessi ovunque.
abstract final class AppSpacing {
  /// Tra due elementi vicini: una riga e il suo pulsante, due pulsanti.
  static const small = 8.0;

  /// Il margine delle schermate e la distanza tra due gruppi di elementi.
  static const medium = 16.0;

  /// La distanza tra due parti distinte di una schermata.
  static const large = 24.0;

  /// La larghezza massima del contenuto di una schermata. Su uno schermo più
  /// largo (un tablet, il telefono girato) il contenuto resta di questa
  /// larghezza, al centro.
  static const contentMaxWidth = 480.0;
}

/// Il verde dell'app, per dire che una risposta è giusta.
///
/// I colori di Material 3 partono dall'indaco e non hanno un verde. Questi
/// quattro sono ricavati con lo stesso metodo ([ColorScheme.fromSeed]) da un
/// seme verde, nel tema chiaro e in quello scuro, e si usano come le coppie
/// del tema: [color] con [onColor] per un pulsante, [container] con
/// [onContainer] per un riquadro.
///
/// Sono un'estensione del tema ([ThemeExtension]): una schermata li legge con
/// `Theme.of(context).successColors`, come legge gli altri colori, e continua
/// a non scrivere nessun colore a mano. Se il tema non ha l'estensione (per
/// esempio un `MaterialApp` di prova senza [AppTheme]), `successColors` dà il
/// verde della luminosità del tema.
class SuccessColors extends ThemeExtension<SuccessColors> {
  /// Crea i colori dai quattro valori dati.
  const SuccessColors({
    required this.color,
    required this.onColor,
    required this.container,
    required this.onContainer,
  });

  /// Il colore di partenza da cui si ricava il verde.
  static const seedColor = Colors.green;

  static final SuccessColors _light = SuccessColors._fromSeed(Brightness.light);
  static final SuccessColors _dark = SuccessColors._fromSeed(Brightness.dark);

  factory SuccessColors._fromSeed(Brightness brightness) {
    final scheme = ColorScheme.fromSeed(
      seedColor: seedColor,
      brightness: brightness,
    );
    return SuccessColors(
      color: scheme.primary,
      onColor: scheme.onPrimary,
      container: scheme.primaryContainer,
      onContainer: scheme.onPrimaryContainer,
    );
  }

  /// Il verde per la [brightness] data: quello del tema chiaro o del tema
  /// scuro.
  static SuccessColors forBrightness(Brightness brightness) =>
      switch (brightness) {
        Brightness.light => _light,
        Brightness.dark => _dark,
      };

  /// Il verde pieno, per un pulsante.
  final Color color;

  /// Il colore del testo e delle icone sopra [color].
  final Color onColor;

  /// Il verde chiaro (scuro nel tema scuro), per un riquadro.
  final Color container;

  /// Il colore del testo e delle icone sopra [container].
  final Color onContainer;

  @override
  SuccessColors copyWith({
    Color? color,
    Color? onColor,
    Color? container,
    Color? onContainer,
  }) {
    return SuccessColors(
      color: color ?? this.color,
      onColor: onColor ?? this.onColor,
      container: container ?? this.container,
      onContainer: onContainer ?? this.onContainer,
    );
  }

  @override
  SuccessColors lerp(ThemeExtension<SuccessColors>? other, double t) {
    if (other is! SuccessColors) {
      return this;
    }
    return SuccessColors(
      color: Color.lerp(color, other.color, t)!,
      onColor: Color.lerp(onColor, other.onColor, t)!,
      container: Color.lerp(container, other.container, t)!,
      onContainer: Color.lerp(onContainer, other.onContainer, t)!,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is SuccessColors &&
      other.color == color &&
      other.onColor == onColor &&
      other.container == container &&
      other.onContainer == onContainer;

  @override
  int get hashCode => Object.hash(color, onColor, container, onContainer);
}

/// Il verde di un tema, o quello della sua luminosità se il tema non ha
/// l'estensione [SuccessColors].
extension SuccessColorsOfTheme on ThemeData {
  SuccessColors get successColors =>
      extension<SuccessColors>() ?? SuccessColors.forBrightness(brightness);
}

/// I temi dell'app, chiaro e scuro, tra cui `MaterialApp` sceglie in base al
/// sistema.
///
/// I due temi partono dallo stesso colore, l'indaco, e ne ricavano i colori
/// di Material 3 ([ColorScheme.fromSeed]): le schermate usano solo i colori
/// del tema, mai colori scritti a mano, e così seguono il tema chiaro e quello
/// scuro senza fare niente. Il verde, che i colori ricavati dall'indaco non
/// hanno, è nell'estensione [SuccessColors]. Fa eccezione il cubo, i cui
/// colori sono quelli del cubo vero e non cambiano con il tema.
abstract final class AppTheme {
  /// Il colore da cui si ricavano i colori dei due temi.
  static const seedColor = Colors.indigo;

  /// Il tema chiaro.
  static ThemeData light() => _build(Brightness.light);

  /// Il tema scuro.
  static ThemeData dark() => _build(Brightness.dark);

  static ThemeData _build(Brightness brightness) {
    return ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: seedColor,
        brightness: brightness,
      ),
      extensions: [SuccessColors.forBrightness(brightness)],
    );
  }
}
