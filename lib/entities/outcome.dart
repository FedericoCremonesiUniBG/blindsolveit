import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';

/// L'esito di un tentativo, deciso dallo stato del cubo quando l'utente tocca
/// lo schermo per fermare il cronometro.
enum Outcome {
  /// Il cubo è risolto.
  success,

  /// Il cubo è a una sola mossa di faccia dal risolto (U, U' o U2 e analoghi
  /// per le altre facce, 18 casi): il tempo si mostra con 2 secondi in più.
  plusTwo,

  /// Tutti gli altri casi, mosse dello strato centrale comprese.
  dnf;

  /// L'esito di un tentativo che finisce con il cubo in [state].
  static Outcome fromState(CubeState state) {
    if (state.isSolved) {
      return success;
    }
    return _oneFaceMoveAway.contains(state) ? plusTwo : dnf;
  }

  /// Gli stati a una mossa di faccia dal risolto: 6 facce per 3 giri.
  static final _oneFaceMoveAway = {
    for (final face in Face.values)
      for (final turn in Turn.values) CubeState.solved.apply(Move(face, turn)),
  };
}
