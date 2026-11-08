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

/// I temi dell'app, chiaro e scuro, tra cui `MaterialApp` sceglie in base al
/// sistema.
///
/// I due temi partono dallo stesso colore, l'indaco, e ne ricavano i colori
/// di Material 3 ([ColorScheme.fromSeed]): le schermate usano solo i colori
/// del tema, mai colori scritti a mano, e così seguono il tema chiaro e quello
/// scuro senza fare niente. Fa eccezione il cubo, i cui colori sono quelli
/// del cubo vero e non cambiano con il tema.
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
    );
  }
}
