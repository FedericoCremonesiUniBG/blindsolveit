import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/frameworks_drivers/ui/app_strings.dart';

/// Il colore del centro della [face] di un cubo con i colori standard: è il
/// modo in cui l'utente riconosce una faccia.
String _colorOf(Face face) => switch (face) {
  Face.up => AppStrings.colorWhite,
  Face.down => AppStrings.colorYellow,
  Face.front => AppStrings.colorGreen,
  Face.back => AppStrings.colorBlue,
  Face.right => AppStrings.colorRed,
  Face.left => AppStrings.colorOrange,
};

/// Il nome di [orientation] per l'utente, dai colori dei centri: per esempio
/// "Bianco in alto, verde davanti" per lo standard.
String orientationLabel(Orientation orientation) {
  final top = _colorOf(orientation.top);
  return AppStrings.orientationOption(
    '${top[0].toUpperCase()}${top.substring(1)}',
    _colorOf(orientation.front),
  );
}

/// Le 24 orientazioni da proporre, in un ordine stabile: prima lo standard,
/// poi le altre in ordine alfabetico del nome.
final List<Orientation> orientationChoices = () {
  final others = [
    for (final orientation in Orientation.all)
      if (orientation != Orientation.standard) orientation,
  ]..sort((a, b) => orientationLabel(a).compareTo(orientationLabel(b)));
  return List<Orientation>.unmodifiable([Orientation.standard, ...others]);
}();
