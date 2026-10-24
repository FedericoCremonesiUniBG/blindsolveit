import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker.dart';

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
