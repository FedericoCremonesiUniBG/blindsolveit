import 'dart:async';

import 'package:blindsolveit/interface_adapters/presenters/setup_moves_exercise_view_state.dart';
import 'package:blindsolveit/use_cases/setup_moves_exercise.dart';

/// Il presenter dell'esercizio sulle setup moves e sugli algoritmi.
///
/// Sta tra la schermata e il [SetupMovesExercise]: traduce la domanda e le
/// mosse eseguite sul cubo in un [SetupMovesExerciseViewState] (senza le mosse
/// in uso finché la domanda è aperta) e inoltra i comandi dell'utente:
/// controllare, ricominciare, mostrare le mosse, passare alla domanda
/// seguente. Le regole del confronto sono dell'esercizio.
///
/// **Cambiamenti.** Ogni cambiamento dell'esercizio (una mossa del cubo, un
/// esito, una nuova domanda, la connessione) dà un nuovo stato su [changes].
final class SetupMovesExercisePresenter {
  /// Crea il presenter sopra [_exercise] e si mette in ascolto dei suoi
  /// cambiamenti.
  SetupMovesExercisePresenter(this._exercise) {
    _subscription = _exercise.changes.listen((_) => _emit());
  }

  final SetupMovesExercise _exercise;
  late final StreamSubscription<void> _subscription;
  final StreamController<SetupMovesExerciseViewState> _changes =
      StreamController<SetupMovesExerciseViewState>.broadcast();

  /// Ciò che la schermata mostra adesso.
  SetupMovesExerciseViewState get state {
    final question = _exercise.question;
    return SetupMovesExerciseViewState(
      entry: question?.entry,
      outcome: _exercise.outcome,
      expected: _exercise.isAnswered && question != null
          ? question.notations
          : const [],
      performed: _exercise.performedText,
      performedCount: _exercise.performedCount,
      orientation: _exercise.orientation,
      cubeConnected: _exercise.isConnected,
      correct: _exercise.correct,
      answered: _exercise.answered,
    );
  }

  /// Ogni nuovo stato. Flusso broadcast.
  Stream<SetupMovesExerciseViewState> get changes => _changes.stream;

  /// L'utente chiede di controllare le mosse eseguite. Dà l'esito, o null se
  /// non c'è niente da controllare.
  ExerciseOutcome? check() => _exercise.check();

  /// L'utente toglie le mosse eseguite per rifarle, senza chiudere la domanda.
  void retry() => _exercise.retry();

  /// L'utente chiede di vedere le mosse in uso senza controllare.
  void reveal() => _exercise.reveal();

  /// Passa alla domanda seguente, se la corrente ha avuto una risposta.
  void next() => _exercise.next();

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(state);
    }
  }

  /// Smette di ascoltare l'esercizio e chiude [changes]. Non tocca
  /// l'esercizio, che ha un altro proprietario.
  Future<void> dispose() async {
    await _subscription.cancel();
    await _changes.close();
  }
}
