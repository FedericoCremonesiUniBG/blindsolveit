import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/sticker_cell.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_colors.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

/// Lo sviluppo piatto del cubo, con le sei facce disposte a croce:
///
/// ```
///     U
///   L F R B
///     D
/// ```
///
/// Ogni casella ha una chiave con la lettera della faccia e la sua posizione
/// da 0 a 8 (per esempio `U2`), che i test usano per trovarla. Se lo spazio non
/// basta, il disegno si rimpicciolisce.
///
/// Con [highlight] (non vuoto) le caselle che non ne fanno parte si vedono
/// scurite e quelle in evidenza hanno il bordo più marcato. Senza, o con un
/// insieme vuoto, le caselle hanno tutte i loro colori.
///
/// Con [letters] ogni casella che ne ha una la porta scritta sopra, in nero o
/// in bianco secondo il colore della casella. Le lettere sono assegnate a chi
/// usa il widget: se gli sticker si spostano, le lettere vanno con loro.
class FlatNetView extends StatelessWidget {
  const FlatNetView({
    required this.net,
    this.highlight,
    this.letters,
    super.key,
  });

  final FlatNet net;

  /// Le caselle da mettere in evidenza, o `null` per non evidenziare niente.
  final Set<StickerCell>? highlight;

  /// La lettera da scrivere sopra ogni casella, o `null` per non scrivere
  /// niente. Le caselle che non sono nell'elenco restano senza lettera.
  final Map<StickerCell, String>? letters;

  static const double _stickerSize = 22;
  static const double _stickerMargin = 1;
  static const double _facePadding = 2;
  static const double _faceSize =
      3 * (_stickerSize + 2 * _stickerMargin) + 2 * _facePadding;

  @override
  Widget build(BuildContext context) {
    return FittedBox(
      fit: BoxFit.scaleDown,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          _facesRow([null, Face.up, null, null]),
          _facesRow([Face.left, Face.front, Face.right, Face.back]),
          _facesRow([null, Face.down, null, null]),
        ],
      ),
    );
  }

  /// Una riga di facce; `null` lascia lo spazio di una faccia vuoto.
  Widget _facesRow(List<Face?> faces) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final face in faces)
          if (face == null)
            const SizedBox(width: _faceSize, height: _faceSize)
          else
            _faceView(face),
      ],
    );
  }

  Widget _faceView(Face face) {
    final colors = net.colorsOf(face);
    return Padding(
      padding: const EdgeInsets.all(_facePadding),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var row = 0; row < 3; row++)
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var column = 0; column < 3; column++)
                  _stickerView(face, row * 3 + column, colors),
              ],
            ),
        ],
      ),
    );
  }

  Widget _stickerView(Face face, int index, List<Face> colors) {
    final given = highlight;
    final marks = given == null || given.isEmpty ? null : given;
    final marked = marks != null && marks.contains(StickerCell(face, index));
    final color = cubeFaceColors[colors[index]]!;
    final shown = marks != null && !marked ? dimmedStickerColor(color) : color;
    final letter = letters?[StickerCell(face, index)];
    return Container(
      key: ValueKey('${face.letter}$index'),
      width: _stickerSize,
      height: _stickerSize,
      margin: const EdgeInsets.all(_stickerMargin),
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: shown,
        border: Border.all(
          color: marked ? Colors.black : Colors.black54,
          width: marked ? 2.5 : 1,
        ),
        borderRadius: BorderRadius.circular(3),
      ),
      child: letter == null ? null : _letterView(letter, shown),
    );
  }

  /// La lettera scritta sopra una casella di colore [background].
  Widget _letterView(String letter, Color background) {
    final brightness = ThemeData.estimateBrightnessForColor(background);
    return Text(
      letter,
      style: TextStyle(
        fontSize: 12,
        height: 1,
        fontWeight: FontWeight.bold,
        color: brightness == Brightness.dark ? Colors.white : Colors.black,
      ),
    );
  }
}
