import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';

/// Le preferenze con cui si svolge un tentativo: il metodo, lo schema di
/// lettere e il modo in cui l'utente tiene il cubo.
///
/// Si leggono una volta sola, quando il tentativo parte, e non cambiano fino
/// alla fine: la revisione della solve usa sempre le preferenze del momento in
/// cui è stata fatta, anche se l'utente le cambia dopo. Le setup moves e gli
/// algoritmi attivi non fanno ancora parte della copia: finché l'utente non
/// può cambiarli (F8) sono quelli di `SetupMovesManager`, uguali per ogni
/// tentativo, e F8 li aggiunge alla copia. Il formato con cui la copia si
/// salva nel database è in `AttemptCodec`.
///
/// Il confronto con `==` guarda i tre valori. `Method` e `LetterScheme` non
/// definiscono `==`: due preferenze sono uguali solo se hanno lo stesso
/// oggetto di metodo e lo stesso oggetto di schema.
final class AttemptPreferences {
  const AttemptPreferences({
    required this.method,
    required this.scheme,
    required this.orientation,
  });

  /// Il metodo di risoluzione.
  final Method method;

  /// Lo schema di lettere.
  final LetterScheme scheme;

  /// Come l'utente tiene il cubo da memo ed esecuzione in poi. Lo scramble si
  /// esegue sempre con il bianco in alto e il verde davanti, qualunque sia
  /// questo valore.
  final Orientation orientation;

  @override
  bool operator ==(Object other) =>
      other is AttemptPreferences &&
      other.method == method &&
      other.scheme == scheme &&
      other.orientation == orientation;

  @override
  int get hashCode => Object.hash(method, scheme, orientation);

  @override
  String toString() =>
      'AttemptPreferences(${method.name}, ${scheme.name}, $orientation)';
}
