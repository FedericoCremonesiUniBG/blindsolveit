import 'package:blindsolveit/use_cases/word_association_exercise.dart';

/// Ciò che la schermata dell'esercizio sulle associazioni mostra in un dato
/// momento.
final class WordAssociationExerciseViewState {
  /// Crea lo stato.
  const WordAssociationExerciseViewState({
    required this.direction,
    required this.question,
    required this.isRevealed,
    required this.correct,
    required this.answered,
  });

  /// Il verso dell'esercizio.
  final AssociationDirection direction;

  /// La domanda in corso, o null se non c'è nessuna associazione compilata da
  /// chiedere.
  final AssociationQuestion? question;

  /// Vero se la risposta della domanda è mostrata: solo allora l'utente può
  /// valutarsi.
  final bool isRevealed;

  /// Le risposte giuste dell'esercizio.
  final int correct;

  /// Le domande chiuse nell'esercizio.
  final int answered;
}
