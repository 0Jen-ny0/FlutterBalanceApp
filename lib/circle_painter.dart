import 'package:flutter/material.dart';

class CirclePainter extends CustomPainter {
  final double dotX;
  final double dotY;
  final double threshold1;
  final double threshold2;

  CirclePainter({
    required this.dotX,
    required this.dotY,
    required this.threshold1,
    required this.threshold2,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final Paint outerCirclePaint = Paint()
      ..color = Colors.red.shade100 // Light red color for outer circle
      ..style = PaintingStyle.fill;

    final Paint innerCirclePaint = Paint()
      ..color = Colors.green.shade100 // Light green color for inner circle
      ..style = PaintingStyle.fill;

    final Paint borderPaint = Paint()
      ..color = Colors.grey.shade700
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.0;

    final Paint dotPaint = Paint()
      ..color = Colors.blue
      ..style = PaintingStyle.fill;

    // Draw the outer circle
    final double outerRadius = size.width / 2;
    final Offset center = Offset(size.width / 2, size.height / 2);
    canvas.drawCircle(center, outerRadius, outerCirclePaint);

    // Calculate the inner circle's radius
    double innerRadius1 = (threshold1 / 90.0) * outerRadius;

    // Draw the inner circle
    canvas.drawCircle(center, innerRadius1, innerCirclePaint);

    // Draw the border around the outer circle
    canvas.drawCircle(center, outerRadius, borderPaint);

    // Calculate the dot position
    // Clamp dotX and dotY to the range [-1, 1]
    double clampedDotX = dotX.clamp(-1.0, 1.0);
    double clampedDotY = dotY.clamp(-1.0, 1.0);

    // Map dotX and dotY from [-1, 1] to the circle's coordinate system
    double dotPosX = center.dx + clampedDotX * outerRadius;
    double dotPosY = center.dy - clampedDotY * outerRadius; // Negative because canvas Y increases downward

    // Draw the dot
    double dotRadius = size.width * 0.03; // Adjust the multiplier as needed
    canvas.drawCircle(Offset(dotPosX, dotPosY), dotRadius, dotPaint);
  }

  @override
  bool shouldRepaint(CirclePainter oldDelegate) {
    return oldDelegate.dotX != dotX ||
        oldDelegate.dotY != dotY ||
        oldDelegate.threshold1 != threshold1;
        oldDelegate.threshold2 != threshold2;
  }

}