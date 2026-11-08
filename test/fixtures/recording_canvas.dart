import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/renderer/cube_3d_view.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

/// Una tela finta che si limita a ricordare i percorsi disegnati.
///
/// Il colore si ricorda come intero ARGB: quello che restituisce [Paint] ha
/// componenti arrotondate e non è sempre uguale (==) al [Color] con cui il
/// pittore l'ha scritto.
class RecordingCanvas implements Canvas {
  final painted = <(Path, int)>[];

  @override
  void drawPath(Path path, Paint paint) =>
      painted.add((path, paint.color.toARGB32()));

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// I percorsi che [Cube3DPainter] disegna su una tela di dimensione [size], nel
/// loro ordine, ognuno con il colore ARGB. Con [turn] uno strato è a metà giro.
List<(Path, int)> paintCube(
  CubeProjection projection,
  StickerColor stickerColor, {
  LayerTurn? turn,
  Size size = const Size(300, 300),
}) {
  final canvas = RecordingCanvas();
  Cube3DPainter(
    projection: projection,
    stickerColor: stickerColor,
    turn: turn,
  ).paint(canvas, size);
  return canvas.painted;
}
