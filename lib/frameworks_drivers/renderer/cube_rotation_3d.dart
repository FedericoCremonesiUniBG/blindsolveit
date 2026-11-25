import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'package:blindsolveit/entities/written_move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_turn_3d.dart';

/// La rotazione del cubo intero vista come movimento nello spazio.
///
/// [rotations] sono le rotazioni del cubo intero (x gira come R, y come U, z
/// come F), una dopo l'altra, attorno agli assi fissi dell'utente: x verso
/// destra, y verso l'alto, z verso di lui. [progress] dice a che punto è il
/// movimento, da 0 (cubo fermo com'era) a 1 (cubo girato di tutte le
/// rotazioni).
///
/// Le rotazioni si fondono in un movimento solo: il cubo gira di un angolo
/// solo attorno a un asse solo, il più corto tra quelli che portano il cubo
/// dov'è alla fine. Per una rotazione sola è la rotazione stessa. Per due
/// (per esempio `x` e poi `y`) è un asse di mezzo, e il cubo gira di 120 gradi
/// attorno a una diagonale, oppure di 180 gradi attorno al mezzo di uno
/// spigolo. A metà [progress] il cubo ha fatto metà dell'angolo.
///
/// Un quarto di giro è quello che disegna [LayerTurn] per una mossa di faccia:
/// il verso di `x` è quello di `R`, e così per `y` con `U` e per `z` con `F`.
final class CubeRotation3D {
  CubeRotation3D(List<RotationMove> rotations, this.progress)
    : rotations = List<RotationMove>.unmodifiable(rotations);

  /// Le rotazioni del cubo intero, una dopo l'altra.
  final List<RotationMove> rotations;

  /// A che punto è il movimento, da 0 a 1.
  final double progress;

  /// L'asse e l'angolo del movimento intero: `axis` è un vettore di lunghezza
  /// 1 e `angle` va da 0 a pi greco, in radianti, con la regola della mano
  /// destra. Senza rotazioni (o con rotazioni che si annullano) l'angolo è 0.
  late final ({Vec3 axis, double angle}) net = netRotation(rotations);

  /// Dove si trova [point] a questo punto del movimento. Vale anche per un
  /// vettore, perché la rotazione è attorno all'origine.
  Vec3 rotate(Vec3 point) {
    final (:axis, :angle) = net;
    final turned = progress * angle;
    final cos = math.cos(turned);
    final sin = math.sin(turned);
    final along = axis.dot(point) * (1 - cos);
    final cross = Vec3(
      axis.y * point.z - axis.z * point.y,
      axis.z * point.x - axis.x * point.z,
      axis.x * point.y - axis.y * point.x,
    );
    return point.scaled(cos) + cross.scaled(sin) + axis.scaled(along);
  }

  /// I sei pannelli del cubo (una faccia ciascuno, con i suoi nove sticker) a
  /// questo punto del movimento. Il cubo è un solido convesso e si muove tutto
  /// insieme, quindi i pannelli rivolti alla camera non si coprono tra loro.
  List<TurnPanel> panels() => [
    for (final face in CubeModel3D.faces)
      TurnPanel(
        center: face.center,
        normal: face.normal,
        bodyCorners: face.bodyCorners,
        stickers: [
          for (var index = 0; index < 9; index++)
            TurnSticker(face.position, index, face.stickerCorners(index)),
        ],
      ).transformed(rotate),
  ];

  /// L'angolo con cui gira il cubo per una rotazione di [rotation], in
  /// radianti, attorno all'asse positivo (regola della mano destra): meno un
  /// quarto di giro per `x`, `y` e `z`, perché come R, U e F girano in senso
  /// orario guardando la faccia dalla parte positiva dell'asse.
  static double angleOf(RotationMove rotation) =>
      -rotation.turn.quarters * math.pi / 2;

  /// L'asse e l'angolo del movimento che fa le [rotations] una dopo l'altra
  /// attorno agli assi fissi. L'angolo va da 0 a pi greco.
  static ({Vec3 axis, double angle}) netRotation(List<RotationMove> rotations) {
    Vec3 image(Vec3 point) {
      var moved = point;
      for (final rotation in rotations) {
        moved = LayerTurn.rotateAbout(
          rotation.axis.index,
          angleOf(rotation),
          moved,
        );
      }
      return moved;
    }

    // Le colonne della matrice della rotazione: dove vanno i tre assi.
    final x = image(const Vec3(1, 0, 0));
    final y = image(const Vec3(0, 1, 0));
    final z = image(const Vec3(0, 0, 1));
    final cos = ((x.x + y.y + z.z - 1) / 2).clamp(-1.0, 1.0);
    final angle = math.acos(cos);
    if (angle < _flat) {
      return (axis: const Vec3(0, 0, 1), angle: 0);
    }
    if (angle > math.pi - _flat) {
      // Mezzo giro: la matrice è simmetrica e vale 2 n nT - 1, quindi dalla
      // colonna con la diagonale più grande si ricava l'asse n.
      final axis = _halfTurnAxis(x, y, z);
      return (axis: axis, angle: math.pi);
    }
    final sin = math.sin(angle);
    final axis = Vec3(
      (y.z - z.y) / (2 * sin),
      (z.x - x.z) / (2 * sin),
      (x.y - y.x) / (2 * sin),
    );
    return (axis: axis, angle: angle);
  }

  /// Sotto questo angolo, in radianti, una rotazione conta come nessuna; a
  /// meno di tanto da pi greco conta come un mezzo giro.
  static const _flat = 1e-6;

  /// L'asse di un mezzo giro, dalle colonne [x], [y] e [z] della sua matrice,
  /// con la componente più grande positiva.
  static Vec3 _halfTurnAxis(Vec3 x, Vec3 y, Vec3 z) {
    final xx = (x.x + 1) / 2;
    final yy = (y.y + 1) / 2;
    final zz = (z.z + 1) / 2;
    if (xx >= yy && xx >= zz) {
      final nx = math.sqrt(xx);
      return Vec3(nx, y.x / (2 * nx), z.x / (2 * nx));
    }
    if (yy >= zz) {
      final ny = math.sqrt(yy);
      return Vec3(y.x / (2 * ny), ny, z.y / (2 * ny));
    }
    final nz = math.sqrt(zz);
    return Vec3(z.x / (2 * nz), z.y / (2 * nz), nz);
  }

  @override
  bool operator ==(Object other) =>
      other is CubeRotation3D &&
      other.progress == progress &&
      listEquals(other.rotations, rotations);

  @override
  int get hashCode => Object.hash(Object.hashAll(rotations), progress);

  @override
  String toString() => 'CubeRotation3D(${rotations.join(' ')}, $progress)';
}
