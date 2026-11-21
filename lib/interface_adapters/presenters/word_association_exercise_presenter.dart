import 'dart:async';

import 'package:blindsolveit/interface_adapters/presenters/word_association_exercise_view_state.dart';
import 'package:blindsolveit/use_cases/word_association_exercise.dart';

/// Il presenter dell'esercizio sulle associazioni tra coppie di lettere e
/// parole.
///
/// Sta tra la schermata e il [WordAssociationExercise]: traduce la domanda in
/// un [WordAssociationExerciseViewState] e inoltra i comandi dell'utente:
/// mostrare la risposta e valutarsi giusto o sbagliato. Le regole sono
/// dell'esercizio. Dà un nuovo stato su [changes] solo quando un comando ha
/// cambiato qualcosa.
final class WordAssociationExercisePresenter {
  /// Crea il presenter sopra [_exercise].
  WordAssociationExercisePresenter(this._exercise);

  final WordAssociationExercise _exercise;
  final StreamController<WordAssociationExerciseViewState> _changes =
      StreamController<WordAssociationExerciseViewState>.broadcast();

  /// Ciò che la schermata mostra adesso.
  WordAssociationExerciseViewState get state {
    return WordAssociationExerciseViewState(
      direction: _exercise.direction,
      question: _exercise.question,
      isRevealed: _exercise.isRevealed,
      correct: _exercise.correct,
      answered: _exercise.answered,
    );
  }

  /// Ogni nuovo stato. Flusso broadcast.
  Stream<WordAssociationExerciseViewState> get changes => _changes.stream;

  /// L'utente chiede di vedere la risposta.
  void reveal() => _emitIf(_exercise.reveal());

  /// L'utente si valuta giusto: la risposta conta e arriva la domanda
  /// seguente.
  void markRight() => _emitIf(_exercise.markRight());

  /// L'utente si valuta sbagliato: la risposta conta come sbagliata e arriva
  /// la domanda seguente.
  void markWrong() => _emitIf(_exercise.markWrong());

  void _emitIf(bool changed) {
    if (changed && !_changes.isClosed) {
      _changes.add(state);
    }
  }

  /// Chiude [changes]. L'esercizio non ha niente da chiudere.
  Future<void> dispose() => _changes.close();
}
