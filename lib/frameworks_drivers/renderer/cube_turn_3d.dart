import 'dart:math' as math;

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/frameworks_drivers/renderer/cube_model_3d.dart';

/// Uno sticker di un [TurnPanel]: la casella [index] (da 0 a 8) della faccia in
/// posizione [position] e i suoi quattro vertici.
final class TurnSticker {
  const TurnSticker(this.position, this.index, this.corners);

  final Face position;
  final int index;
  final List<Vec3> corners;
}

/// Un pezzo della superficie del cubo che si muove tutto insieme: un
/// rettangolo del colore del corpo con sopra i suoi sticker (può non averne).
///
/// Tutti i pannelli sono piani, quindi basta un punto del piano ([center]) e la
/// normale che esce dal cubo per sapere se la camera li vede da fuori.
final class TurnPanel {
  const TurnPanel({
    required this.center,
    required this.normal,
    required this.bodyCorners,
    required this.stickers,
  });

  final Vec3 center;
  final Vec3 normal;
  final List<Vec3> bodyCorners;
  final List<TurnSticker> stickers;

  /// Lo stesso pannello dopo [move] applicata a ogni punto e a ogni vettore.
  TurnPanel transformed(Vec3 Function(Vec3) move) => TurnPanel(
    center: move(center),
    normal: move(normal),
    bodyCorners: [for (final corner in bodyCorners) move(corner)],
    stickers: [
      for (final sticker in stickers)
        TurnSticker(sticker.position, sticker.index, [
          for (final corner in sticker.corners) move(corner),
        ]),
    ],
  );
}

/// I pannelli del cubo durante un giro: quelli dello strato che gira, già
/// ruotati, e quelli del resto del cubo, fermi.
typedef TurnedSurfaces = ({List<TurnPanel> layer, List<TurnPanel> rest});

/// Il giro di una faccia visto come movimento nello spazio del cubo.
///
/// [move] è la mossa e [progress] a che punto è, da 0 (strato fermo) a 1 (mossa
/// compiuta). Gira lo strato esterno della faccia della mossa, attorno
/// all'asse che passa per i due centri: l'asse x per R e L, y per U e D, z per
/// F e B. Il giro dura quanto dice la mossa: un quarto di giro (90 gradi) per
/// `R`, `R'`, un mezzo giro per `R2`, nel verso visto dalla faccia stessa.
final class LayerTurn {
  const LayerTurn(this.move, this.progress);

  final Move move;
  final double progress;

  static const _axes = [Vec3(1, 0, 0), Vec3(0, 1, 0), Vec3(0, 0, 1)];

  /// L'asse del giro: 0 per x (R e L), 1 per y (U e D), 2 per z (F e B).
  int get axis => switch (move.face) {
    Face.right || Face.left => 0,
    Face.up || Face.down => 1,
    Face.front || Face.back => 2,
  };

  /// Da che parte dell'asse sta lo strato che gira: 1 dalla parte positiva (le
  /// facce R, U e F), -1 da quella negativa (L, D e B).
  int get side => switch (move.face) {
    Face.up || Face.right || Face.front => 1,
    Face.down || Face.left || Face.back => -1,
  };

  /// L'angolo del giro intero, in radianti, attorno all'asse positivo (la
  /// regola della mano destra: positivo è antiorario visto dalla punta
  /// dell'asse). Il giro orario visto dalla faccia della mossa è negativo per
  /// le facce dalla parte positiva e positivo per le altre.
  double get fullAngle {
    final quarters = switch (move.turn) {
      Turn.clockwise => 1,
      Turn.half => 2,
      Turn.counterclockwise => -1,
    };
    return -side * quarters * math.pi / 2;
  }

  /// L'angolo a questo punto del giro, in radianti.
  double get angle => progress * fullAngle;

  /// La coordinata di [point] lungo l'asse del giro.
  double along(Vec3 point) => switch (axis) {
    0 => point.x,
    1 => point.y,
    _ => point.z,
  };

  /// [point] dopo il giro di [angle] radianti attorno all'asse [axis] (0 per
  /// x, 1 per y, 2 per z), nel verso della regola della mano destra. Vale anche
  /// per un vettore, perché la rotazione è attorno all'origine.
  static Vec3 rotateAbout(int axis, double angle, Vec3 point) {
    final cos = math.cos(angle);
    final sin = math.sin(angle);
    return switch (axis) {
      0 => Vec3(
        point.x,
        point.y * cos - point.z * sin,
        point.y * sin + point.z * cos,
      ),
      1 => Vec3(
        point.x * cos + point.z * sin,
        point.y,
        -point.x * sin + point.z * cos,
      ),
      _ => Vec3(
        point.x * cos - point.y * sin,
        point.x * sin + point.y * cos,
        point.z,
      ),
    };
  }

  /// Dove si trova a questo punto del giro [point], un punto dello strato che
  /// gira.
  Vec3 rotate(Vec3 point) => rotateAbout(axis, angle, point);

  /// I pannelli del cubo a questo punto del giro.
  ///
  /// Il cubo si divide in due solidi convessi, separati dal piano a 0,5 dal
  /// centro lungo l'asse: lo strato che gira (3x3x1) e il resto (3x3x2). Ogni
  /// solido ha sei pannelli: la faccia 3x3 sull'asse, il taglio 3x3 sul piano
  /// di separazione (solo corpo, senza sticker) e le quattro facce laterali,
  /// dove lo strato ha una striscia di tre caselle e il resto una di sei.
  TurnedSurfaces surfaces() {
    final lead = _axes[axis];
    final layer = <TurnPanel>[];
    final rest = <TurnPanel>[];

    for (final face in CubeModel3D.faces) {
      if (along(face.normal) != 0) {
        // Una delle due facce che l'asse attraversa: intera, da una parte sola.
        final target = along(face.normal).round() == side ? layer : rest;
        target.add(
          _panel(
            face,
            center: face.center,
            body: face.bodyCorners,
            indexes: [for (var i = 0; i < 9; i++) i],
          ),
        );
        continue;
      }
      // Una faccia laterale: la striscia dello strato e il resto.
      final cross = along(face.columnAxis) != 0
          ? face.rowAxis
          : face.columnAxis;
      for (final inLayer in const [true, false]) {
        final (low, high) = _span(inLayer: inLayer);
        final center = face.center + lead.scaled((low + high) / 2);
        (inLayer ? layer : rest).add(
          _panel(
            face,
            center: center,
            body: _rectangle(center, lead, (high - low) / 2, cross, 1.5),
            indexes: [
              for (var i = 0; i < 9; i++)
                if ((along(face.cellCenter(i)).round() == side) == inLayer) i,
            ],
          ),
        );
      }
    }

    // I due tagli, sul piano di separazione.
    final others = [
      for (var i = 0; i < 3; i++)
        if (i != axis) _axes[i],
    ];
    final cutCenter = lead.scaled(0.5 * side);
    final cutBody = _rectangle(cutCenter, others[0], 1.5, others[1], 1.5);
    layer.add(
      TurnPanel(
        center: cutCenter,
        normal: lead.scaled(-side),
        bodyCorners: cutBody,
        stickers: const [],
      ),
    );
    rest.add(
      TurnPanel(
        center: cutCenter,
        normal: lead.scaled(side),
        bodyCorners: cutBody,
        stickers: const [],
      ),
    );

    return (
      layer: [for (final panel in layer) panel.transformed(rotate)],
      rest: rest,
    );
  }

  /// Gli estremi lungo l'asse, in ordine crescente, dello strato che gira
  /// (3x3x1) se [inLayer] è vero e del resto del cubo (3x3x2) altrimenti.
  (double, double) _span({required bool inLayer}) {
    final cut = 0.5 * side;
    final outer = 1.5 * side;
    final (a, b) = inLayer ? (cut, outer) : (-outer, cut);
    return a < b ? (a, b) : (b, a);
  }

  /// Il pannello della faccia [face] con le caselle [indexes], il corpo [body]
  /// e [center] come punto del piano.
  static TurnPanel _panel(
    CubeFace3D face, {
    required Vec3 center,
    required List<Vec3> body,
    required List<int> indexes,
  }) => TurnPanel(
    center: center,
    normal: face.normal,
    bodyCorners: body,
    stickers: [
      for (final index in indexes)
        TurnSticker(face.position, index, face.stickerCorners(index)),
    ],
  );

  /// I vertici del rettangolo di centro [center], con mezzo lato [halfA] nella
  /// direzione [a] e [halfB] nella direzione [b].
  static List<Vec3> _rectangle(
    Vec3 center,
    Vec3 a,
    double halfA,
    Vec3 b,
    double halfB,
  ) {
    final stepA = a.scaled(halfA);
    final stepB = b.scaled(halfB);
    return [
      center - stepA - stepB,
      center + stepA - stepB,
      center + stepA + stepB,
      center - stepA + stepB,
    ];
  }

  @override
  bool operator ==(Object other) =>
      other is LayerTurn && other.move == move && other.progress == progress;

  @override
  int get hashCode => Object.hash(move, progress);

  @override
  String toString() => 'LayerTurn($move, $progress)';
}
