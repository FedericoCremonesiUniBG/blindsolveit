import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// La vista 3D del cubo, come la usano i Presenters.
///
/// I Presenters dicono alla scena che cosa mostrare e non sanno come lo
/// disegna: la realizzazione sta in Frameworks & Drivers (`Cube3DRenderer`).
/// Le operazioni si aggiungono con le card, man mano che servono: lo stato, poi
/// le mosse da animare, poi il cubo intero che gira.
abstract interface class IScene3D {
  /// Mostra il cubo nello stato [userState], senza animazione.
  ///
  /// [userState] è nel riferimento dell'utente, quello restituito da
  /// [Orientation.userStateFor]: le posizioni si chiamano come le vede chi
  /// tiene il cubo. [orientation] serve a dare a ogni sticker il colore giusto,
  /// perché la faccia in alto ha il colore del centro che le sta sotto, che
  /// non è sempre il bianco.
  ///
  /// Se una mossa è in corso, la annulla e mostra subito lo stato.
  void showState(CubeState userState, Orientation orientation);

  /// Mostra [move] come una faccia che gira, a partire dallo stato mostrato.
  ///
  /// [move] è nel riferimento dell'utente, come lo stato: `R` è la faccia che
  /// l'utente vede a destra, qualunque sia il suo colore. Alla fine il cubo è
  /// nello stato di prima con la mossa applicata, e l'orientazione non cambia.
  ///
  /// Il metodo non aspetta la fine del movimento. Se arriva una mossa mentre
  /// un'altra gira ancora, quella in corso si completa subito e parte la nuova,
  /// così la vista non resta mai indietro rispetto al cubo.
  void animateMove(Move move);

  /// Mostra il cubo intero che gira, come un solido, di [rotations] (x gira
  /// come R, y come U, z come F), una dopo l'altra ma come un movimento solo.
  /// Alla fine il cubo è come lo mostrerebbe [showState] con [userState] e
  /// [orientation].
  ///
  /// Le rotazioni sono attorno agli assi dell'utente (x verso destra, y verso
  /// l'alto, z verso di lui) e portano l'orientazione mostrata fino a quel
  /// punto in [orientation] (vedi `Orientation.rotationsTo`): la scena le usa
  /// per il movimento e non per ricavare i colori, che arrivano già pronti. Se
  /// [rotations] è vuota la chiamata vale [showState].
  ///
  /// Il metodo non aspetta la fine del movimento. Se una mossa sta ancora
  /// girando, la rotazione parte quando ha finito, così l'ultima mossa si vede
  /// compiersi. Se arriva altro mentre il cubo gira (una mossa, un'altra
  /// rotazione, un nuovo stato), la rotazione in corso si completa subito.
  void animateRotation(
    List<RotationMove> rotations,
    CubeState userState,
    Orientation orientation,
  );
}
