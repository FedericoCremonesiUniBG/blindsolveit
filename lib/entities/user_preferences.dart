import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';

/// Le preferenze che l'utente ha salvato sul telefono: il metodo, lo schema di
/// lettere e il modo in cui tiene il cubo.
///
/// Sono la sorgente da cui ogni tentativo prende la sua copia
/// (`AttemptPreferences`): si leggono quando l'app parte e si riscrivono
/// quando l'utente cambia una scelta. Le setup moves e gli algoritmi sono
/// un'altra categoria di dati (`SetupMovesData`), salvata a parte, perché
/// l'esportazione e l'importazione lavorano per categoria.
///
/// Come in `AttemptPreferences`, `Method` e `LetterScheme` non definiscono
/// `==`: due preferenze sono uguali solo se hanno lo stesso oggetto di metodo
/// e lo stesso oggetto di schema.
final class UserPreferences {
  const UserPreferences({
    required this.method,
    required this.scheme,
    required this.orientation,
  });

  /// Il metodo di risoluzione.
  final Method method;

  /// Lo schema di lettere.
  final LetterScheme scheme;

  /// Come l'utente tiene il cubo da memo ed esecuzione in poi.
  final Orientation orientation;

  @override
  bool operator ==(Object other) =>
      other is UserPreferences &&
      other.method == method &&
      other.scheme == scheme &&
      other.orientation == orientation;

  @override
  int get hashCode => Object.hash(method, scheme, orientation);

  @override
  String toString() =>
      'UserPreferences(${method.name}, ${scheme.name}, $orientation)';
}
