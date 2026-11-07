import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/orientation.dart';

/// La vista 3D del cubo, come la usano i Presenters.
///
/// I Presenters dicono alla scena che cosa mostrare e non sanno come lo
/// disegna: la realizzazione sta in Frameworks & Drivers (`Cube3DRenderer`).
/// Le operazioni si aggiungono con le card di F5, man mano che servono: la
/// prima è lo stato, poi le mosse da animare.
abstract interface class IScene3D {
  /// Mostra il cubo nello stato [userState], senza animazione.
  ///
  /// [userState] è nel riferimento dell'utente, quello restituito da
  /// [Orientation.userStateFor]: le posizioni si chiamano come le vede chi
  /// tiene il cubo. [orientation] serve a dare a ogni sticker il colore giusto,
  /// perché la faccia in alto ha il colore del centro che le sta sotto, che
  /// non è sempre il bianco.
  void showState(CubeState userState, Orientation orientation);
}
