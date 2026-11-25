import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/move_sequence.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_scene_3d.dart';

/// Il presenter della vista 3D: dice alla scena ([IScene3D]) che cosa mostrare
/// e tiene il conto di come l'utente ha in mano il cubo.
///
/// Una mossa si può mostrare in due forme, e la scelta spetta a chi usa il
/// presenter (le regole per ogni attività sono nel piano, sez. 14.2):
///
/// - **forma del cubo** ([showCubeMove]): la mossa arriva dal cubo, nominata
///   dal colore del centro, e la vista gira la faccia con quel centro, ovunque
///   si trovi. La vista non segue le rotazioni del cubo in mano, perché il cubo
///   non le comunica: dopo una `Uw`, che arriva come `D`, la vista può
///   risultare girata rispetto al cubo in mano. I pezzi restano sempre al posto
///   giusto;
/// - **forma scritta** ([showWrittenMove]): la mossa è nella notazione
///   dell'utente (anche wide, `M`, `E`, `S`, `x`, `y`, `z`). Il presenter segue
///   come il cubo gira in mano all'utente, e la vista mostra il cubo come lo
///   vede lui: `R` è sempre la faccia a destra, anche dopo una rotazione.
///
/// La scena sa girare una faccia alla volta, quindi una mossa scritta che non
/// è di faccia si vede così: una wide come la faccia opposta che gira (`Uw` è
/// `D`), una mossa dello strato centrale come le due facce esterne (`M` è `R`
/// e `L'`, una dopo l'altra: la prima si completa subito quando parte la
/// seconda), una rotazione per niente. La vista si porta a come l'utente tiene
/// il cubo alla mossa scritta successiva, o quando qualcuno chiama [realign]:
/// il presenter non ha un orologio, e chi mostra le mosse una dopo l'altra
/// (la riproduzione, il tutorial) chiama [realign] a movimento finito.
///
/// **Rotazione della vista.** L'utente può girare la sola vista con
/// [rotateView] (x, y, z e le loro inverse, come le rotazioni del cubo intero)
/// e riportarla com'era con [resetView]. È come girare il cubo intero davanti
/// a una telecamera ferma: non cambia lo stato del cubo, non cambia come
/// l'utente lo tiene in mano e non tocca il cubo vero. Dopo una rotazione
/// della vista le mosse arrivano alla scena sulla faccia dove la vista mostra
/// quella faccia, in tutte e due le forme, e la rotazione resta per le mosse e
/// gli stati seguenti, finché non si chiama [resetView]. Il risultato è quello
/// di una rotazione del cubo intero dopo le mosse fatte: girare la vista prima
/// o dopo le mosse dà la stessa vista.
///
/// La scena vede il cubo che gira ([IScene3D.animateRotation]): [rotateView],
/// [resetView] e [holdAs] le danno le rotazioni più corte che portano da
/// com'è mostrato il cubo a come va mostrato, e la scena le fa come un
/// movimento solo. Gli stati e le mosse che seguono arrivano subito dopo, già
/// nella vista nuova: la scena sa che cosa fare se il cubo gira ancora.
///
/// È Dart puro, senza flussi: ogni chiamata arriva alla scena subito.
final class Cube3DPresenter {
  /// Crea il presenter sopra [_scene]. Parte come la scena: cubo risolto,
  /// tenuto nell'orientazione standard (bianco in alto, verde davanti). Non
  /// chiama la scena: per mostrare un altro stato c'è [showState].
  Cube3DPresenter(this._scene);

  final IScene3D _scene;

  /// Lo stato del cubo nella forma del cubo.
  CubeState _cubeState = CubeState.solved;

  /// Come l'utente tiene il cubo adesso, secondo le mosse scritte mostrate.
  Orientation _hand = Orientation.standard;

  /// L'orientazione con cui la scena mostra il cubo: quella dell'ultimo
  /// [IScene3D.showState].
  Orientation _view = Orientation.standard;

  /// La rotazione della sola vista, partendo dallo standard: le rotazioni
  /// ricevute da [rotateView], una dopo l'altra. Lo standard se la vista non è
  /// girata.
  Orientation _viewTurn = Orientation.standard;

  /// Lo stato del cubo nella forma del cubo: dopo ogni mossa mostrata, in
  /// qualunque forma, ha la mossa applicata.
  CubeState get cubeState => _cubeState;

  /// Come l'utente tiene il cubo in mano. Cambia con le mosse scritte che
  /// girano il cubo intero (wide, strato centrale, rotazioni) e con
  /// [showState]; le mosse del cubo non lo cambiano.
  Orientation get hand => _hand;

  /// L'orientazione con cui la scena mostra il cubo. Dopo [showState], dopo
  /// [realign] e all'inizio di ogni mossa scritta è [hand] girata della
  /// rotazione della vista ([viewTurn]); si allontana quando una mossa scritta
  /// gira il cubo intero.
  Orientation get view => _view;

  /// La rotazione della sola vista, partendo dallo standard: lo standard se
  /// la vista non è girata.
  Orientation get viewTurn => _viewTurn;

  /// Vero se la vista è girata rispetto a come l'utente tiene il cubo.
  bool get isViewTurned => _viewTurn != Orientation.standard;

  /// Vero se la scena mostra il cubo come l'utente lo tiene in mano, con la
  /// rotazione della vista.
  bool get isAligned => _view == _viewOf(_hand);

  /// Mostra il cubo nello stato [cubeState] (forma del cubo), tenuto in
  /// [orientation], senza animazione: la scena riceve lo stato già tradotto
  /// nel riferimento dell'utente ([Orientation.userStateFor]). Se una mossa
  /// gira ancora, la annulla.
  void showState(CubeState cubeState, Orientation orientation) {
    _cubeState = cubeState;
    _hand = orientation;
    _show();
  }

  /// Cambia come l'utente tiene il cubo in [orientation] e raddrizza la vista:
  /// azzera la rotazione fatta con [rotateView] e fa girare il cubo fino
  /// all'orientazione nuova, con un movimento solo. Lo stato del cubo non
  /// cambia; cambia solo da che parte lo si guarda. Se la vista è già in
  /// [orientation] mostra di colpo lo stato attuale (annulla la mossa in
  /// corso).
  ///
  /// Dopo la chiamata [resetView] riporta la vista a [orientation], perché è
  /// l'orientazione con cui l'utente tiene il cubo.
  void holdAs(Orientation orientation) {
    _hand = orientation;
    _viewTurn = Orientation.standard;
    _turnView();
  }

  /// Mostra [move], comunicata dal cubo, nella forma del cubo: gira la faccia
  /// che ha quel centro, nella posizione in cui la scena la mostra.
  ///
  /// Non cambia [hand] e non porta la vista a come l'utente tiene il cubo.
  void showCubeMove(Move move) {
    _cubeState = _cubeState.apply(move);
    _scene.animateMove(Move(_view.positionOf(move.face), move.turn));
  }

  /// Mostra [move], nella notazione dell'utente, nella forma scritta.
  ///
  /// Prima porta la vista a come l'utente tiene il cubo ([realign]), poi
  /// mostra le mosse che il cubo comunicherebbe per [move] e aggiorna [hand]:
  /// una wide, una mossa dello strato centrale o una rotazione girano il cubo
  /// intero, e la vista si allinea alla mossa successiva.
  void showWrittenMove(WrittenMove move) {
    realign();
    final step = MoveSequence([move], start: _hand);
    for (final cubeMove in step.cubeMoves) {
      showCubeMove(cubeMove);
    }
    _hand = step.end;
  }

  /// Porta la vista a come l'utente tiene il cubo, di colpo e senza animazione
  /// (annulla la mossa in corso). Non fa nulla se la vista è già allineata.
  void realign() {
    if (!isAligned) {
      _show();
    }
  }

  /// Gira la sola vista di [turn] attorno all'asse [axis], come farebbe
  /// l'utente girando il cubo intero in mano (`x` gira come R, `y` come U, `z`
  /// come F): la scena mostra il cubo che gira. Porta anche la vista a come
  /// l'utente tiene il cubo, come [realign]: le rotazioni che la scena riceve
  /// sono quelle che portano da come il cubo è mostrato a come va mostrato.
  ///
  /// Gli assi sono quelli dell'utente (x verso destra, y verso l'alto, z verso
  /// di lui), quindi l'ordine conta: `x` seguita da `y` dà una vista diversa da
  /// `y` seguita da `x`. Non cambia lo stato del cubo né [hand].
  void rotateView(RotationAxis axis, Turn turn) {
    _viewTurn = _viewTurn.rotated(axis, turn);
    _turnView();
  }

  /// Riporta la vista com'era prima di ogni [rotateView], facendo girare il
  /// cubo. Non fa nulla se la vista non è girata.
  void resetView() {
    if (!isViewTurned) {
      return;
    }
    _viewTurn = Orientation.standard;
    _turnView();
  }

  /// L'orientazione con cui la scena mostra il cubo tenuto in [hand]: la mano
  /// seguita dalle rotazioni della vista.
  Orientation _viewOf(Orientation hand) {
    var view = hand;
    for (final rotation in _viewTurn.startRotations) {
      view = view.rotated(rotation.axis, rotation.turn);
    }
    return view;
  }

  void _show() {
    _view = _viewOf(_hand);
    _scene.showState(_view.userStateFor(_cubeState), _view);
  }

  /// Porta la scena a come va mostrato il cubo ([_viewOf] della mano), facendo
  /// girare il cubo dall'orientazione che mostra adesso. Se è già quella,
  /// mostra di colpo lo stato, come [_show].
  void _turnView() {
    final from = _view;
    _view = _viewOf(_hand);
    final rotations = from.rotationsTo(_view);
    final userState = _view.userStateFor(_cubeState);
    if (rotations.isEmpty) {
      _scene.showState(userState, _view);
    } else {
      _scene.animateRotation(rotations, userState, _view);
    }
  }
}
