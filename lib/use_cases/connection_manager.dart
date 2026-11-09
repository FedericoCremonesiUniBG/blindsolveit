import 'dart:async';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/timed_move.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// Il caso d'uso della connessione al cubo: ricerca, connessione, verifica
/// dello stato proposto e comando "Cubo risolto".
///
/// Realizza il componente ConnectionManager del Sequence diagram "Connessione
/// allo smart cube". Si appoggia a [ICubeConnection] e non conosce Bluetooth
/// né driver. I presenter leggono [status] e [statusChanges] per sapere a che
/// punto è la connessione, e [cubeState] e [cubeStateChanges] per sapere dove
/// stanno i pezzi; lo stato del cubo vero e proprio resta in
/// [ICubeConnection].
///
/// Gli esiti delle operazioni passano da [status] e non da eccezioni, tranne
/// per [requestProposedState], che restituisce un valore.
class ConnectionManager {
  /// Crea il gestore e si mette in ascolto delle mosse e delle disconnessioni
  /// di [connection].
  ConnectionManager(this._connection) {
    _movesSubscription = _connection.moves.listen((_) => _discardProposal());
    _disconnectionsSubscription = _connection.disconnections.listen(
      (_) => _onDisconnection(),
    );
  }

  final ICubeConnection _connection;
  late final StreamSubscription<TimedMove> _movesSubscription;
  late final StreamSubscription<void> _disconnectionsSubscription;

  final StreamController<ConnectionStatus> _statusChanges =
      StreamController<ConnectionStatus>.broadcast();

  ConnectionStatus _status = const Disconnected();

  /// Lo stato che il cubo ha proposto e che l'utente non ha ancora confermato.
  CubeState? _proposedState;

  /// A che punto è la connessione adesso.
  ConnectionStatus get status => _status;

  /// Ogni cambiamento di [status]. Flusso broadcast.
  Stream<ConnectionStatus> get statusChanges => _statusChanges.stream;

  /// Ciò che l'app sa dello stato del cubo adesso: sconosciuto, oppure noto, e
  /// in questo caso le mosse del cubo lo tengono aggiornato.
  TrackedCubeState get cubeState => _connection.state;

  /// Ogni cambiamento di [cubeState]: una conferma dell'utente, una mossa, una
  /// disconnessione. Flusso broadcast.
  Stream<TrackedCubeState> get cubeStateChanges => _connection.stateChanges;

  /// Le mosse che il cubo comunica, ciascuna con il suo istante. Flusso
  /// broadcast. Il connettore aggiorna lo stato noto prima di comunicare una
  /// mossa: il cambiamento di [cubeStateChanges] arriva prima della mossa, e
  /// chi la riceve trova già in [cubeState] lo stato che la include.
  Stream<TimedMove> get moves => _connection.moves;

  /// Lo stato proposto dal cubo e in attesa di conferma, se c'è. Sparisce
  /// quando l'utente risponde, quando il cubo manda una mossa (lo stato
  /// mostrato non è più quello del cubo) e quando la connessione finisce.
  CubeState? get proposedState => _proposedState;

  /// Cerca i cubi nelle vicinanze. Ogni cubo compare una sola volta in ogni
  /// ricerca, anche se il Bluetooth lo segnala più volte. La ricerca dura
  /// finché c'è chi ascolta il flusso: va fermata prima di connettersi.
  Stream<FoundCube> findCubes() {
    final seen = <String>{};
    return _connection.findCubes().where((cube) => seen.add(cube.id));
  }

  /// Si connette a [cube]. Se c'è già una connessione in corso o attiva non fa
  /// niente: prima va chiusa con [disconnect].
  ///
  /// L'esito è in [status]: [Connected] se riesce, [ConnectionFailed] se la
  /// connessione non riesce. Un errore di altro tipo riporta a [Disconnected]
  /// e viene rilanciato.
  Future<void> connect(FoundCube cube) async {
    if (_status is Connecting || _status is Connected) {
      return;
    }
    _setStatus(Connecting(cube));
    try {
      await _connection.connect(cube);
      _setStatus(Connected(cube));
    } on CubeConnectionException catch (error) {
      _setStatus(ConnectionFailed(cube, error));
    } catch (_) {
      _setStatus(const Disconnected());
      rethrow;
    }
  }

  /// Chiude la connessione. Non fa niente se il cubo non è connesso.
  Future<void> disconnect() async {
    if (_status is! Connected) {
      return;
    }
    await _connection.disconnect();
    _onDisconnection();
  }

  /// Chiede al cubo il suo stato interno, da mostrare all'utente perché dica
  /// se coincide con il cubo che ha in mano. Lo ricorda in [proposedState].
  /// Non cambia lo stato noto del cubo: lo cambia [confirmProposedState].
  ///
  /// Lancia [CubeConnectionException] se il cubo non è connesso, se non
  /// risponde o se si disconnette durante l'attesa.
  Future<CubeState> requestProposedState() async {
    if (_status is! Connected) {
      throw const CubeConnectionException('Cubo non connesso');
    }
    _proposedState = null;
    final proposed = await _connection.requestProposedState();
    _proposedState = proposed;
    return proposed;
  }

  /// L'utente ha detto che lo stato proposto coincide con il cubo: da qui lo
  /// stato del cubo è noto e le mosse lo aggiornano.
  ///
  /// Restituisce falso, senza fare niente, se non c'è una proposta da
  /// confermare: non è mai stata richiesta o è sparita (vedi
  /// [proposedState]). In quel caso va richiesta di nuovo.
  bool confirmProposedState() {
    final proposed = _proposedState;
    if (proposed == null) {
      return false;
    }
    _proposedState = null;
    _connection.setKnownState(proposed);
    return true;
  }

  /// L'utente ha detto che il cubo è risolto, o ha toccato "Cubo risolto": lo
  /// stato del cubo diventa noto e risolto, subito, prima di qualsiasi
  /// attesa. Poi il cubo riceve il comando di portare a risolto anche il suo
  /// stato interno (Should), così alle connessioni successive lo stato
  /// proposto coincide con quello reale.
  ///
  /// Il reset è un di più: se non riesce (il cubo non risponde o si
  /// disconnette) lo stato noto resta risolto, nessun errore arriva a chi
  /// chiama e alla prossima connessione il cubo proporrà il vecchio stato,
  /// che l'utente dovrà correggere. Non fa niente se il cubo non è connesso,
  /// perché dopo una disconnessione lo stato resta sconosciuto.
  Future<void> confirmSolved() async {
    if (_status is! Connected) {
      return;
    }
    _discardProposal();
    _connection.setKnownState(CubeState.solved);
    try {
      await _connection.resetInternalState();
    } on CubeConnectionException {
      // Niente da fare: il cubo proporrà il vecchio stato alla prossima
      // connessione e l'utente lo correggerà.
    }
  }

  /// L'utente ha detto che lo stato proposto non coincide e che il cubo non è
  /// risolto: lo stato del cubo resta sconosciuto. Non fa niente se il cubo
  /// non è connesso.
  void setStateUnknown() {
    if (_status is! Connected) {
      return;
    }
    _discardProposal();
    _connection.setStateUnknown();
  }

  /// Chiede il livello della batteria (Could). La risposta arriva su
  /// [batteryLevels].
  Future<void> requestBattery() => _connection.requestBattery();

  /// I livelli di batteria ricevuti, in percentuale da 0 a 100. Flusso
  /// broadcast.
  Stream<int> get batteryLevels => _connection.batteryLevels;

  /// Smette di ascoltare la connessione e chiude il flusso di [statusChanges].
  /// Non chiude la connessione con il cubo: per quella c'è [disconnect].
  Future<void> dispose() async {
    await _movesSubscription.cancel();
    await _disconnectionsSubscription.cancel();
    await _statusChanges.close();
  }

  /// Cambia lo stato e lo comunica, ma solo se è diverso da quello attuale.
  /// Dopo [dispose] lo stato cambia ancora (una connessione già avviata può
  /// finire dopo), ma nessuno viene più avvisato.
  void _setStatus(ConnectionStatus newStatus) {
    if (newStatus == _status) {
      return;
    }
    _status = newStatus;
    if (!_statusChanges.isClosed) {
      _statusChanges.add(newStatus);
    }
  }

  void _discardProposal() {
    _proposedState = null;
  }

  /// Una disconnessione conta solo a cubo connesso. Durante la connessione
  /// decide l'esito di [connect]; negli altri stati non c'è niente da
  /// cambiare. La proposta sparisce in ogni caso.
  void _onDisconnection() {
    _discardProposal();
    if (_status is Connected) {
      _setStatus(const Disconnected());
    }
  }
}
