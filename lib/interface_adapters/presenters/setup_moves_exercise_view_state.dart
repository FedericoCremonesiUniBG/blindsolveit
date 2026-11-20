import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

/// Ciò che la schermata dell'esercizio mostra in un dato momento.
final class SetupMovesExerciseViewState {
  /// Crea lo stato.
  const SetupMovesExerciseViewState({
    required this.entry,
    required this.outcome,
    required this.expected,
    required this.performed,
    required this.performedCount,
    required this.orientation,
    required this.cubeConnected,
    required this.correct,
    required this.answered,
  });

  /// La voce di cui si chiedono le mosse (per un gruppo di varianti, la
  /// prima), o null se nessuna voce ha mosse da chiedere.
  final SetupMovesEntry? entry;

  /// L'esito della risposta, o null finché la domanda è aperta.
  final ExerciseOutcome? outcome;

  /// Le mosse in uso accettate, una per riga, in notazione: solo dopo la
  /// risposta, prima è vuota per non svelarle. Più righe se la voce ha delle
  /// alternative.
  final List<String> expected;

  /// Le mosse che l'utente ha eseguito sul cubo, in notazione, con i nomi che
  /// vede lui. Vuota se non ne ha eseguite.
  final String performed;

  /// Quante mosse ha [performed].
  final int performedCount;

  /// Come l'utente tiene il cubo: lo dice la schermata, perché le mosse in uso
  /// valgono per quella presa.
  final Orientation orientation;

  /// Vero se il cubo è connesso, cioè se le mosse possono arrivare.
  final bool cubeConnected;

  /// Le risposte giuste della sessione.
  final int correct;

  /// Le domande chiuse nella sessione.
  final int answered;

  /// Vero se la domanda in corso ha avuto una risposta.
  bool get isAnswered => outcome != null;
}
