import 'package:blindsolveit/entities/kociemba_facelets.dart';
import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/orientation.dart';
import 'package:blindsolveit/entities/sticker.dart';

/// Una casella della vista del cubo: la faccia (nella posizione in cui
/// l'utente la vede) e il posto tra le nove della faccia, da 0 a 8.
///
/// La numerazione è quella della stringa di Kociemba, che usano anche lo
/// sviluppo piatto e la vista 3D: le caselle si leggono per righe, dall'alto a
/// sinistra, con la faccia vista da fuori; la faccia U ha la B in alto e la
/// faccia D ha la F in alto. La casella 4 è il centro.
///
/// Serve a dire alle viste quali sticker mettere in evidenza. Un posto di
/// angolo o di spigolo (un [CornerSticker] o un [EdgeSticker]) ha una casella
/// sola, quella in cui lo sticker sta quando il cubo è tenuto con i nomi delle
/// facce del cubo e dell'utente uguali (bianco in alto e verde davanti).
final class StickerCell {
  /// La casella [index] (da 0 a 8) della faccia in posizione [face].
  const StickerCell(this.face, this.index)
    : assert(index >= 0 && index < 9, 'La casella va da 0 a 8');

  /// La casella nella posizione [facelet] (da 0 a 53) della stringa di
  /// Kociemba, che numera le facce nell'ordine U, R, F, D, L, B.
  factory StickerCell.ofFacelet(int facelet) {
    RangeError.checkValueInInterval(facelet, 0, 53, 'facelet');
    return StickerCell(Face.values[facelet ~/ 9], facelet % 9);
  }

  /// La casella del posto di angolo [place].
  factory StickerCell.ofCorner(CornerSticker place) =>
      StickerCell.ofFacelet(cornerPlaceFacelet(place));

  /// La casella del posto di spigolo [place].
  factory StickerCell.ofEdge(EdgeSticker place) =>
      StickerCell.ofFacelet(edgePlaceFacelet(place));

  /// La faccia, nella posizione in cui l'utente la vede.
  final Face face;

  /// Il posto tra le nove caselle della faccia, da 0 a 8.
  final int index;

  /// Vero per il centro della faccia (la casella 4): non è né uno sticker di
  /// angolo né di spigolo, non ha lettera e non si sposta mai.
  bool get isCenter => index == 4;

  int get _facelet => face.index * 9 + index;

  /// Il posto di angolo di questa casella, o `null` se è un centro o uno
  /// sticker di spigolo. È l'operazione inversa di [StickerCell.ofCorner].
  CornerSticker? get cornerPlace => _cornerPlaces[_facelet];

  /// Il posto di spigolo di questa casella, o `null` se è un centro o uno
  /// sticker di angolo. È l'operazione inversa di [StickerCell.ofEdge].
  EdgeSticker? get edgePlace => _edgePlaces[_facelet];

  /// La casella a cui questa si sposta quando la vista è girata come dice
  /// [view]: questa è nel riferimento del cubo (le facce hanno il nome del loro
  /// centro) e il risultato in quello dell'utente, cioè la casella che
  /// l'utente vede sullo stesso pezzo del cubo. Con l'orientazione standard è
  /// la casella stessa.
  ///
  /// Serve a mettere in evidenza nella vista 3D, che mostra il cubo nel
  /// riferimento dell'utente, gli sticker scelti nel riferimento del cubo.
  StickerCell inView(Orientation view) {
    final corner = cornerPlace;
    if (corner != null) {
      return StickerCell.ofCorner(corner.mapFaces(view.positionOf));
    }
    final edge = edgePlace;
    if (edge != null) {
      return StickerCell.ofEdge(edge.mapFaces(view.positionOf));
    }
    return StickerCell(view.positionOf(face), index);
  }

  /// Per ogni posizione della stringa di Kociemba, il posto di angolo che ci
  /// sta, o `null` se la posizione è di spigolo o di centro.
  static final List<CornerSticker?> _cornerPlaces = _buildCornerPlaces();

  /// Come [_cornerPlaces], per i posti di spigolo.
  static final List<EdgeSticker?> _edgePlaces = _buildEdgePlaces();

  static List<CornerSticker?> _buildCornerPlaces() {
    final places = List<CornerSticker?>.filled(54, null);
    for (var corner = 0; corner < 8; corner++) {
      for (var slot = 0; slot < 3; slot++) {
        final place = CornerSticker.at(corner, slot);
        places[cornerPlaceFacelet(place)] = place;
      }
    }
    return List<CornerSticker?>.unmodifiable(places);
  }

  static List<EdgeSticker?> _buildEdgePlaces() {
    final places = List<EdgeSticker?>.filled(54, null);
    for (var edge = 0; edge < 12; edge++) {
      for (var slot = 0; slot < 2; slot++) {
        final place = EdgeSticker.at(edge, slot);
        places[edgePlaceFacelet(place)] = place;
      }
    }
    return List<EdgeSticker?>.unmodifiable(places);
  }

  @override
  bool operator ==(Object other) =>
      other is StickerCell && other.face == face && other.index == index;

  @override
  int get hashCode => Object.hash(face, index);

  /// La lettera della faccia seguita dal posto, per esempio `U5`.
  @override
  String toString() => '${face.letter}$index';
}
