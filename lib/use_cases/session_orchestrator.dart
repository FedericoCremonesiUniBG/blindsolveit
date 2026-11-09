import 'dart:async';

import 'package:blindsolveit/entities/attempt_preferences.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';
import 'package:blindsolveit/use_cases/method_config_service.dart';
import 'package:blindsolveit/use_cases/session_phase.dart';

/// Conduce un tentativo cronometrato, fase dopo fase.
///
/// Realizza il componente SessionOrchestrator del Sequence diagram "Tentativo
/// cronometrato". Per ora copre l'avvio: [startAttempt] è `avviaTentativo()`,
/// [confirmSolved] è `confermaRisolto()` e il controllo dello stato del cubo
/// a ogni cambiamento è `cuboRisolto()`. Lo scramble guidato, il cronometro,
/// la fine, la valutazione e il salvataggio si aggiungono con le card
/// seguenti.
///
/// **Avvio.** Un tentativo parte sempre da cubo risolto. [startAttempt] guarda
/// lo stato noto del cubo:
/// - sconosciuto: la fase è [SessionPhase.needsSolvedConfirmation] e l'utente,
///   risolto il cubo, tocca "Cubo risolto" ([confirmSolved]);
/// - noto ma non risolto: la fase è [SessionPhase.needsSolvedCube] e l'app si
///   accorge da sola quando le mosse dell'utente lo risolvono (l'utente può
///   anche toccare "Cubo risolto", se è l'app a sbagliarsi);
/// - risolto: si passa subito a [SessionPhase.scramble].
///
/// Durante l'attesa l'app segue lo stato del cubo: se cambia (per esempio
/// torna sconosciuto) la fase cambia di conseguenza.
///
/// **Preferenze.** Quando il cubo è risolto il SessionOrchestrator legge il
/// metodo e lo schema da [MethodConfigService] e l'orientazione dalla funzione
/// `readOrientation`, e le tiene in [preferences] fino alla fine del
/// tentativo. Senza `readOrientation` vale l'orientazione standard: la
/// scelta dell'utente arriva con la card #68. Le setup moves e gli algoritmi
/// si aggiungono alla copia con la card #64.
///
/// **Disconnessione.** Se il cubo non è più connesso il tentativo si annulla,
/// in qualunque fase. L'avviso all'utente e le altre cause di interruzione
/// (uscita dalla schermata, app in background) sono della card #62. Alla
/// disconnessione lo stato noto torna sconosciuto un istante prima che la
/// connessione risulti chiusa, quindi in attesa può comparire per un attimo
/// [SessionPhase.needsSolvedConfirmation] prima di [SessionPhase.idle].
///
/// **Quello che non fa.** Non confronta lo stato noto con quello che il cubo
/// manda da solo (la "verifica continua" del piano): se il reset dello stato
/// interno non è riuscito dopo "Cubo risolto", il cubo continua a mandare uno
/// stato diverso da quello vero e ogni avvio verrebbe rifiutato a torto.
/// Durante lo scramble ignora i cambiamenti dello stato del cubo, che sono le
/// mosse dello scramble: come trattare uno stato che torna sconosciuto in quel
/// momento si decide nella card #62.
class SessionOrchestrator {
  /// Crea l'orchestratore e si mette in ascolto dello stato del cubo e della
  /// connessione di [_manager]. Il tentativo non parte finché non si chiama
  /// [startAttempt].
  SessionOrchestrator(
    this._manager,
    this._methodConfig, {
    Orientation Function()? readOrientation,
  }) : _readOrientation = readOrientation ?? _standardOrientation {
    _stateSubscription = _manager.cubeStateChanges.listen((_) => _onChange());
    _statusSubscription = _manager.statusChanges.listen((_) => _onChange());
  }

  final ConnectionManager _manager;
  final MethodConfigService _methodConfig;
  final Orientation Function() _readOrientation;

  late final StreamSubscription<TrackedCubeState> _stateSubscription;
  late final StreamSubscription<ConnectionStatus> _statusSubscription;

  final StreamController<SessionPhase> _changes =
      StreamController<SessionPhase>.broadcast();

  SessionPhase _phase = SessionPhase.idle;
  AttemptPreferences? _preferences;

  static Orientation _standardOrientation() => Orientation.standard;

  /// A che punto è il tentativo.
  SessionPhase get phase => _phase;

  /// Ogni cambiamento di [phase], solo quando cambia. Flusso broadcast.
  Stream<SessionPhase> get phaseChanges => _changes.stream;

  /// Le preferenze lette quando il cubo è risolto, o `null` finché il
  /// tentativo non è arrivato allo scramble e dopo che è finito.
  AttemptPreferences? get preferences => _preferences;

  /// Avvia un tentativo. Dà vero se è partito, falso se un tentativo è già
  /// in corso o se il cubo non è connesso.
  bool startAttempt() {
    if (_phase != SessionPhase.idle || _manager.status is! Connected) {
      return false;
    }
    _setPhase(_phaseForCube());
    return true;
  }

  /// L'utente ha toccato "Cubo risolto". Vale solo mentre l'app aspetta che il
  /// cubo sia risolto ([SessionPhase.isStarting]); negli altri casi, e quindi
  /// anche durante il tentativo, non fa niente.
  ///
  /// Lo stato noto diventa risolto e il cubo riceve il comando di reset (vedi
  /// `ConnectionManager.confirmSolved`); la fase passa allo scramble.
  Future<void> confirmSolved() async {
    if (!_phase.isStarting) {
      return;
    }
    await _manager.confirmSolved();
    _onChange();
  }

  /// Annulla il tentativo, in qualunque fase, e torna a [SessionPhase.idle].
  /// Non fa niente se non c'è un tentativo.
  void cancelAttempt() {
    _setPhase(SessionPhase.idle);
  }

  /// Smette di ascoltare il [ConnectionManager] e chiude il flusso di
  /// [phaseChanges]. Non chiude la connessione con il cubo.
  Future<void> dispose() async {
    await _stateSubscription.cancel();
    await _statusSubscription.cancel();
    await _changes.close();
  }

  /// Lo stato del cubo o della connessione è cambiato.
  void _onChange() {
    if (_phase == SessionPhase.idle) {
      return;
    }
    if (_manager.status is! Connected) {
      _setPhase(SessionPhase.idle);
      return;
    }
    if (_phase.isStarting) {
      _setPhase(_phaseForCube());
    }
  }

  /// La fase che spetta a un tentativo appena richiesto o in attesa, secondo
  /// lo stato noto del cubo.
  SessionPhase _phaseForCube() {
    return switch (_manager.cubeState) {
      UnknownCubeState() => SessionPhase.needsSolvedConfirmation,
      KnownCubeState(isSolved: true) => SessionPhase.scramble,
      KnownCubeState() => SessionPhase.needsSolvedCube,
    };
  }

  /// Cambia fase e lo comunica, ma solo se è diversa da quella attuale. Le
  /// preferenze si leggono entrando nello scramble e si tolgono uscendone.
  void _setPhase(SessionPhase next) {
    if (next == _phase) {
      return;
    }
    _preferences = next == SessionPhase.scramble ? _readPreferences() : null;
    _phase = next;
    if (!_changes.isClosed) {
      _changes.add(next);
    }
  }

  AttemptPreferences _readPreferences() {
    return AttemptPreferences(
      method: _methodConfig.method,
      scheme: _methodConfig.scheme,
      orientation: _readOrientation(),
    );
  }
}
