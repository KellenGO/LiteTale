import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:wild/models/reader_mark.dart';

/// Draw within the selected line box, so page clipping and wrapping stay intact.
void paintReaderMark(
  Canvas canvas,
  Rect rect,
  ReaderMarkStyle style,
  Color color, {
  bool overText = false,
}) {
  if (rect.isEmpty) return;
  final paint = Paint()..color = color;
  if (style == ReaderMarkStyle.highlight) {
    paint.color = color.withValues(alpha: overText ? .32 : .48);
    canvas.drawRRect(RRect.fromRectAndRadius(rect, const Radius.circular(3)), paint);
    return;
  }
  final width = math.min(rect.width, (rect.height * .067).clamp(1.4, 2.4));
  final left = rect.left + width / 2;
  final right = rect.right - width / 2;
  final bottom = rect.bottom - width / 2;
  paint
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeCap = StrokeCap.round;
  if (style == ReaderMarkStyle.underline || right - left < 3) {
    canvas.drawLine(Offset(left, bottom), Offset(right, bottom), paint);
    return;
  }
  // Fit whole cycles into each fragment. The ends never overshoot a short word.
  final cycles = math.max(1, ((right - left) / (width * 5)).round());
  final step = (right - left) / (cycles * 2);
  final amplitude = math.min(width * .75, step * .45);
  final mid = bottom - amplitude;
  final path = Path()..moveTo(left, mid);
  for (var i = 0; i < cycles * 2; i++) {
    path.quadraticBezierTo(left + (i + .5) * step,
        mid + (i.isEven ? -2 : 2) * amplitude, left + (i + 1) * step, mid);
  }
  canvas.drawPath(path, paint);
}
