import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/interface_adapters/presenters/flat_net.dart';

/// Il colore con cui lo sviluppo piatto disegna le caselle di ogni faccia: i
/// colori dei sei centri di un cubo con lo schema standard.
const _faceColors = <Face, Color>{
  Face.up: Colors.white,
  Face.right: Colors.red,
  Face.front: Colors.green,
  Face.down: Colors.yellow,
  Face.left: Colors.orange,
  Face.back: Colors.blue,
};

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
class FlatNetView extends StatelessWidget {
  const FlatNetView({required this.net, super.key});

  final FlatNet net;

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
    return Container(
      key: ValueKey('${face.letter}$index'),
      width: _stickerSize,
      height: _stickerSize,
      margin: const EdgeInsets.all(_stickerMargin),
      decoration: BoxDecoration(
        color: _faceColors[colors[index]],
        border: Border.all(color: Colors.black54),
        borderRadius: BorderRadius.circular(3),
      ),
    );
  }
}
