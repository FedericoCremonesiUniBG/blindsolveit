import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// A che punto è la connessione al cubo, come la vedono le schermate.
///
/// Non va confusa con lo stato del cubo (`TrackedCubeState`): questo dice se
/// l'app è collegata al cubo, quello dice in che posizione sono i pezzi.
sealed class ConnectionStatus {
  const ConnectionStatus();
}

/// Nessuna connessione: è lo stato iniziale, e torna tale dopo una
/// disconnessione voluta dall'app o causata dal cubo.
final class Disconnected extends ConnectionStatus {
  const Disconnected();

  @override
  bool operator ==(Object other) => other is Disconnected;

  @override
  int get hashCode => runtimeType.hashCode;

  @override
  String toString() => 'Disconnected()';
}

/// La connessione a [cube] è in corso.
final class Connecting extends ConnectionStatus {
  const Connecting(this.cube);

  final FoundCube cube;

  @override
  bool operator ==(Object other) => other is Connecting && other.cube == cube;

  @override
  int get hashCode => Object.hash(runtimeType, cube);

  @override
  String toString() => 'Connecting($cube)';
}

/// L'app è connessa a [cube].
final class Connected extends ConnectionStatus {
  const Connected(this.cube);

  final FoundCube cube;

  @override
  bool operator ==(Object other) => other is Connected && other.cube == cube;

  @override
  int get hashCode => Object.hash(runtimeType, cube);

  @override
  String toString() => 'Connected($cube)';
}

/// La connessione a [cube] non è riuscita, per il motivo descritto da [error].
///
/// Le cause possibili sono quelle di `CubeConnectionException`: cubo spento o
/// lontano, già connesso a un altro dispositivo, scambio delle chiavi fallito.
/// Il testo con i consigli per l'utente sta nell'interfaccia, non qui.
final class ConnectionFailed extends ConnectionStatus {
  const ConnectionFailed(this.cube, this.error);

  final FoundCube cube;
  final CubeConnectionException error;

  @override
  bool operator ==(Object other) =>
      other is ConnectionFailed && other.cube == cube && other.error == error;

  @override
  int get hashCode => Object.hash(cube, error);

  @override
  String toString() => 'ConnectionFailed($cube, ${error.message})';
}
