import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_projection.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_rotation_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

/// Il colore dello sticker [index] (da 0 a 8) della faccia in posizione
/// [position].
typedef StickerColor = Color Function(Face position, int index);

/// Disegna il cubo visto da [projection], con i colori dati da [stickerColor].
///
/// Cubo fermo: disegna solo le facce rivolte verso la camera. Sono quelle di un
/// solido convesso che non si coprono tra loro, quindi non serve ordinarle per
/// profondità. Ogni faccia è un quadrato del colore del corpo con sopra i nove
/// sticker.
///
/// Con [turn] uno strato è a metà giro e il cubo non è più convesso. Si divide
/// in due solidi convessi, lo strato che gira e il resto, separati da un piano
/// (vedi [LayerTurn.surfaces]): si disegna prima il solido dalla parte opposta
/// della camera rispetto a quel piano, perché non può coprire l'altro, e dentro
/// ogni solido, come prima, solo i pannelli rivolti verso la camera. I colori
/// sono quelli del cubo prima della mossa: gli sticker dello strato li portano
/// con sé.
///
/// Con [rotation] è tutto il cubo a girare. Resta un solido convesso, quindi si
/// disegnano i pannelli rivolti verso la camera, come a cubo fermo ma nella
/// posizione girata. I colori sono quelli di prima della rotazione: gli sticker
/// si muovono insieme al cubo. Una mossa e una rotazione non girano insieme.
///
/// Il cubo sta al centro e si ingrandisce fino a riempire lo spazio: la misura
/// è la stessa con il cubo fermo e con uno strato a metà giro, perché si basa
/// su [CubeProjection.turnExtent].
class Cube3DPainter extends CustomPainter {
  const Cube3DPainter({
    required this.projection,
    required this.stickerColor,
    this.turn,
    this.rotation,
  }) : assert(turn == null || rotation == null);

  final CubeProjection projection;
  final StickerColor stickerColor;

  /// Lo strato che gira, a che punto è. Senza, il cubo è fermo.
  final LayerTurn? turn;

  /// Il cubo intero che gira, a che punto è. Senza, il cubo non gira tutto
  /// insieme.
  final CubeRotation3D? rotation;

  /// Il colore del corpo del cubo, che si vede nei bordi tra gli sticker.
  static const bodyColor = Color(0xFF1B1B1B);

  /// Quanto del lato più corto lo spazio il cubo occupa al massimo.
  static const _fill = 0.48;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final unit =
        _fill * math.min(size.width, size.height) / projection.turnExtent;

    void drawQuad(List<Vec3> corners, Color color) {
      final points = [
        for (final corner in corners)
          center + projection.project(corner) * unit,
      ];
      final path = Path()..addPolygon(points, true);
      canvas.drawPath(path, Paint()..color = color);
    }

    void drawPanel(TurnPanel panel) {
      if (!projection.isFacingCamera(panel.center, panel.normal)) return;
      drawQuad(panel.bodyCorners, bodyColor);
      for (final sticker in panel.stickers) {
        drawQuad(
          sticker.corners,
          stickerColor(sticker.position, sticker.index),
        );
      }
    }

    final turning = rotation;
    if (turning != null) {
      turning.panels().forEach(drawPanel);
      return;
    }

    final current = turn;
    if (current == null) {
      for (final face in CubeModel3D.faces) {
        if (!projection.isFacing(face)) continue;
        drawQuad(face.bodyCorners, bodyColor);
        for (var index = 0; index < 9; index++) {
          drawQuad(
            face.stickerCorners(index),
            stickerColor(face.position, index),
          );
        }
      }
      return;
    }

    final surfaces = current.surfaces();
    // Il piano che separa i due solidi sta a 0,5 dal centro, dalla parte dello
    // strato: lo strato è più vicino alla camera se questa sta oltre il piano.
    final layerIsNearer =
        current.side * current.along(projection.cameraPosition) > 0.5;
    final (first, second) = layerIsNearer
        ? (surfaces.rest, surfaces.layer)
        : (surfaces.layer, surfaces.rest);
    first.forEach(drawPanel);
    second.forEach(drawPanel);
  }

  @override
  bool shouldRepaint(Cube3DPainter oldDelegate) =>
      oldDelegate.projection != projection ||
      oldDelegate.stickerColor != stickerColor ||
      oldDelegate.turn != turn ||
      oldDelegate.rotation != rotation;
}

/// Il widget che mostra il cubo 3D: un quadrato grande quanto lo spazio
/// disponibile in larghezza.
class Cube3DView extends StatelessWidget {
  const Cube3DView({
    required this.projection,
    required this.stickerColor,
    this.turn,
    this.rotation,
    super.key,
  });

  final CubeProjection projection;
  final StickerColor stickerColor;

  /// Lo strato che gira, a che punto è. Senza, il cubo è fermo.
  final LayerTurn? turn;

  /// Il cubo intero che gira, a che punto è. Senza, il cubo non gira tutto
  /// insieme.
  final CubeRotation3D? rotation;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: CustomPaint(
        painter: Cube3DPainter(
          projection: projection,
          stickerColor: stickerColor,
          turn: turn,
          rotation: rotation,
        ),
      ),
    );
  }
}
