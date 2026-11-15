import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/letter_scheme.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/use_cases/solution_planner.dart';

import 'entity_shortcuts.dart';
import 'move_text.dart';

/// Le posizioni degli spigoli, numerate come in `CubeState` (ordine di
/// Kociemba). Il buffer degli spigoli di Old Pochmann è `ur`.
abstract final class EdgePlace {
  static const ur = 0;
  static const uf = 1;
  static const ul = 2;
  static const ub = 3;
  static const dr = 4;
  static const df = 5;
  static const dl = 6;
  static const db = 7;
  static const fr = 8;
  static const fl = 9;
  static const bl = 10;
  static const br = 11;
}

/// Le posizioni degli angoli, numerate come in `CubeState` (ordine di
/// Kociemba). Il buffer degli angoli di Old Pochmann è `ulb`.
abstract final class CornerPlace {
  static const urf = 0;
  static const ufl = 1;
  static const ulb = 2;
  static const ubr = 3;
  static const dfr = 4;
  static const dlf = 5;
  static const dbl = 6;
  static const drb = 7;
}

/// Il pianificatore con lo schema Speffz e i buffer di Old Pochmann (B per gli
/// spigoli, E per gli angoli), per un utente che tiene il cubo come dice
/// [orientation].
SolutionPlanner speffzPlanner([
  Orientation orientation = Orientation.standard,
]) {
  return SolutionPlanner(scheme: LetterScheme.speffz, orientation: orientation);
}

/// Lo stato del cubo risolto dopo le mosse scritte in [notation].
CubeState stateAfter(String notation) {
  return CubeState.solved.applyAll(readMoves(notation));
}

/// Un cubo con gli angoli a posto e gli spigoli fuori posto come dice
/// [pieces]: nella posizione `p` sta il pezzo `pieces[p]`, e nelle altre il
/// loro pezzo. I pezzi nelle posizioni di [flipped] sono capovolti, gli altri
/// no; i capovolti vanno a coppie, perché `CubeState` rifiuta un numero
/// dispari. Serve per stati che le mosse non danno con una sequenza corta,
/// come lo scambio di due soli spigoli.
CubeState edgesAt(Map<int, int> pieces, {Set<int> flipped = const {}}) {
  return stateFromPieces(
    [for (var i = 0; i < 8; i++) i],
    List.filled(8, 0),
    [for (var i = 0; i < 12; i++) pieces[i] ?? i],
    [for (var i = 0; i < 12; i++) flipped.contains(i) ? 1 : 0],
  );
}

/// Un cubo con gli spigoli a posto e gli angoli fuori posto come dice
/// [pieces]: nella posizione `p` sta il pezzo `pieces[p]`, e nelle altre il
/// loro pezzo. [twists] dice, per ogni posizione, di quanti terzi di giro è
/// girato il pezzo che ci sta (1 o 2); la somma delle rotazioni deve essere un
/// multiplo di tre, perché `CubeState` rifiuta le altre.
CubeState cornersAt(Map<int, int> pieces, {Map<int, int> twists = const {}}) {
  return stateFromPieces(
    [for (var i = 0; i < 8; i++) pieces[i] ?? i],
    [for (var i = 0; i < 8; i++) twists[i] ?? 0],
    [for (var i = 0; i < 12; i++) i],
    List.filled(12, 0),
  );
}

/// Stati con poche memo plausibili (da una a qualche centinaio) per gli
/// spigoli, con il loro nome: si possono elencare tutte e confrontare con un
/// altro metodo.
Map<String, CubeState> smallEdgeStates() {
  return {
    'cubo risolto': CubeState.solved,
    'T-perm': stateAfter(tPermNotation),
    'ciclo di tre dal buffer': edgesAt({
      EdgePlace.ur: EdgePlace.ul,
      EdgePlace.ul: EdgePlace.uf,
      EdgePlace.uf: EdgePlace.ur,
    }),
    'due scambiati': edgesAt({
      EdgePlace.uf: EdgePlace.ul,
      EdgePlace.ul: EdgePlace.uf,
    }),
    'ciclo di tre fuori dal buffer': edgesAt({
      EdgePlace.uf: EdgePlace.ub,
      EdgePlace.ul: EdgePlace.uf,
      EdgePlace.ub: EdgePlace.ul,
    }),
    'due scambi separati': edgesAt({
      EdgePlace.uf: EdgePlace.ul,
      EdgePlace.ul: EdgePlace.uf,
      EdgePlace.dr: EdgePlace.dl,
      EdgePlace.dl: EdgePlace.dr,
    }),
    'due capovolti': edgesAt({}, flipped: {EdgePlace.uf, EdgePlace.ul}),
    'buffer e un altro capovolti': edgesAt(
      {},
      flipped: {EdgePlace.ur, EdgePlace.uf},
    ),
    'uno scambio e due capovolti': edgesAt(
      {EdgePlace.uf: EdgePlace.ul, EdgePlace.ul: EdgePlace.uf},
      flipped: {EdgePlace.dr, EdgePlace.dl},
    ),
    'un ciclo di tre e uno scambio': edgesAt({
      EdgePlace.uf: EdgePlace.ub,
      EdgePlace.ul: EdgePlace.uf,
      EdgePlace.ub: EdgePlace.ul,
      EdgePlace.dr: EdgePlace.dl,
      EdgePlace.dl: EdgePlace.dr,
    }),
    'tre scambi separati': edgesAt({
      EdgePlace.uf: EdgePlace.ul,
      EdgePlace.ul: EdgePlace.uf,
      EdgePlace.dr: EdgePlace.dl,
      EdgePlace.dl: EdgePlace.dr,
      EdgePlace.ub: EdgePlace.db,
      EdgePlace.db: EdgePlace.ub,
    }),
  };
}

/// Come [smallEdgeStates], per gli angoli.
Map<String, CubeState> smallCornerStates() {
  return {
    'cubo risolto': CubeState.solved,
    'T-perm': stateAfter(tPermNotation),
    'ciclo di tre dal buffer': cornersAt({
      CornerPlace.ulb: CornerPlace.ufl,
      CornerPlace.ufl: CornerPlace.urf,
      CornerPlace.urf: CornerPlace.ulb,
    }),
    'due scambiati': cornersAt({
      CornerPlace.ufl: CornerPlace.ubr,
      CornerPlace.ubr: CornerPlace.ufl,
    }),
    'due girati': cornersAt(
      {},
      twists: {CornerPlace.urf: 1, CornerPlace.ufl: 2},
    ),
    'due scambi separati': cornersAt({
      CornerPlace.ufl: CornerPlace.ubr,
      CornerPlace.ubr: CornerPlace.ufl,
      CornerPlace.dfr: CornerPlace.dlf,
      CornerPlace.dlf: CornerPlace.dfr,
    }),
  };
}
