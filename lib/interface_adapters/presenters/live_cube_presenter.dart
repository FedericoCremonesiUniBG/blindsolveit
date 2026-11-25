import 'dart:async';

import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/tracked_cube_state.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/interface_adapters/presenters/cube_3d_presenter.dart';
import 'package:blindsolveit/use_cases/connection_manager.dart';
import 'package:blindsolveit/use_cases/connection_status.dart';

/// Che cosa può mostrare la vista 3D del cubo connesso.
enum LiveCubeStatus {
  /// Il cubo non è connesso: la vista non ha niente da seguire.
  disconnected,

  /// Il cubo è connesso, ma l'app non ne conosce lo stato (la verifica è in
  /// corso, oppure l'utente non ha confermato lo stato proposto): ciò che la
  /// scena mostra non è il cubo reale.
  unknownState,

  /// Lo stato del cubo è noto e la vista lo segue mossa per mossa.
  following,
}

/// Il presenter della vista 3D del cubo reale: tiene la scena uguale al cubo
/// connesso, in tempo reale.
///
/// Realizza il componente Presenters/ViewModels della vista collegata al cubo.
/// Segue lo stato noto del [ConnectionManager] (`cubeState` e
/// `cubeStateChanges`) e comanda il [Cube3DPresenter] nella forma del cubo
/// (regole in sez. 14.2 del piano: il cubo connesso fuori dalle attività si
/// mostra con le mosse del cubo, e la faccia che gira è quella con quel
/// centro). Come `ConnectionPresenter`, non conosce Flutter né Riverpod.
///
/// **Che cosa vede la scena.** Lo stato noto cambia in tre modi, e la vista li
/// distingue dallo stato che sta mostrando:
///
/// - una mossa del cubo: il nuovo stato è a una mossa da quello mostrato, e la
///   scena anima quella mossa. Se le mosse arrivano in fretta, ognuna parte
///   quando la precedente è finita di colpo, quindi la vista non resta mai
///   indietro rispetto al cubo;
/// - un nuovo stato noto, che non è a una mossa da quello mostrato (la conferma
///   dello stato proposto, il comando "Cubo risolto"): la scena lo mostra di
///   colpo;
/// - uno stato che torna sconosciuto (disconnessione, mosse perse): la scena
///   resta com'era e [status] avvisa che non è più il cubo reale. Quando lo
///   stato torna noto, la scena lo mostra di colpo, anche se è a una mossa da
///   quello di prima.
///
/// Una conferma che porta a uno stato a una mossa da quello mostrato, mentre
/// la vista segue il cubo, si vede come quella mossa: lo stato mostrato è
/// giusto in ogni caso.
///
/// **Limiti.** Una mossa dello strato centrale arriva dal cubo come due mosse
/// di facce opposte (`M` è `R` e `L'`) e la scena sa girare una faccia alla
/// volta: si vedono una dopo l'altra, la prima completata subito quando parte
/// la seconda. Per questo la vista non usa `SliceMovePairer`, che ritarderebbe
/// ogni mossa fino a 40 ms senza cambiare ciò che si vede. La mossa dello
/// strato centrale vista come tale servirà con la scena che sa girare più
/// strati (esercizi e tutorial). Come negli altri usi della forma del cubo,
/// dopo una wide o una rotazione del cubo in mano la vista può risultare
/// girata rispetto a quello che l'utente tiene in mano: i pezzi restano nella
/// posizione giusta.
///
/// **Rotazione della vista.** [rotateView] e [resetView] girano la sola vista
/// (come le rotazioni x, y, z del cubo intero) e la riportano com'era: non
/// cambiano lo stato noto né il cubo vero, e la rotazione resta mentre il cubo
/// si muove, cambia stato, si connette o si disconnette. Le mosse del cubo si
/// vedono girare sulla faccia dove la vista mostra quella faccia. Il lavoro è
/// del [Cube3DPresenter], che il presenter comanda.
///
/// **Orientamento della vista.** La vista parte con il bianco in alto e il
/// verde davanti. [holdAs] la porta a un'altra orientazione, facendo girare il
/// cubo, e azzera la rotazione fatta a mano: serve al tentativo cronometrato,
/// che da memo ed esecuzione mostra il cubo come l'utente lo tiene in mano.
/// Dopo [holdAs] il ripristino ([resetView]) riporta la vista a
/// quell'orientazione, e [hand] dice qual è.
class LiveCubePresenter {
  /// Crea il presenter, si mette in ascolto di [_manager] e mostra subito lo
  /// stato del cubo, se è noto.
  LiveCubePresenter(this._manager, this._cube3D) {
    _follow(_manager.cubeState);
    _status = _currentStatus();
    _cubeStateSubscription = _manager.cubeStateChanges.listen(_onCubeState);
    _statusSubscription = _manager.statusChanges.listen((_) => _refresh());
  }

  final ConnectionManager _manager;
  final Cube3DPresenter _cube3D;
  late final StreamSubscription<TrackedCubeState> _cubeStateSubscription;
  late final StreamSubscription<ConnectionStatus> _statusSubscription;

  final StreamController<LiveCubeStatus> _changes =
      StreamController<LiveCubeStatus>.broadcast();

  late LiveCubeStatus _status;

  /// Vero se la scena mostra l'ultimo stato noto del cubo, così che una mossa
  /// si possa animare. Falso all'inizio e dopo ogni stato sconosciuto.
  bool _showsKnownState = false;

  /// Che cosa può mostrare la vista adesso.
  LiveCubeStatus get status => _status;

  /// Ogni nuovo [status], solo quando cambia. Flusso broadcast.
  Stream<LiveCubeStatus> get changes => _changes.stream;

  /// Vero se la vista 3D è girata rispetto a come l'utente tiene il cubo.
  bool get isViewTurned => _cube3D.isViewTurned;

  /// Come l'utente tiene il cubo secondo la vista: lo standard (bianco in alto,
  /// verde davanti) finché nessuno chiama [holdAs]. È l'orientazione a cui
  /// porta [resetView].
  Orientation get hand => _cube3D.hand;

  /// Mostra il cubo tenuto in [orientation], facendolo girare, e azzera la
  /// rotazione della vista fatta con [rotateView]. Non cambia lo stato noto né
  /// il cubo vero, e vale anche a cubo non connesso o di stato sconosciuto (la
  /// scena resta sull'ultimo stato che ha mostrato). Se una mossa sta ancora
  /// girando, la rotazione parte quando ha finito.
  ///
  /// Non fa niente se la vista è già in [orientation] e non è girata, così una
  /// mossa che sta girando non si interrompe per niente.
  void holdAs(Orientation orientation) {
    if (orientation == _cube3D.hand && !_cube3D.isViewTurned) {
      return;
    }
    _cube3D.holdAs(orientation);
  }

  /// Gira la sola vista 3D di [turn] attorno all'asse [axis], come una
  /// rotazione del cubo intero (`x` gira come R, `y` come U, `z` come F). Vale
  /// anche a cubo non connesso o di stato sconosciuto.
  void rotateView(RotationAxis axis, Turn turn) {
    _cube3D.rotateView(axis, turn);
  }

  /// Riporta la vista 3D com'era prima di ogni [rotateView], cioè a [hand]. Non
  /// fa nulla se la vista non è girata.
  void resetView() {
    _cube3D.resetView();
  }

  /// Smette di ascoltare il [ConnectionManager] e chiude il flusso di
  /// [changes]. Non chiude la connessione con il cubo e non cambia la scena.
  Future<void> dispose() async {
    await _cubeStateSubscription.cancel();
    await _statusSubscription.cancel();
    await _changes.close();
  }

  void _onCubeState(TrackedCubeState tracked) {
    _follow(tracked);
    _refresh();
  }

  /// Porta la scena allo stato [tracked]: una mossa se è a una mossa da quello
  /// mostrato, altrimenti di colpo. Uno stato sconosciuto lascia la scena
  /// com'è.
  void _follow(TrackedCubeState tracked) {
    switch (tracked) {
      case UnknownCubeState():
        _showsKnownState = false;
      case KnownCubeState(:final state):
        _show(state);
    }
  }

  void _show(CubeState next) {
    if (_showsKnownState) {
      final shown = _cube3D.cubeState;
      if (next == shown) {
        return;
      }
      final move = _moveBetween(shown, next);
      if (move != null) {
        _cube3D.showCubeMove(move);
        return;
      }
    }
    _cube3D.showState(next, _cube3D.hand);
    _showsKnownState = true;
  }

  /// La mossa di faccia che porta [from] in [to], se ce n'è una. Le mosse sono
  /// diciotto e danno diciotto stati diversi, quindi la risposta è unica.
  static Move? _moveBetween(CubeState from, CubeState to) {
    for (final face in Face.values) {
      for (final turn in Turn.values) {
        final move = Move(face, turn);
        if (from.apply(move) == to) {
          return move;
        }
      }
    }
    return null;
  }

  void _refresh() {
    final status = _currentStatus();
    if (status == _status) {
      return;
    }
    _status = status;
    if (!_changes.isClosed) {
      _changes.add(status);
    }
  }

  LiveCubeStatus _currentStatus() {
    if (_manager.status is! Connected) {
      return LiveCubeStatus.disconnected;
    }
    return switch (_manager.cubeState) {
      KnownCubeState() => LiveCubeStatus.following,
      UnknownCubeState() => LiveCubeStatus.unknownState,
    };
  }
}
