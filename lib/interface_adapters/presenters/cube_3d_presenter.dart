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

  /// Lo stato del cubo nella forma del cubo: dopo ogni mossa mostrata, in
  /// qualunque forma, ha la mossa applicata.
  CubeState get cubeState => _cubeState;

  /// Come l'utente tiene il cubo in mano. Cambia con le mosse scritte che
  /// girano il cubo intero (wide, strato centrale, rotazioni) e con
  /// [showState]; le mosse del cubo non lo cambiano.
  Orientation get hand => _hand;

  /// L'orientazione con cui la scena mostra il cubo. Coincide con [hand] dopo
  /// [showState], dopo [realign] e all'inizio di ogni mossa scritta; si
  /// allontana quando una mossa scritta gira il cubo intero.
  Orientation get view => _view;

  /// Vero se la scena mostra il cubo come l'utente lo tiene in mano.
  bool get isAligned => _view == _hand;

  /// Mostra il cubo nello stato [cubeState] (forma del cubo), tenuto in
  /// [orientation], senza animazione: la scena riceve lo stato già tradotto
  /// nel riferimento dell'utente ([Orientation.userStateFor]). Se una mossa
  /// gira ancora, la annulla.
  void showState(CubeState cubeState, Orientation orientation) {
    _cubeState = cubeState;
    _hand = orientation;
    _show();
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

  void _show() {
    _view = _hand;
    _scene.showState(_view.userStateFor(_cubeState), _view);
  }
}
