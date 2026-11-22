import 'package:blindsolveit/entities/sticker.dart';

/// Per ogni angolo, la posizione dei suoi tre sticker nella stringa di 54
/// caratteri. L'ordine degli angoli è URF, UFL, ULB, UBR, DFR, DLF, DBL, DRB.
const _cornerFaceletMap = [
  [8, 9, 20], // URF
  [6, 18, 38], // UFL
  [0, 36, 47], // ULB
  [2, 45, 11], // UBR
  [29, 26, 15], // DFR
  [27, 44, 24], // DLF
  [33, 53, 42], // DBL
  [35, 17, 51], // DRB
];

/// Per ogni spigolo, la posizione dei suoi due sticker. L'ordine degli spigoli
/// è UR, UF, UL, UB, DR, DF, DL, DB, FR, FL, BL, BR.
const _edgeFaceletMap = [
  [5, 10], // UR
  [7, 19], // UF
  [3, 37], // UL
  [1, 46], // UB
  [32, 16], // DR
  [28, 25], // DF
  [30, 43], // DL
  [34, 52], // DB
  [23, 12], // FR
  [21, 41], // FL
  [50, 39], // BL
  [48, 14], // BR
];

/// Converte lo stato del cubo (permutazione e orientamento di angoli e
/// spigoli) nella stringa di 54 caratteri della notazione di Kociemba.
///
/// Gli sticker sono numerati da 0 a 53, per facce nell'ordine U, R, F, D, L, B
/// e, dentro ogni faccia, per righe. Il cubo risolto è
/// "UUUUUUUUURRRRRRRRRFFFFFFFFFDDDDDDDDDLLLLLLLLLBBBBBBBBB".
/// Traduzione di `toKociembaFacelets` di gan-web-bluetooth (Andy Fedotov,
/// licenza MIT).
String kociembaFacelets({
  required List<int> cp,
  required List<int> co,
  required List<int> ep,
  required List<int> eo,
}) {
  const faces = 'URFDLB';
  final facelets = List<String>.generate(54, (i) => faces[i ~/ 9]);
  for (var i = 0; i < 8; i++) {
    for (var p = 0; p < 3; p++) {
      final target = _cornerFaceletMap[i][(p + co[i]) % 3];
      facelets[target] = faces[_cornerFaceletMap[cp[i]][p] ~/ 9];
    }
  }
  for (var i = 0; i < 12; i++) {
    for (var p = 0; p < 2; p++) {
      final target = _edgeFaceletMap[i][(p + eo[i]) % 2];
      facelets[target] = faces[_edgeFaceletMap[ep[i]][p] ~/ 9];
    }
  }
  return facelets.join();
}

/// La posizione, nella stringa di 54 caratteri, del posto di angolo [place].
///
/// Il posto è quello che `CubeState` chiama con il numero d'angolo e il posto
/// tra i tre dell'angolo: nel cubo risolto la lettera che sta in quella
/// posizione è quella della faccia di [place].
int cornerPlaceFacelet(CornerSticker place) =>
    _cornerFaceletMap[place.cornerIndex][place.slot];

/// La posizione, nella stringa di 54 caratteri, del posto di spigolo [place].
int edgePlaceFacelet(EdgeSticker place) =>
    _edgeFaceletMap[place.edgeIndex][place.slot];
