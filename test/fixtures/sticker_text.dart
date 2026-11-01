import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';

/// I 24 sticker di angolo: gli otto angoli nell'ordine di Kociemba (URF, UFL,
/// ULB, UBR, DFR, DLF, DBL, DRB), ciascuno con i suoi tre sticker nell'ordine
/// in cui si legge la terna di facce. Vengono da un modello indipendente in
/// Python: gli sticker di un cubo fisico in 3D, con il senso orario deciso dal
/// prodotto misto delle normali delle facce.
final cornerStickerNames =
    ('URF RFU FUR UFL FLU LUF ULB LBU BUL UBR BRU RUB '
            'DFR FRD RDF DLF LFD FDL DBL BLD LDB DRB RBD BDR')
        .split(' ');

/// I 24 sticker di spigolo: i dodici spigoli nell'ordine di Kociemba (UR, UF,
/// UL, UB, DR, DF, DL, DB, FR, FL, BL, BR), ciascuno con i suoi due sticker.
final edgeStickerNames =
    ('UR RU UF FU UL LU UB BU DR RD DF FD '
            'DL LD DB BD FR RF FL LF BL LB BR RB')
        .split(' ');

/// Lo sticker di angolo scritto con le lettere di notazione delle sue tre
/// facce, la prima è quella su cui sta: `ULB` è lo sticker U dell'angolo ULB.
CornerSticker cornerSticker(String faces) {
  return CornerSticker(_face(faces[0]), _face(faces[1]), _face(faces[2]));
}

/// Lo sticker di spigolo scritto con le lettere di notazione delle sue due
/// facce, la prima è quella su cui sta: `UF` è lo sticker U dello spigolo UF.
EdgeSticker edgeSticker(String faces) {
  return EdgeSticker(_face(faces[0]), _face(faces[1]));
}

/// La faccia con la lettera di notazione [letter].
Face _face(String letter) {
  return Face.values.firstWhere((face) => face.letter == letter);
}
