import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

/// Il colore del centro della [face] di un cubo con i colori standard, in
/// minuscolo: è il modo in cui l'utente riconosce una faccia.
String faceColorName(Face face) => switch (face) {
  Face.up => AppStrings.colorWhite,
  Face.down => AppStrings.colorYellow,
  Face.front => AppStrings.colorGreen,
  Face.back => AppStrings.colorBlue,
  Face.right => AppStrings.colorRed,
  Face.left => AppStrings.colorOrange,
};

/// Il colore della [face] con l'iniziale maiuscola, per i titoli e le voci
/// delle rotelle.
String faceColorTitle(Face face) {
  final name = faceColorName(face);
  return '${name[0].toUpperCase()}${name.substring(1)}';
}

/// Il nome di [orientation] per l'utente, dai colori dei centri: per esempio
/// "Bianco in alto, verde davanti" per lo standard.
String orientationLabel(Orientation orientation) =>
    AppStrings.orientationOption(
      faceColorTitle(orientation.top),
      faceColorName(orientation.front),
    );
