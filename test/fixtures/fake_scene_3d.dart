import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/interface_adapters/interfaces/i_scene_3d.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

/// Una scena 3D finta, per i test dei presenter.
///
/// Ricorda le chiamate ricevute, nell'ordine, e tiene lo stato che una scena
/// vera mostrerebbe: [showState] lo sostituisce e [animateMove] ci applica la
/// mossa, come fa `Cube3DRenderer`. Il movimento non dura: la mossa è subito
/// finita.
final class FakeScene3D implements IScene3D {
  /// Le chiamate ricevute: `showState` oppure `animateMove` con la mossa, per
  /// esempio `animateMove R'`. Le mosse sono quelle nel riferimento
  /// dell'utente.
  final List<String> calls = [];

  /// Lo stato mostrato, nel riferimento dell'utente.
  CubeState userState = CubeState.solved;

  /// L'orientazione con cui la scena colora gli sticker.
  Orientation orientation = Orientation.standard;

  @override
  void showState(CubeState userState, Orientation orientation) {
    calls.add('showState');
    this.userState = userState;
    this.orientation = orientation;
  }

  @override
  void animateMove(Move move) {
    calls.add('animateMove $move');
    userState = userState.apply(move);
  }

  /// I 54 colori che l'utente vede, nell'ordine di Kociemba (facce U, R, F, D,
  /// L, B dell'utente, nove caselle ciascuna), ognuno scritto con la lettera
  /// della faccia del cubo a cui appartiene il centro di quel colore. È lo
  /// stesso calcolo di `Cube3DRenderer`, con una lettera al posto del colore.
  String get screen {
    final net = FlatNet.fromState(userState);
    return [
      for (final position in Face.values)
        for (final named in net.colorsOf(position))
          orientation.cubeFaceAt(named).letter,
    ].join();
  }
}
