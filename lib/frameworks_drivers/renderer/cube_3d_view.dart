import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';

/// Il colore dello sticker [index] (da 0 a 8) della faccia in posizione
/// [position].
typedef StickerColor = Color Function(Face position, int index);

/// Disegna il cubo visto da [projection], con i colori dati da [stickerColor].
///
/// Disegna solo le facce rivolte verso la camera: sono quelle di un solido
/// convesso che non si coprono tra loro, quindi non serve ordinarle per
/// profondità. Ogni faccia è un quadrato del colore del corpo con sopra i nove
/// sticker. Il cubo sta al centro e si ingrandisce fino a riempire lo spazio.
class Cube3DPainter extends CustomPainter {
  const Cube3DPainter({required this.projection, required this.stickerColor});

  final CubeProjection projection;
  final StickerColor stickerColor;

  /// Il colore del corpo del cubo, che si vede nei bordi tra gli sticker.
  static const bodyColor = Color(0xFF1B1B1B);

  /// Quanto del lato più corto lo spazio il cubo occupa al massimo.
  static const _fill = 0.48;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit = _fill * math.min(size.width, size.height) / projection.extent;

    Path quad(List<Vec3> corners) {
      final points = [
        for (final corner in corners)
          center + projection.project(corner) * unit,
      ];
      return Path()..addPolygon(points, true);
    }

    for (final face in CubeModel3D.faces) {
      if (!projection.isFacing(face)) continue;
      canvas.drawPath(quad(face.bodyCorners), Paint()..color = bodyColor);
      for (var index = 0; index < 9; index++) {
        canvas.drawPath(
          quad(face.stickerCorners(index)),
          Paint()..color = stickerColor(face.position, index),
        );
      }
    }
  }

  @override
  bool shouldRepaint(Cube3DPainter oldDelegate) =>
      oldDelegate.projection != projection ||
      oldDelegate.stickerColor != stickerColor;
}

/// Il widget che mostra il cubo 3D: un quadrato grande quanto lo spazio
/// disponibile in larghezza.
class Cube3DView extends StatelessWidget {
  const Cube3DView({
    required this.projection,
    required this.stickerColor,
    super.key,
  });

  final CubeProjection projection;
  final StickerColor stickerColor;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: Cube3DPainter(
          projection: projection,
          stickerColor: stickerColor,
        ),
      ),
    );
  }
}
