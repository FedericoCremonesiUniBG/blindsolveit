import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Un contorno tratteggiato con gli angoli arrotondati attorno a [child].
///
/// Nella Guida (card #77) segna le voci che mostrano una schermata
/// dell'app, perché non si scambino per le sezioni vere.
class DashedOutline extends StatelessWidget {
  const DashedOutline({
    required this.child,
    this.radius = 12,
    this.color,
    super.key,
  });

  final Widget child;

  /// Il raggio degli angoli: quello della forma che il contenuto riempie, se
  /// ne ha una.
  final double radius;

  /// Il colore del contorno; senza, quello dei contorni del tema.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    return CustomPaint(
      foregroundPainter: DashedOutlinePainter(
        color: color ?? Theme.of(context).colorScheme.outline,
        radius: radius,
      ),
      child: child,
    );
  }
}

/// Disegna il contorno tratteggiato di un rettangolo con gli angoli
/// arrotondati, dentro l'area che gli viene data.
class DashedOutlinePainter extends CustomPainter {
  const DashedOutlinePainter({required this.color, required this.radius});

  /// Lo spessore del tratto.
  static const double strokeWidth = 1.5;

  /// La lunghezza di un trattino e quella dello spazio tra due trattini.
  static const double dashLength = 6;
  static const double gapLength = 4;

  final Color color;
  final double radius;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.width <= strokeWidth || size.height <= strokeWidth) {
      return;
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth;
    final rect = Rect.fromLTWH(
      strokeWidth / 2,
      strokeWidth / 2,
      size.width - strokeWidth,
      size.height - strokeWidth,
    );
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius(rect, Radius.circular(radius)));
    for (final metric in outline.computeMetrics()) {
      for (final (start, end) in dashesOf(metric.length)) {
        canvas.drawPath(metric.extractPath(start, end), paint);
      }
    }
  }

  /// Dove stanno i trattini lungo un tratto lungo [length]: ognuno parte
  /// [dashLength] più [gapLength] dopo il precedente, e l'ultimo si ferma alla
  /// fine del tratto.
  static List<(double, double)> dashesOf(double length) => [
    for (var start = 0.0; start < length; start += dashLength + gapLength)
      (start, math.min(start + dashLength, length)),
  ];

  @override
  bool shouldRepaint(DashedOutlinePainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.radius != radius;
}
