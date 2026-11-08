import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

/// Come si guarda il cubo: dove sta la camera e la prospettiva.
///
/// La camera guarda sempre il centro del cubo. Con [azimuthDegrees] 0 e
/// [elevationDegrees] 0 vede solo la faccia F; aumentando l'azimut la vista
/// gira verso destra e la faccia R compare, aumentando l'elevazione la vista
/// sale e compare U. I valori predefiniti mostrano U, F e R.
///
/// La vista ha le coordinate di un osservatore: x verso destra, y verso
/// l'alto e z verso di lui. La prospettiva ingrandisce ciò che è più vicino
/// alla camera, posta a [distance] dal centro.
class CubeProjection {
  CubeProjection({
    this.azimuthDegrees = 30,
    this.elevationDegrees = 25,
    this.distance = 9,
  }) : _view = Matrix4.rotationX(elevationDegrees * math.pi / 180)
           .multiplied(Matrix4.rotationY(-azimuthDegrees * math.pi / 180));

  /// Di quanto la vista gira verso destra, in gradi.
  final double azimuthDegrees;

  /// Di quanto la vista sale, in gradi.
  final double elevationDegrees;

  /// La distanza della camera dal centro del cubo, in lati di casella.
  final double distance;

  /// Prima il cubo gira attorno a y, poi si inclina attorno a x.
  final Matrix4 _view;

  /// [point] nelle coordinate dell'osservatore, prima della prospettiva.
  Vec3 toView(Vec3 point) {
    // Matrix4 tiene i valori per colonne: l'elemento di riga r e colonna c sta
    // in posizione 4 * c + r.
    final m = _view.storage;
    return Vec3(
      m[0] * point.x + m[4] * point.y + m[8] * point.z,
      m[1] * point.x + m[5] * point.y + m[9] * point.z,
      m[2] * point.x + m[6] * point.y + m[10] * point.z,
    );
  }

  /// Dove cade [point] sullo schermo, rispetto al centro del cubo: x verso
  /// destra e y verso il basso, in lati di casella.
  Offset project(Vec3 point) {
    final view = toView(point);
    final scale = distance / (distance - view.z);
    return Offset(view.x * scale, -view.y * scale);
  }

  /// Dove sta la camera nello spazio del cubo, a [distance] dal centro.
  ///
  /// La vista è una rotazione, quindi la sua inversa è la trasposta: la camera,
  /// che nella vista sta in (0, 0, [distance]), è la terza riga della matrice
  /// per [distance].
  Vec3 get cameraPosition {
    final m = _view.storage;
    return Vec3(m[2], m[6], m[10]).scaled(distance);
  }

  /// Se la camera vede da fuori il piano che passa per [center] e ha la normale
  /// [normal], che esce dal cubo. Un piano che guarda altrove è nascosto dal
  /// resto del cubo e non si disegna.
  bool isFacingCamera(Vec3 center, Vec3 normal) {
    final toCamera = Vec3(0, 0, distance) - toView(center);
    return toView(normal).dot(toCamera) > 0;
  }

  /// Se la camera vede [face] da fuori.
  bool isFacing(CubeFace3D face) => isFacingCamera(face.center, face.normal);

  /// La distanza massima dal centro dello schermo, in orizzontale o in
  /// verticale, a cui arriva un vertice del cubo. Serve a ingrandire il disegno
  /// fino a riempire lo spazio senza uscirne, da qualunque parte si guardi.
  double get extent {
    var largest = 0.0;
    for (final x in const [-1.5, 1.5]) {
      for (final y in const [-1.5, 1.5]) {
        for (final z in const [-1.5, 1.5]) {
          final p = project(Vec3(x, y, z));
          largest = math.max(largest, math.max(p.dx.abs(), p.dy.abs()));
        }
      }
    }
    return largest;
  }

  /// Come [extent], ma per il cubo mentre uno strato gira: la distanza massima
  /// dal centro dello schermo, in orizzontale o in verticale, a cui arriva un
  /// vertice dello strato in qualunque punto del giro (a metà i vertici dello
  /// strato escono dal cubo). È maggiore o uguale a [extent]. Il disegno si
  /// ingrandisce su questa distanza, così il cubo ha sempre la stessa
  /// grandezza, fermo o in movimento, e non esce dallo spazio.
  ///
  /// Si cerca il massimo su un giro intero a passi di un grado, per ognuno dei
  /// tre assi: il massimo vero è più grande di meno di un decimillesimo.
  late final double turnExtent = _turnExtent();

  double _turnExtent() {
    var largest = 0.0;
    for (var axis = 0; axis < 3; axis++) {
      for (final along in const [-1.5, -0.5, 0.5, 1.5]) {
        for (final first in const [-1.5, 1.5]) {
          for (final second in const [-1.5, 1.5]) {
            final vertex = switch (axis) {
              0 => Vec3(along, first, second),
              1 => Vec3(first, along, second),
              _ => Vec3(first, second, along),
            };
            for (var degrees = 0; degrees < 360; degrees++) {
              final turned = LayerTurn.rotateAbout(
                axis,
                degrees * math.pi / 180,
                vertex,
              );
              final p = project(turned);
              largest = math.max(largest, math.max(p.dx.abs(), p.dy.abs()));
            }
          }
        }
      }
    }
    return largest;
  }

  @override
  bool operator ==(Object other) =>
      other is CubeProjection &&
      other.azimuthDegrees == azimuthDegrees &&
      other.elevationDegrees == elevationDegrees &&
      other.distance == distance;

  @override
  int get hashCode => Object.hash(azimuthDegrees, elevationDegrees, distance);
}
