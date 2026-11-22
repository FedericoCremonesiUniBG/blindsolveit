import 'package:blindsolveit/entities/cube_state.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/entities/sticker_placement.dart';

/// Segue gli sticker di un cubo mentre cambia stato: dice dove sta uno sticker
/// dopo le mosse.
///
/// Uno sticker si riconosce da dove stava in [start], lo stato di partenza.
/// Con lo stato di arrivo, che dev'essere raggiungibile da [start] con delle
/// mosse, si trova la casella che occupa. Le caselle sono quelle del
/// riferimento del cubo, come in [StickerCell.ofCorner] e
/// [StickerCell.ofEdge]. I centri non si spostano: la loro casella resta la
/// stessa.
final class StickerTracker {
  /// Segue gli sticker a partire da [start].
  const StickerTracker(this.start);

  /// Lo stato da cui si parte.
  final CubeState start;

  /// La casella che, in [current], occupa lo sticker che in [start] era nella
  /// casella [cell].
  StickerCell whereIs(StickerCell cell, CubeState current) {
    final corner = cell.cornerPlace;
    if (corner != null) {
      final sticker = start.cornerStickerAt(corner);
      return StickerCell.ofCorner(current.cornerPlaceOf(sticker));
    }
    final edge = cell.edgePlace;
    if (edge != null) {
      final sticker = start.edgeStickerAt(edge);
      return StickerCell.ofEdge(current.edgePlaceOf(sticker));
    }
    return cell;
  }

  /// Le caselle che, in [current], occupano gli sticker che in [start] erano
  /// nelle [cells].
  Set<StickerCell> follow(Iterable<StickerCell> cells, CubeState current) => {
    for (final cell in cells) whereIs(cell, current),
  };
}
