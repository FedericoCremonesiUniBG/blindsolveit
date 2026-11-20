import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/method.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_data.dart';

/// Le preferenze con cui si svolge un tentativo: il metodo, lo schema di
/// lettere, il modo in cui l'utente tiene il cubo, e le setup moves e gli
/// algoritmi che usa.
///
/// Si leggono una volta sola, quando il tentativo parte, e non cambiano fino
/// alla fine: la revisione della solve usa sempre le preferenze del momento in
/// cui è stata fatta, anche se l'utente le cambia dopo. Le setup moves e gli
/// algoritmi ([setupMoves]) fanno parte della copia dalla F8; i tentativi
/// salvati prima non li hanno ([setupMoves] è null) e contano come fatti con
/// i dati di default di Old Pochmann. Il formato con cui la copia si salva nel
/// database è in `AttemptCodec` e in `SetupMovesCodec`.
///
/// Il confronto con `==` guarda i quattro valori. `Method` e `LetterScheme`
/// non definiscono `==`: due preferenze sono uguali solo se hanno lo stesso
/// oggetto di metodo e lo stesso oggetto di schema. Il valore null di
/// [setupMoves] non è uguale ai dati di default: sono due modi diversi di
/// dire la stessa cosa, e chi legge la copia deve trattarli allo stesso modo.
final class AttemptPreferences {
  const AttemptPreferences({
    required this.method,
    required this.scheme,
    required this.orientation,
    this.setupMoves,
  });

  /// Il metodo di risoluzione.
  final Method method;

  /// Lo schema di lettere.
  final LetterScheme scheme;

  /// Come l'utente tiene il cubo da memo ed esecuzione in poi. Lo scramble si
  /// esegue sempre con il bianco in alto e il verde davanti, qualunque sia
  /// questo valore.
  final Orientation orientation;

  /// Le setup moves e gli algoritmi che l'utente usava, o null per i dati di
  /// default (i tentativi salvati prima della F8).
  final SetupMovesData? setupMoves;

  @override
  bool operator ==(Object other) =>
      other is AttemptPreferences &&
      other.method == method &&
      other.scheme == scheme &&
      other.orientation == orientation &&
      other.setupMoves == setupMoves;

  @override
  int get hashCode => Object.hash(method, scheme, orientation, setupMoves);

  @override
  String toString() =>
      'AttemptPreferences(${method.name}, ${scheme.name}, $orientation)';
}
