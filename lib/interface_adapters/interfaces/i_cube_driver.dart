import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// Un evento mandato dal cubo, già decodificato e nei tipi del dominio.
sealed class CubeDriverEvent {
  const CubeDriverEvent();
}

/// Una mossa di faccia.
final class MoveReceived extends CubeDriverEvent {
  const MoveReceived({
    required this.serial,
    required this.move,
    required this.cubeTimestamp,
  });

  /// Numero progressivo della mossa, da 0 a 255; dopo 255 riparte da 0. Serve
  /// a riconoscere le mosse perse.
  final int serial;

  /// La mossa nella forma del cubo: un quarto di giro, orario o antiorario.
  final Move move;

  /// Istante della mossa sull'orologio interno del cubo, in millisecondi.
  /// Quell'orologio non coincide con quello del telefono.
  final int cubeTimestamp;
}

/// Lo stato interno del cubo. Il cubo lo manda da solo e più volte, oltre che
/// su richiesta.
final class StateReceived extends CubeDriverEvent {
  const StateReceived({required this.serial, required this.state});

  /// Numero progressivo dell'ultima mossa già contata nello stato.
  final int serial;

  /// Lo stato, nella forma del cubo.
  final CubeState state;
}

/// Il livello di carica della batteria.
final class BatteryReceived extends CubeDriverEvent {
  const BatteryReceived({required this.level});

  /// Percentuale da 0 a 100.
  final int level;
}

/// Una mossa della cronologia del cubo, con il suo numero di serie.
final class HistoryMove {
  const HistoryMove({required this.serial, required this.move});

  /// Numero progressivo della mossa, da 0 a 255; dopo 255 riparte da 0.
  final int serial;

  /// La mossa nella forma del cubo: un quarto di giro, orario o antiorario.
  final Move move;

  @override
  bool operator ==(Object other) =>
      other is HistoryMove && other.serial == serial && other.move == move;

  @override
  int get hashCode => Object.hash(serial, move);

  @override
  String toString() => 'HistoryMove($serial, $move)';
}

/// Le ultime mosse del cubo, in risposta a [ICubeDriver.requestMoveHistory].
final class MoveHistoryReceived extends CubeDriverEvent {
  const MoveHistoryReceived(this.moves);

  /// Le mosse con il loro numero di serie, in un ordine qualsiasi. Possono
  /// essere più o meno di quelle chieste, ma ogni numero di serie è giusto.
  final List<HistoryMove> moves;
}

/// La connessione è finita, per iniziativa del cubo o dell'app.
final class DisconnectionDetected extends CubeDriverEvent {
  const DisconnectionDetected();
}

/// Il cubo visto dallo strato degli adattatori: Bluetooth, cifratura e formato
/// dei messaggi di una marca di cubi restano dentro l'implementazione.
///
/// La realizza il driver GAN (i4); nei test la sostituisce un driver finto.
/// SmartCubeConnector lo usa per realizzare ICubeConnection.
abstract interface class ICubeDriver {
  /// Cerca i cubi supportati. Il flusso emette ogni cubo trovato; la ricerca
  /// parte quando qualcuno si mette in ascolto e si ferma quando smette.
  Stream<FoundCube> scan();

  /// Si connette a [cube], compreso lo scambio delle chiavi. Lancia
  /// [CubeConnectionException] se la connessione non riesce.
  Future<void> connect(FoundCube cube);

  /// Chiude la connessione. Se era aperta, [events] emette
  /// [DisconnectionDetected].
  Future<void> disconnect();

  /// Gli eventi del cubo, nell'ordine in cui arrivano. È un flusso broadcast
  /// valido per tutta la vita del driver e non solo a cubo connesso, così
  /// chi lo ascolta non perde gli eventi subito dopo la connessione.
  Stream<CubeDriverEvent> get events;

  /// Chiede lo stato del cubo. La risposta arriva su [events] come
  /// [StateReceived].
  Future<void> requestState();

  /// Chiede il livello della batteria. La risposta arriva su [events] come
  /// [BatteryReceived].
  Future<void> requestBattery();

  /// Chiede le [count] mosse che finiscono con quella di numero di serie
  /// [newestSerial] (da 0 a 255), cioè le ultime [count] se [newestSerial] è
  /// la più recente. La risposta arriva su [events] come [MoveHistoryReceived].
  /// [count] va da 1 a 16. Lancia [CubeConnectionException] se la richiesta
  /// non può essere inviata.
  Future<void> requestMoveHistory({
    required int newestSerial,
    required int count,
  });

  /// Riporta a risolto lo stato interno del cubo. Il cubo risponde mandando
  /// il nuovo stato.
  Future<void> resetState();
}
