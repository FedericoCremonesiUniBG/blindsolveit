import 'package:blindsolveit/entities/cube_state.dart';

/// Ciò che l'app sa dello stato del cubo fisico: niente, oppure lo stato.
///
/// Subito dopo la connessione e dopo ogni disconnessione lo stato è
/// sconosciuto. Diventa noto quando l'utente conferma lo stato proposto dal
/// cubo o dice che il cubo è risolto; da lì le mosse del cubo lo aggiornano.
///
/// "Risolto" non è un caso a parte: è uno stato noto per cui [isSolved] è
/// vero. Anche lo stato proposto dal cubo, in attesa di conferma, non è
/// ancora uno stato noto: lo tiene chi chiede la conferma all'utente.
sealed class TrackedCubeState {
  const TrackedCubeState();

  /// Vero se lo stato è noto ed è quello del cubo risolto.
  bool get isSolved;
}

/// L'app non sa in che stato sia il cubo.
final class UnknownCubeState extends TrackedCubeState {
  const UnknownCubeState();

  @override
  bool get isSolved => false;

  @override
  bool operator ==(Object other) => other is UnknownCubeState;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'UnknownCubeState()';
}

/// L'app conosce lo stato del cubo, risolto o no.
final class KnownCubeState extends TrackedCubeState {
  const KnownCubeState(this.state);

  /// Lo stato del cubo, nella forma del cubo (senza orientamento dell'utente).
  final CubeState state;

  @override
  bool get isSolved => state.isSolved;

  @override
  bool operator ==(Object other) =>
      other is KnownCubeState && other.state == state;

  @override
  int get hashCode => state.hashCode;

  @override
  String toString() => 'KnownCubeState($state)';
}
