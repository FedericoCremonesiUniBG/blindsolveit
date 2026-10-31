import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';

/// Un cubo trovato dalla scansione.
final class FoundCube {
  const FoundCube({required this.id, required this.name});

  /// L'identificativo con cui il driver riconosce il dispositivo. Il resto
  /// dell'app lo passa a `connect` senza interpretarlo e non lo mostra.
  final String id;

  /// Il nome Bluetooth del cubo, da mostrare nell'elenco.
  final String name;

  @override
  bool operator ==(Object other) =>
      other is FoundCube && other.id == id && other.name == name;

  @override
  int get hashCode => Object.hash(id, name);

  /// Solo il nome: l'identificativo non deve finire nei log.
  @override
  String toString() => 'FoundCube($name)';
}

/// La connessione al cubo non è riuscita: cubo spento o lontano, già connesso
/// a un altro dispositivo, scambio delle chiavi fallito.
final class CubeConnectionException implements Exception {
  const CubeConnectionException(this.message, {this.cause});

  /// Descrizione tecnica, per i log. I testi per l'utente stanno in AppStrings.
  final String message;

  /// L'errore originale del livello sottostante, se c'è.
  final Object? cause;

  @override
  String toString() => 'CubeConnectionException: $message';
}

/// Il cubo visto dai casi d'uso: ricerca, connessione, mosse e stato noto.
///
/// Le operazioni sono quelle del Sequence diagram "Connessione allo smart
/// cube". La realizza SmartCubeConnector, che si appoggia a un ICubeDriver.
/// Per tutta la durata della connessione il cubo manda le sue mosse, anche
/// fuori dai tentativi, e lo stato noto resta aggiornato.
abstract interface class ICubeConnection {
  /// Cerca i cubi nelle vicinanze. Il flusso emette ogni cubo trovato; la
  /// ricerca dura finché c'è chi ascolta e si ferma quando l'ascolto finisce.
  Stream<FoundCube> findCubes();

  /// Si connette a [cube]. A connessione riuscita lo stato noto è sconosciuto.
  /// Lancia [CubeConnectionException] se la connessione non riesce.
  Future<void> connect(FoundCube cube);

  /// Chiude la connessione. Come per una disconnessione voluta dal cubo, lo
  /// stato noto torna sconosciuto e [disconnections] emette un evento.
  Future<void> disconnect();

  /// Chiede al cubo il suo stato interno, da proporre all'utente perché dica
  /// se coincide con il cubo reale. Non cambia lo stato noto: lo cambia
  /// [setKnownState], quando l'utente conferma.
  Future<CubeState> requestProposedState();

  /// Lo stato noto adesso.
  TrackedCubeState get state;

  /// Ogni cambiamento dello stato noto: una conferma dell'utente, una mossa,
  /// una disconnessione. Flusso broadcast.
  Stream<TrackedCubeState> get stateChanges;

  /// Imposta lo stato noto, quando l'utente conferma lo stato proposto o dice
  /// che il cubo è risolto ([CubeState.solved]). Da qui le mosse del cubo lo
  /// aggiornano.
  void setKnownState(CubeState state);

  /// Riporta lo stato noto a sconosciuto, quando l'utente dice che lo stato
  /// proposto non coincide e che il cubo non è risolto.
  void setStateUnknown();

  /// Porta a risolto lo stato interno del cubo (Should), da chiamare quando
  /// l'utente conferma che il cubo è risolto, dopo [setKnownState]: alle
  /// connessioni successive lo stato proposto coincide con quello reale. Non
  /// cambia lo stato noto. Lancia [CubeConnectionException] se il comando non
  /// può essere inviato.
  Future<void> resetInternalState();

  /// Le mosse del cubo con il loro istante, finché il cubo è connesso. Le mosse
  /// perse per strada si recuperano e arrivano in ordine, con un istante
  /// stimato; se non si recuperano, lo stato noto torna sconosciuto. Flusso
  /// broadcast.
  Stream<TimedMove> get moves;

  /// Chiede il livello della batteria (Could). La risposta arriva su
  /// [batteryLevels].
  Future<void> requestBattery();

  /// I livelli di batteria ricevuti, in percentuale da 0 a 100. Flusso
  /// broadcast.
  Stream<int> get batteryLevels;

  /// Un evento ogni volta che la connessione finisce, per iniziativa del cubo
  /// o dell'app. Flusso broadcast.
  Stream<void> get disconnections;
}
