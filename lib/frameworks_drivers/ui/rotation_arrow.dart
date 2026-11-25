import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:blindsolveit/entities/move.dart';
import 'package:blindsolveit/entities/written_move.dart';

/// La forma di una freccia che mostra il verso di una rotazione del cubo
/// intero, dentro un quadrato di lato [size].
///
/// Il disegno segue come si vede girare il cubo tenuto davanti a sé:
///
/// - `x` (gira come R): la faccia davanti sale, e la freccia è un arco
///   verticale con la punta in su; `x'` scende;
/// - `y` (gira come U): la faccia davanti va a sinistra, e la freccia è un
///   arco orizzontale con la punta a sinistra; `y'` va a destra;
/// - `z` (gira come F): il cubo gira come le lancette, e la freccia è un
///   cerchio quasi chiuso, orario; `z'` è antiorario.
///
/// Un mezzo giro si disegna come il giro orario.
///
/// La classe non disegna niente: dà i punti, in pixel logici, così si possono
/// controllare nei test, e [RotationArrowPainter] li disegna. Tutta la figura,
/// tratto e punta, sta al centro del quadrato.
final class RotationArrowShape {
  RotationArrowShape._(this.arc, this.direction, this.head);

  /// La forma della freccia per [rotation], in un quadrato di lato [size].
  factory RotationArrowShape(RotationMove rotation, double size) {
    final arc = _unitArc(rotation);
    final last = arc.last;
    final step = last - arc[arc.length - 2];
    final direction = step / step.distance;
    final side = Offset(-direction.dy, direction.dx);
    final head = [
      last + direction * _headLength,
      last + side * _headHalfWidth,
      last - side * _headHalfWidth,
    ];
    final all = [...arc, ...head];
    final xs = [for (final point in all) point.dx];
    final ys = [for (final point in all) point.dy];
    final shift = Offset(
      0.5 - (xs.reduce(math.min) + xs.reduce(math.max)) / 2,
      0.5 - (ys.reduce(math.min) + ys.reduce(math.max)) / 2,
    );
    return RotationArrowShape._(
      [for (final point in arc) (point + shift) * size],
      direction,
      [for (final point in head) (point + shift) * size],
    );
  }

  /// Quanti tratti ha l'arco: i punti sono uno in più.
  static const segments = 24;

  /// Quanto è lunga la punta, in parti del lato.
  static const _headLength = 0.18;

  /// Quanto è larga la punta, da un lato al centro, in parti del lato.
  static const _headHalfWidth = 0.11;

  /// I punti del tratto curvo, dalla coda alla punta, nel verso della
  /// rotazione.
  final List<Offset> arc;

  /// Il verso del tratto alla sua fine, come vettore di lunghezza 1: dove
  /// guarda la punta.
  final Offset direction;

  /// I tre vertici della punta: prima l'apice, davanti alla fine dell'arco, e
  /// poi i due vertici della base, ai lati della fine dell'arco.
  final List<Offset> head;

  /// L'arco del giro nel verso di `x`, `y` e `z`, nel quadrato di lato 1,
  /// prima del centraggio.
  static List<Offset> _forwardArc(RotationAxis axis) => switch (axis) {
    RotationAxis.x => _ellipse(0.30, 0.40, 45, -45),
    RotationAxis.y => _ellipse(0.40, 0.30, 45, 135),
    RotationAxis.z => _ellipse(0.32, 0.32, -60, 210),
  };

  /// L'arco di [rotation] nel quadrato di lato 1, prima del centraggio. Il
  /// giro opposto è lo specchio: in verticale per `x`, in orizzontale per `y`
  /// e `z`.
  static List<Offset> _unitArc(RotationMove rotation) {
    final forward = _forwardArc(rotation.axis);
    if (rotation.turn != Turn.counterclockwise) {
      return forward;
    }
    return switch (rotation.axis) {
      RotationAxis.x => [for (final p in forward) Offset(p.dx, 1 - p.dy)],
      _ => [for (final p in forward) Offset(1 - p.dx, p.dy)],
    };
  }

  /// I punti di un'ellisse di centro (0,5; 0,5) e semiassi [rx] e [ry], da
  /// [from] a [to] gradi. Gli angoli crescono in senso orario sullo schermo,
  /// con lo zero a destra.
  static List<Offset> _ellipse(double rx, double ry, double from, double to) {
    return [
      for (var i = 0; i <= segments; i++)
        _onEllipse(rx, ry, from + (to - from) * i / segments),
    ];
  }

  static Offset _onEllipse(double rx, double ry, double degrees) {
    final angle = degrees * math.pi / 180;
    return Offset(0.5 + rx * math.cos(angle), 0.5 + ry * math.sin(angle));
  }
}

/// Disegna la freccia di [rotation] con il colore [color]: un tratto con la
/// punta piena. La figura sta al centro del quadrato più grande che entra
/// nello spazio dato.
class RotationArrowPainter extends CustomPainter {
  const RotationArrowPainter({required this.rotation, required this.color});

  final RotationMove rotation;
  final Color color;

  /// Lo spessore del tratto, in parti del lato.
  static const _strokeFraction = 0.065;

  @override
  void paint(Canvas canvas, Size size) {
    final side = math.min(size.width, size.height);
    final shape = RotationArrowShape(rotation, side);
    final origin = Offset((size.width - side) / 2, (size.height - side) / 2);
    final line = Path()..moveTo(shape.arc.first.dx, shape.arc.first.dy);
    for (final point in shape.arc.skip(1)) {
      line.lineTo(point.dx, point.dy);
    }
    canvas
      ..translate(origin.dx, origin.dy)
      ..drawPath(
        line,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = side * _strokeFraction
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      )
      ..drawPath(Path()..addPolygon(shape.head, true), Paint()..color = color);
  }

  @override
  bool shouldRepaint(RotationArrowPainter oldDelegate) =>
      oldDelegate.rotation != rotation || oldDelegate.color != color;
}

/// La freccia che mostra il verso di [rotation], quadrata di lato [size].
///
/// Serve solo a chi vede: per chi legge lo schermo non dice niente (la
/// descrizione la dà il pulsante che la contiene). Se [color] manca usa quello
/// delle icone del pulsante, così segue anche il pulsante spento.
class RotationArrow extends StatelessWidget {
  const RotationArrow({
    required this.rotation,
    this.size = defaultSize,
    this.color,
    super.key,
  });

  /// Il lato predefinito, in pixel logici.
  static const defaultSize = 20.0;

  final RotationMove rotation;
  final double size;

  /// Il colore, o `null` per quello delle icone.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final resolved =
        color ??
        IconTheme.of(context).color ??
        Theme.of(context).colorScheme.onSurface;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: size,
        child: CustomPaint(
          painter: RotationArrowPainter(rotation: rotation, color: resolved),
        ),
      ),
    );
  }
}
