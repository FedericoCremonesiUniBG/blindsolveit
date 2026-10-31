import 'dart:async';

import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/interface_adapters/presenters/connection_view_state.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/interfaces/i_cube_connection.dart';

/// Il presenter della connessione al cubo: traduce ciò che fa il
/// [ConnectionManager] in ciò che la schermata deve mostrare, e le azioni
/// dell'utente in chiamate al [ConnectionManager].
///
/// Realizza il componente Presenters/ViewModels del Sequence diagram
/// "Connessione allo smart cube". È Dart puro: non conosce Flutter né Riverpod.
/// La schermata legge [state], si aggiorna a ogni valore di [changes] e chiama
/// i metodi pubblici.
///
/// Il presenter va creato quando il cubo non è ancora connesso: la verifica
/// dello stato parte a ogni nuova connessione, non per una già attiva.
class ConnectionPresenter {
  /// Crea il presenter e si mette in ascolto del [ConnectionManager].
  ConnectionPresenter(this._manager) {
    _status = _manager.status;
    _statusSubscription = _manager.statusChanges.listen(_onStatus);
    _cubeStateSubscription = _manager.cubeStateChanges.listen((_) => _emit());
    _batterySubscription = _manager.batteryLevels.listen(_onBatteryLevel);
  }

  final ConnectionManager _manager;
  late final StreamSubscription<ConnectionStatus> _statusSubscription;
  late final StreamSubscription<TrackedCubeState> _cubeStateSubscription;
  late final StreamSubscription<int> _batterySubscription;
  StreamSubscription<FoundCube>? _searchSubscription;

  final StreamController<ConnectionViewState> _changes =
      StreamController<ConnectionViewState>.broadcast();

  ConnectionStatus _status = const Disconnected();
  final List<FoundCube> _foundCubes = [];
  bool _searchFailed = false;
  StateCheckStep _step = StateCheckStep.none;
  FlatNet? _proposedNet;
  int? _batteryLevel;

  /// Numero della verifica dello stato in corso. Cambia a ogni richiesta e a
  /// ogni cambio della connessione: una risposta del cubo che arriva con un
  /// numero ormai superato è vecchia e si scarta.
  int _checkNumber = 0;

  /// Ciò che la schermata mostra adesso.
  ConnectionViewState get state => ConnectionViewState(
    status: _status,
    foundCubes: List.unmodifiable(_foundCubes),
    isSearching: _searchSubscription != null,
    searchFailed: _searchFailed,
    step: _step,
    proposedNet: _proposedNet,
    knownNet: _netOf(_manager.cubeState),
    batteryLevel: _batteryLevel,
  );

  /// Ogni nuovo [state]. Flusso broadcast.
  Stream<ConnectionViewState> get changes => _changes.stream;

  /// L'utente tocca "Connect": parte la ricerca e l'elenco dei cubi si svuota.
  /// Non fa niente se la ricerca è già avviata o se il cubo è connesso o in
  /// connessione.
  void startSearch() {
    final busy = _status is Connecting || _status is Connected;
    if (_searchSubscription != null || busy) {
      return;
    }
    _foundCubes.clear();
    _searchFailed = false;
    _searchSubscription = _manager.findCubes().listen(
      _onCubeFound,
      onError: _onSearchError,
    );
    _emit();
  }

  /// Ferma la ricerca. L'elenco dei cubi trovati resta.
  Future<void> stopSearch() async {
    final subscription = _searchSubscription;
    if (subscription == null) {
      return;
    }
    _searchSubscription = null;
    _emit();
    await subscription.cancel();
  }

  /// L'utente sceglie un cubo dell'elenco. La ricerca si ferma prima, poi
  /// parte la connessione. L'esito arriva in [state] come [Connected] o
  /// [ConnectionFailed]; a connessione riuscita parte la verifica dello stato.
  Future<void> connect(FoundCube cube) async {
    await stopSearch();
    await _manager.connect(cube);
  }

  /// L'utente chiude la connessione.
  Future<void> disconnect() => _manager.disconnect();

  /// L'utente risponde alla domanda "lo stato mostrato coincide con il cubo?".
  /// Non fa niente se la domanda non è in corso.
  ///
  /// Se coincide, lo stato diventa noto e la verifica finisce. Se nel frattempo
  /// il cubo si è mosso, la proposta non vale più e se ne chiede una nuova. Se
  /// non coincide, la domanda successiva è se il cubo è risolto.
  void answerStateMatches({required bool matches}) {
    if (_step != StateCheckStep.askingMatch) {
      return;
    }
    if (!matches) {
      _proposedNet = null;
      _step = StateCheckStep.askingSolved;
    } else if (_manager.confirmProposedState()) {
      _cancelCheck();
    } else {
      _beginStateRequest();
    }
    _emit();
  }

  /// L'utente risponde alla domanda "il cubo è risolto?". Non fa niente se la
  /// domanda non è in corso.
  ///
  /// Se è risolto, lo stato diventa noto e risolto (vedi [confirmSolved]);
  /// altrimenti resta sconosciuto. In entrambi i casi la verifica finisce.
  Future<void> answerCubeSolved({required bool solved}) async {
    if (_step != StateCheckStep.askingSolved) {
      return;
    }
    if (solved) {
      await confirmSolved();
      return;
    }
    _manager.setStateUnknown();
    _cancelCheck();
    _emit();
  }

  /// L'utente tocca "Cubo risolto", in qualsiasi momento a cubo connesso: lo
  /// stato diventa noto e risolto, e un'eventuale verifica in corso finisce.
  /// Non fa niente se il cubo non è connesso.
  ///
  /// La schermata si aggiorna subito. Il futuro restituito finisce quando il
  /// cubo ha ricevuto anche il comando di reset del suo stato interno, ma
  /// nessuno deve aspettarlo: il reset è un di più e un suo errore non
  /// cambia ciò che la schermata mostra.
  Future<void> confirmSolved() async {
    if (_status is! Connected) {
      return;
    }
    final reset = _manager.confirmSolved();
    _cancelCheck();
    _emit();
    await reset;
  }

  /// L'utente riprova a chiedere lo stato al cubo, dopo un errore. Non fa
  /// niente se l'ultima richiesta non è fallita.
  void retryStateRequest() {
    if (_step != StateCheckStep.failed) {
      return;
    }
    _beginStateRequest();
    _emit();
  }

  /// Smette di ascoltare il [ConnectionManager], ferma la ricerca e chiude il
  /// flusso di [changes]. Non chiude la connessione con il cubo: per quella c'è
  /// [disconnect].
  Future<void> dispose() async {
    _checkNumber++;
    await stopSearch();
    await _statusSubscription.cancel();
    await _cubeStateSubscription.cancel();
    await _batterySubscription.cancel();
    await _changes.close();
  }

  void _onStatus(ConnectionStatus status) {
    _status = status;
    if (status is Connected) {
      _beginStateRequest();
      unawaited(_askBattery());
    } else {
      _cancelCheck();
      _batteryLevel = null;
    }
    _emit();
  }

  void _onCubeFound(FoundCube cube) {
    _foundCubes.add(cube);
    _emit();
  }

  /// Il motivo dell'errore non serve: la schermata mostra sempre lo stesso
  /// avviso.
  void _onSearchError(Object _) {
    _searchFailed = true;
    unawaited(stopSearch());
  }

  void _onBatteryLevel(int level) {
    _batteryLevel = level;
    _emit();
  }

  /// Chiede la batteria al cubo. È un dato facoltativo: se la richiesta
  /// fallisce, la schermata non mostra niente.
  Future<void> _askBattery() async {
    try {
      await _manager.requestBattery();
    } on CubeConnectionException {
      // Niente da fare: il livello della batteria non comparirà.
    }
  }

  /// Annulla la verifica in corso e toglie la domanda dallo schermo.
  void _cancelCheck() {
    _checkNumber++;
    _step = StateCheckStep.none;
    _proposedNet = null;
  }

  /// Fa partire la richiesta dello stato al cubo. Chi la chiama deve poi
  /// comunicare il cambiamento con [_emit].
  void _beginStateRequest() {
    _cancelCheck();
    _step = StateCheckStep.requesting;
    unawaited(_askProposedState(_checkNumber));
  }

  Future<void> _askProposedState(int number) async {
    try {
      final proposed = await _manager.requestProposedState();
      if (number != _checkNumber) {
        return;
      }
      _proposedNet = FlatNet.fromState(proposed);
      _step = StateCheckStep.askingMatch;
    } on CubeConnectionException {
      if (number != _checkNumber) {
        return;
      }
      _step = StateCheckStep.failed;
    }
    _emit();
  }

  void _emit() {
    if (!_changes.isClosed) {
      _changes.add(state);
    }
  }

  static FlatNet? _netOf(TrackedCubeState tracked) => switch (tracked) {
    KnownCubeState(state: final known) => FlatNet.fromState(known),
    UnknownCubeState() => null,
  };
}
