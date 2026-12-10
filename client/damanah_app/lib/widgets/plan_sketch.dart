import 'dart:ui' as ui;
import 'package:material_ui/material_ui.dart';

import '../i18n/i18n.dart';
import '../theme/tokens.dart';

/// A floor plan drawn in hairlines, with dimension lines, that draws itself once.
/// One room is filled with the accent: the part that is being priced.
/// Single CustomPaint inside a RepaintBoundary, so only this layer repaints.
class PlanSketch extends StatefulWidget {
  const PlanSketch({super.key, this.animate = true});
  final bool animate;

  @override
  State<PlanSketch> createState() => _PlanSketchState();
}

class _PlanSketchState extends State<PlanSketch> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
    value: widget.animate ? 0 : 1,
  );

  @override
  void initState() {
    super.initState();
    if (widget.animate) _c.forward();
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return RepaintBoundary(
      child: CustomPaint(
        painter: _PlanPainter(CurvedAnimation(parent: _c, curve: DMotion.curve), tr('Living  63 m²')),
        size: Size.infinite,
      ),
    );
  }
}

class _PlanPainter extends CustomPainter {
  _PlanPainter(this.t, this.living) : super(repaint: t);
  final String living;
  final Animation<double> t;

  // Plan in metres: 20 x 12 house.
  static const _w = 20.0;
  static const _h = 12.0;

  @override
  void paint(Canvas canvas, Size size) {
    const pad = 36.0;
    final scale = ((size.width - pad * 2) / _w).clamp(0.0, (size.height - pad * 2) / _h);
    final ox = (size.width - _w * scale) / 2;
    final oy = (size.height - _h * scale) / 2;
    Offset p(double x, double y) => Offset(ox + x * scale, oy + y * scale);

    final v = t.value;

    // Faint drawing grid (1 m)
    final grid = Paint()
      ..color = DColors.text.withValues(alpha: 0.035)
      ..strokeWidth = 1;
    for (double x = 0; x <= _w; x += 1) {
      canvas.drawLine(p(x, 0), p(x, _h), grid);
    }
    for (double y = 0; y <= _h; y += 1) {
      canvas.drawLine(p(0, y), p(_w, y), grid);
    }

    // Highlighted room (living room), fades in after the walls
    final roomT = ((v - 0.55) / 0.45).clamp(0.0, 1.0);
    if (roomT > 0) {
      final room = Rect.fromPoints(p(0, 0), p(9, 7));
      canvas.drawRect(room, Paint()..color = DColors.accent.withValues(alpha: 0.10 * roomT));
      final tp = TextPainter(
        text: TextSpan(
          text: living,
          style: TextStyle(
            fontFamily: DFonts.mono,
            fontSize: 11,
            color: DColors.accent.withValues(alpha: roomT),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, room.center - Offset(tp.width / 2, tp.height / 2));
    }

    // Walls: outer shell thick, partitions thin. Drawn progressively.
    final outer = Path()..addRect(Rect.fromPoints(p(0, 0), p(_w, _h)));
    final inner = Path()
      ..moveTo(p(9, 0).dx, p(9, 0).dy)
      ..lineTo(p(9, 5.6).dx, p(9, 5.6).dy)
      ..moveTo(p(9, 7).dx, p(9, 7).dy)
      ..lineTo(p(9, 12).dx, p(9, 12).dy)
      ..moveTo(p(0, 7).dx, p(0, 7).dy)
      ..lineTo(p(4, 7).dx, p(4, 7).dy)
      ..moveTo(p(5.2, 7).dx, p(5.2, 7).dy)
      ..lineTo(p(9, 7).dx, p(9, 7).dy)
      ..moveTo(p(9, 6).dx, p(9, 6).dy)
      ..lineTo(p(14.5, 6).dx, p(14.5, 6).dy)
      ..moveTo(p(15.7, 6).dx, p(15.7, 6).dy)
      ..lineTo(p(20, 6).dx, p(20, 6).dy)
      ..moveTo(p(14, 6).dx, p(14, 6).dy)
      ..lineTo(p(14, 12).dx, p(14, 12).dy)
      ..moveTo(p(14, 0).dx, p(14, 0).dy)
      ..lineTo(p(14, 3.6).dx, p(14, 3.6).dy);

    final wallOuter = Paint()
      ..color = DColors.text.withValues(alpha: 0.85)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.4
      ..strokeCap = StrokeCap.square;
    final wallInner = Paint()
      ..color = DColors.text.withValues(alpha: 0.55)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.4;

    _drawPartial(canvas, outer, wallOuter, (v / 0.5).clamp(0.0, 1.0));
    _drawPartial(canvas, inner, wallInner, ((v - 0.2) / 0.5).clamp(0.0, 1.0));

    // Door swings and windows appear with the room
    if (roomT > 0) {
      final thin = Paint()
        ..color = DColors.textMuted.withValues(alpha: roomT)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1;
      void door(Offset hinge, double r, double start) {
        canvas.drawArc(Rect.fromCircle(center: hinge, radius: r), start, 1.5708, false, thin);
      }

      door(p(4, 7), 1.2 * scale, -1.5708);
      door(p(14.5, 6), 1.2 * scale, 0);
      final win = Paint()
        ..color = DColors.bg
        ..strokeWidth = 2.4;
      final winLine = Paint()
        ..color = DColors.textSecondary.withValues(alpha: roomT)
        ..strokeWidth = 1;
      for (final xs in [
        [2.0, 5.5],
        [11.0, 13.0],
        [16.0, 18.5]
      ]) {
        canvas.drawLine(p(xs[0], 0), p(xs[1], 0), win);
        canvas.drawLine(p(xs[0], 0), p(xs[1], 0), winLine);
      }
    }

    // Dimension lines: width under the plan, depth to the right
    final dimT = ((v - 0.4) / 0.6).clamp(0.0, 1.0);
    if (dimT > 0) {
      final dim = Paint()
        ..color = DColors.textMuted.withValues(alpha: dimT)
        ..strokeWidth = 1;
      final yD = oy + _h * scale + 18;
      _dimension(canvas, Offset(ox, yD), Offset(ox + _w * scale, yD), '20.00', dim, dimT, horizontal: true);
      final xD = ox + _w * scale + 18;
      _dimension(canvas, Offset(xD, oy), Offset(xD, oy + _h * scale), '12.00', dim, dimT, horizontal: false);
    }
  }

  void _drawPartial(Canvas canvas, Path path, Paint paint, double f) {
    if (f <= 0) return;
    if (f >= 1) {
      canvas.drawPath(path, paint);
      return;
    }
    for (final ui.PathMetric m in path.computeMetrics()) {
      canvas.drawPath(m.extractPath(0, m.length * f), paint);
    }
  }

  void _dimension(Canvas c, Offset a, Offset b, String label, Paint paint, double alpha, {required bool horizontal}) {
    c.drawLine(a, b, paint);
    const tick = 4.0;
    final n = horizontal ? const Offset(0, tick) : const Offset(tick, 0);
    c.drawLine(a - n, a + n, paint);
    c.drawLine(b - n, b + n, paint);
    final tp = TextPainter(
      text: TextSpan(
        text: label,
        style: TextStyle(fontFamily: DFonts.mono, fontSize: 10.5, color: DColors.textMuted.withValues(alpha: alpha)),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    final mid = Offset((a.dx + b.dx) / 2, (a.dy + b.dy) / 2);
    final bgRect = Rect.fromCenter(center: mid, width: tp.width + 8, height: tp.height + 2);
    c.drawRect(bgRect, Paint()..color = DColors.card);
    tp.paint(c, mid - Offset(tp.width / 2, tp.height / 2));
  }

  @override
  bool shouldRepaint(_PlanPainter old) => old.living != living;
}
