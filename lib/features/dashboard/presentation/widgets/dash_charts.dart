import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Dashboard grafikleri icin CustomPainter'lar ve kucuk yardimci widget'lar.

class Sparkline extends StatelessWidget {
  const Sparkline({super.key, required this.points, required this.color, this.height = 26});
  final List<double> points;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(painter: _SparkPainter(points, color)),
    );
  }
}

class _SparkPainter extends CustomPainter {
  _SparkPainter(this.pts, this.color);
  final List<double> pts;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (pts.length < 2) return;
    final mn = pts.reduce(math.min), mx = pts.reduce(math.max);
    final range = (mx - mn).abs() < 1e-9 ? 1.0 : (mx - mn);
    final dx = size.width / (pts.length - 1);
    final path = Path();
    for (var i = 0; i < pts.length; i++) {
      final x = dx * i;
      final y = size.height - ((pts[i] - mn) / range) * (size.height - 4) - 2;
      i == 0 ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
  }

  @override
  bool shouldRepaint(_SparkPainter o) => o.pts != pts || o.color != color;
}

/// Alan + iki cizgi (ciro / tahsilat) trend grafigi.
class TrendChart extends StatelessWidget {
  const TrendChart({
    super.key,
    required this.months,
    required this.revenue,
    required this.collected,
    required this.line,
    required this.accent,
  });
  final List<String> months;
  final List<double> revenue;
  final List<double> collected;
  final Color line; // ciro
  final Color accent; // tahsilat

  @override
  Widget build(BuildContext context) {
    final outline = Theme.of(context).colorScheme.outline;
    final hasData = [...revenue, ...collected].any((v) => v > 0);
    if (!hasData) {
      return Center(child: Text('Henüz veri yok', style: TextStyle(color: outline)));
    }
    return Column(children: [
      Expanded(
        child: CustomPaint(
          size: Size.infinite,
          painter: _TrendPainter(revenue, collected, line, accent),
        ),
      ),
      const SizedBox(height: 6),
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          for (final m in months)
            Text(m, style: TextStyle(fontSize: 10.5, color: outline)),
        ],
      ),
    ]);
  }
}

class _TrendPainter extends CustomPainter {
  _TrendPainter(this.rev, this.col, this.lineC, this.accC);
  final List<double> rev, col;
  final Color lineC, accC;

  @override
  void paint(Canvas canvas, Size size) {
    final grid = Paint()
      ..color = const Color(0xFFEEF2F0)
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), grid);
    }
    if (rev.isEmpty) return;
    const pad = 8.0;
    final h = size.height - pad * 2;
    final all = [...rev, ...col];
    final mx = all.reduce(math.max);
    final maxV = mx <= 0 ? 1.0 : mx * 1.15;
    Offset pt(List<double> s, int i) {
      final dx = s.length == 1 ? 0.0 : size.width / (s.length - 1);
      final x = dx * i;
      final y = pad + h - (s[i] / maxV) * h;
      return Offset(x, y);
    }

    Path linePath(List<double> s) {
      final p = Path();
      for (var i = 0; i < s.length; i++) {
        final o = pt(s, i);
        i == 0 ? p.moveTo(o.dx, o.dy) : p.lineTo(o.dx, o.dy);
      }
      return p;
    }

    // ciro alani
    final area = linePath(rev)
      ..lineTo(size.width, size.height)
      ..lineTo(0, size.height)
      ..close();
    canvas.drawPath(area, Paint()..color = lineC.withValues(alpha: 0.10));
    // cizgiler
    void drawLine(List<double> s, Color color) {
      canvas.drawPath(
          linePath(s),
          Paint()
            ..color = color
            ..style = PaintingStyle.stroke
            ..strokeWidth = 2.5
            ..strokeJoin = StrokeJoin.round);
      // her noktaya kucuk isaretci (seyrek veride de gorunur olsun)
      for (var i = 0; i < s.length; i++) {
        canvas.drawCircle(pt(s, i), 3, Paint()..color = color);
        canvas.drawCircle(pt(s, i), 1.5, Paint()..color = const Color(0xFFFFFFFF));
      }
    }

    drawLine(rev, lineC);
    drawLine(col, accC);
  }

  @override
  bool shouldRepaint(_TrendPainter o) => o.rev != rev || o.col != col;
}

/// Halka (donut) grafik. segments: (deger, renk).
class DonutChart extends StatelessWidget {
  const DonutChart({super.key, required this.segments, required this.size, this.stroke = 18, this.center});
  final List<(double, Color)> segments;
  final double size;
  final double stroke;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(size: Size(size, size), painter: _DonutPainter(segments, stroke)),
        if (center != null) center!,
      ]),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segs, this.stroke);
  final List<(double, Color)> segs;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (size.width - stroke) / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = const Color(0xFFEEF2F0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    final total = segs.fold<double>(0, (a, b) => a + b.$1);
    if (total <= 0) return;
    var start = -math.pi / 2;
    const gap = 0.05;
    for (final s in segs) {
      if (s.$1 <= 0) continue;
      final sweep = (s.$1 / total) * (2 * math.pi) - gap;
      canvas.drawArc(
        rect,
        start,
        sweep,
        false,
        Paint()
          ..color = s.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.round,
      );
      start += (s.$1 / total) * (2 * math.pi);
    }
  }

  @override
  bool shouldRepaint(_DonutPainter o) => o.segs != segs;
}

/// Tek yayli ilerleme halkasi (fraction 0..1).
class RingChart extends StatelessWidget {
  const RingChart({super.key, required this.fraction, required this.color, required this.size, this.stroke = 13, this.center});
  final double fraction;
  final Color color;
  final double size;
  final double stroke;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: size,
      height: size,
      child: Stack(alignment: Alignment.center, children: [
        CustomPaint(size: Size(size, size), painter: _RingPainter(fraction, color, stroke)),
        if (center != null) center!,
      ]),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.f, this.color, this.stroke);
  final double f;
  final Color color;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (size.width - stroke) / 2;
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = const Color(0xFFEEF2F0)
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    canvas.drawArc(
      Rect.fromCircle(center: c, radius: r),
      -math.pi / 2,
      (f.clamp(0, 1)) * 2 * math.pi,
      false,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.f != f || o.color != color;
}
