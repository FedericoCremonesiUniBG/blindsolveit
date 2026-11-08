import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';

/// La vista 3D del cubo, come la usano i Presenters.
///
/// I Presenters dicono alla scena che cosa mostrare e non sanno come lo
/// disegna: la realizzazione sta in Frameworks & Drivers (`Cube3DRenderer`).
/// Le operazioni si aggiungono con le card di F5, man mano che servono: lo
/// stato, poi le mosse da animare.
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
}
