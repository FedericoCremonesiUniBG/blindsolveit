import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';

/// Uno stato del cubo dalle quattro liste, nell'ordine di Kociemba.
CubeState stateFromPieces(
  List<int> cp,
  List<int> co,
  List<int> ep,
  List<int> eo,
) {
  return CubeState(
    cornerPermutation: cp,
    cornerOrientation: co,
    edgePermutation: ep,
    edgeOrientation: eo,
  );
}

/// La tabella di [orientation] come sei lettere, nell'ordine delle posizioni
/// U, R, F, D, L, B: per ogni posizione dell'utente, la faccia del cubo che ci
/// sta. In `UBRDFL` l'utente ha in alto U, a destra B, davanti R, in basso D,
/// a sinistra F e dietro L.
String orientationTable(Orientation orientation) {
  return [
    for (final position in Face.values) orientation.cubeFaceAt(position).letter,
  ].join();
}
