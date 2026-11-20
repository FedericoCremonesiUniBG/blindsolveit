import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/setup_moves_entry.dart';
import 'package:blindsolveit/use_cases/exercise_question.dart';
import 'package:blindsolveit/use_cases/exercise_report.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

/// Ciò che la schermata dell'esercizio mostra in un dato momento.
final class SetupMovesExerciseViewState {
  /// Crea lo stato.
  const SetupMovesExerciseViewState({
    required this.category,
    required this.entry,
    required this.outcome,
    required this.report,
    required this.performed,
    required this.performedCount,
    required this.orientation,
    required this.cubeConnected,
    required this.correct,
    required this.answered,
  });

  /// L'ambito dell'esercizio: spigoli, angoli o soli algoritmi.
  final ExerciseCategory category;

  /// La voce chiesta (la lettera, l'algoritmo o la parità), o null se
  /// l'ambito non ha niente da chiedere.
  final SetupMovesEntry? entry;

  /// L'esito della risposta, o null finché la domanda è aperta.
  final ExerciseOutcome? outcome;

  /// Il resoconto, con le mosse eseguite e quelle salvate a confronto: solo
  /// dopo la risposta, prima è null per non svelare le mosse.
  final ExerciseReport? report;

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

  /// Le risposte giuste dell'esercizio.
  final int correct;

  /// Le domande chiuse nell'esercizio.
  final int answered;

  /// Vero se la domanda in corso ha avuto una risposta.
  bool get isAnswered => outcome != null;
}
