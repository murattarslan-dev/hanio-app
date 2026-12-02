import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../../core/theme/app_theme.dart';
import '../../../../../l10n/l10n.dart';
import '../../../logic/kpi_format.dart';
import '../../../logic/kpi_layout.dart';
import '../../../../calendar/presentation/calendar_l10n.dart' show weekdayShort;

/// KPI kartlarinin ortak yapi taslari. Renkler yalnizca context.palette'ten.

double kd(dynamic v) =>
    v is num ? v.toDouble() : (double.tryParse('${v ?? ''}') ?? 0);
int ki(dynamic v) => v is num ? v.toInt() : (int.tryParse('${v ?? ''}') ?? 0);
List<double> kdl(dynamic v) => (v as List?)?.map(kd).toList() ?? const [];
List<String> ksl(dynamic v) =>
    (v as List?)?.map((e) => '$e').toList() ?? const [];
List<Map<String, dynamic>> kml(dynamic v) =>
    (v as List?)
        ?.whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList() ??
    const [];

/// Kart govdesinin icerik boyutu (S kartlarda kucuk yazilar).
bool kSmall(KpiSize s) => s == KpiSize.s;

// ------------------------------------------------------------------ frame

/// Kart kabugu: baslik + (anlik etiketi) + govde. Dokununca ilgili modul.
class KpiFrame extends StatelessWidget {
  const KpiFrame({
    super.key,
    required this.title,
    required this.icon,
    required this.child,
    this.snapshot = false,
    this.trailing,
    this.onTap,
    this.compact = false,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final bool snapshot;

  /// Dar (S) kart: basliga yer acmak icin ikon gizlenir.
  final bool compact;
  final Widget? trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final body = Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          if (!compact) ...[
            Icon(icon, size: 14, color: p.ink3),
            const SizedBox(width: 6),
          ],
          Expanded(
            child: Text(trUpper(title),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.micro.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: compact ? 0.2 : 0.5)),
          ),
          if (trailing != null) trailing!,
          if (snapshot) ...[
            if (trailing != null) const SizedBox(width: 6),
            const KpiSnapshotTag(),
          ],
        ]),
        const SizedBox(height: 8),
        Expanded(child: child),
      ]),
    );
    if (onTap == null) return body;
    return Material(
      color: Colors.transparent,
      child: InkWell(
          borderRadius: BorderRadius.circular(18), onTap: onTap, child: body),
    );
  }
}

/// "Anlık" etiketi: kart genel donem filtresinden etkilenmez.
class KpiSnapshotTag extends StatelessWidget {
  const KpiSnapshotTag({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: context.l10n.dashboardKpiSnapshotTooltip,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
        decoration: BoxDecoration(
            color: p.surfaceAlt, borderRadius: BorderRadius.circular(999)),
        child: Text(context.l10n.dashboardKpiSnapshotTag,
            style: context.type.micro
                .copyWith(fontWeight: FontWeight.w800, color: p.ink2)),
      ),
    );
  }
}

/// Veri yokken / hesaplanamadiginda govde.
class KpiEmpty extends StatelessWidget {
  const KpiEmpty({super.key, this.text});

  /// null: "Veri yok".
  final String? text;

  @override
  Widget build(BuildContext context) => Center(
        child: Text(text ?? context.l10n.dashboardKpiNoData,
            textAlign: TextAlign.center,
            style: context.type.label.copyWith(
                color: context.palette.ink3, fontWeight: FontWeight.w400)),
      );
}

// ------------------------------------------------------------------ values

/// Buyuk deger + (yuzde degisim) + alt yazi.
class KpiValue extends StatelessWidget {
  const KpiValue(
      {super.key,
      required this.value,
      this.delta,
      this.caption,
      this.compact = false,
      this.color});
  final String value;
  final (String, bool)? delta;
  final String? caption;

  /// Dar kart: `kpi` olcegi (varsayilan `display`).
  final bool compact;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(value,
                maxLines: 1,
                style: (compact ? context.type.kpi : context.type.display)
                    .copyWith(color: color ?? p.onSurface)),
          ),
          if (delta != null || caption != null) ...[
            const SizedBox(height: 3),
            Row(children: [
              if (delta != null) ...[
                KpiDeltaChip(delta: delta!),
                const SizedBox(width: 6)
              ],
              if (caption != null)
                Flexible(
                  child: Text(caption!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.micro
                          .copyWith(fontWeight: FontWeight.w400)),
                ),
            ]),
          ],
        ]);
  }
}

class KpiDeltaChip extends StatelessWidget {
  const KpiDeltaChip({super.key, required this.delta, this.goodWhenUp = true});
  final (String, bool) delta;
  final bool goodWhenUp;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final good = delta.$2 == goodWhenUp;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1.5),
      decoration: BoxDecoration(
          color: good ? p.primaryTint : p.dangerBg,
          borderRadius: BorderRadius.circular(999)),
      child: Text(delta.$1,
          style: context.type.micro.copyWith(
              fontWeight: FontWeight.w800,
              color: good ? p.primaryInk : p.danger)),
    );
  }
}

/// Kucuk ikili: etiket ustte, deger altta (S kartlarda ikinci bilgi).
class KpiMini extends StatelessWidget {
  const KpiMini(
      {super.key, required this.label, required this.value, this.color});
  final String label;
  final String value;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.micro.copyWith(fontWeight: FontWeight.w400)),
          Text(value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.body.copyWith(
                  fontWeight: FontWeight.w800, color: color ?? p.onSurface)),
        ]);
  }
}

/// Renk noktasi + etiket + deger satiri.
class KpiLegendRow extends StatelessWidget {
  const KpiLegendRow(
      {super.key,
      required this.color,
      required this.label,
      required this.value,
      this.dense = false});
  final Color color;
  final String label;
  final String value;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final t = context.type;
    final fs = dense ? t.caption : t.label;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: dense ? 1.5 : 3),
      child: Row(children: [
        Container(
            width: 9,
            height: 9,
            decoration: BoxDecoration(
                color: color, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 7),
        Expanded(
            child: Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style:
                    fs.copyWith(fontWeight: FontWeight.w400, color: p.ink2))),
        const SizedBox(width: 6),
        Text(value,
            style:
                fs.copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
      ]),
    );
  }
}

/// Yazili kucuk rozet.
class KpiPill extends StatelessWidget {
  const KpiPill(
      {super.key, required this.text, required this.fg, required this.bg});
  final String text;
  final Color fg;
  final Color bg;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text,
            style: context.type.micro
                .copyWith(fontWeight: FontWeight.w800, color: fg)),
      );
}

// ------------------------------------------------------------------ bars

/// Dikey sutunlar (seri). Son sutun vurgulu. Etiketler seyreltilir.
class KpiColumns extends StatelessWidget {
  const KpiColumns(
      {super.key,
      required this.values,
      this.labels = const [],
      this.showLabels = true,
      this.color});
  final List<double> values;
  final List<String> labels;
  final bool showLabels;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (values.isEmpty) return const KpiEmpty();
    final mx = values.fold<double>(0, math.max);
    final n = values.length;
    final every = n <= 8 ? 1 : (n / 6).ceil();
    return LayoutBuilder(builder: (context, c) {
      final labelH = showLabels ? 14.0 : 0.0;
      final h = math.max(0.0, c.maxHeight - labelH);
      final gap = n > 20 ? 1.5 : (n > 10 ? 2.5 : 4.0);
      return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < n; i++)
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: gap / 2),
              child:
                  Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                Container(
                  height: mx <= 0 ? 3 : math.max(3, h * values[i] / mx),
                  decoration: BoxDecoration(
                    color: i == n - 1
                        ? (color ?? p.accent)
                        : (i >= n - 3 ? p.bar2 : p.bar),
                    borderRadius: BorderRadius.vertical(
                        top: Radius.circular(n > 20 ? 2 : 4)),
                  ),
                ),
                if (showLabels)
                  SizedBox(
                    height: labelH,
                    child: (i % every == 0 || i == n - 1) && i < labels.length
                        ? Padding(
                            padding: const EdgeInsets.only(top: 3),
                            child: Text(labels[i],
                                maxLines: 1,
                                overflow: TextOverflow.visible,
                                softWrap: false,
                                style: context.type.micro.copyWith(
                                    color: i == n - 1 ? p.onSurface : p.ink3,
                                    fontWeight: FontWeight.w400)),
                          )
                        : null,
                  ),
              ]),
            ),
          ),
      ]);
    });
  }
}

/// Yatay oranli bar listesi: ad + deger + bar.
class KpiBarList extends StatelessWidget {
  const KpiBarList(
      {super.key,
      required this.rows,
      this.max = 5,
      this.dense = false,
      this.notes});

  /// (ad, deger metni, oran 0..1)
  final List<(String, String, double)> rows;

  /// Satir basina ikincil not (adin yaninda soluk; orn. "12 satış · 2 iade").
  final List<String>? notes;
  final int max;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (rows.isEmpty) return const KpiEmpty();
    final list = rows.take(max).toList();
    return Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      for (var i = 0; i < list.length; i++)
        Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(children: [
                Expanded(
                  child: Text.rich(
                    TextSpan(text: list[i].$1, children: [
                      if (notes != null &&
                          i < notes!.length &&
                          notes![i].isNotEmpty)
                        TextSpan(
                            text: '  ${notes![i]}',
                            style: (dense
                                    ? context.type.micro
                                    : context.type.caption)
                                .copyWith(fontWeight: FontWeight.w400)),
                    ]),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: (dense ? context.type.caption : context.type.label)
                        .copyWith(color: p.ink2, fontWeight: FontWeight.w400),
                  ),
                ),
                const SizedBox(width: 6),
                Text(list[i].$2,
                    style: (dense ? context.type.caption : context.type.label)
                        .copyWith(
                            fontWeight: FontWeight.w800, color: p.onSurface)),
              ]),
              const SizedBox(height: 3),
              KpiTrackBar(
                  fraction: list[i].$3,
                  color: p.chartSeries[i % p.chartSeries.length],
                  height: dense ? 5 : 7),
            ]),
    ]);
  }
}

class KpiTrackBar extends StatelessWidget {
  const KpiTrackBar(
      {super.key,
      required this.fraction,
      required this.color,
      this.height = 7});
  final double fraction;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: Stack(children: [
        Container(height: height, color: context.palette.surfaceAlt),
        FractionallySizedBox(
            widthFactor: f, child: Container(height: height, color: color)),
      ]),
    );
  }
}

/// Parcali yatay bar (oranlar).
class KpiStackBar extends StatelessWidget {
  const KpiStackBar({super.key, required this.parts, this.height = 10});
  final List<(double, Color)> parts;
  final double height;

  @override
  Widget build(BuildContext context) {
    final total = parts.fold<double>(0, (s, e) => s + math.max(0, e.$1));
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: height,
        child: total <= 0
            ? Container(color: context.palette.surfaceAlt)
            : Row(children: [
                for (final e in parts)
                  if (e.$1 > 0)
                    Expanded(
                        flex: math.max(1, (e.$1 / total * 1000).round()),
                        child: Container(color: e.$2)),
              ]),
      ),
    );
  }
}

/// Huni: her adim bir oncekine gore daralan bar.
class KpiFunnel extends StatelessWidget {
  const KpiFunnel({super.key, required this.steps, this.dense = false});

  /// (etiket, deger)
  final List<(String, num)> steps;
  final bool dense;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final mx = steps.fold<num>(0, (m, e) => e.$2 > m ? e.$2 : m);
    return Column(mainAxisAlignment: MainAxisAlignment.spaceEvenly, children: [
      for (var i = 0; i < steps.length; i++)
        Row(children: [
          SizedBox(
            width: dense ? 66 : 80,
            child: Text(steps[i].$1,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: (dense ? context.type.micro : context.type.caption)
                    .copyWith(color: p.ink2, fontWeight: FontWeight.w400)),
          ),
          Expanded(
            child: LayoutBuilder(builder: (context, c) {
              final f = mx <= 0 ? 0.0 : steps[i].$2 / mx;
              return Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  width: math.max(4, c.maxWidth * f),
                  height: dense ? 12 : 15,
                  decoration: BoxDecoration(
                    color: Color.lerp(
                        p.primary, p.bar, i / math.max(1, steps.length - 1)),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              );
            }),
          ),
          SizedBox(
            width: 34,
            child: Text('${steps[i].$2}',
                textAlign: TextAlign.right,
                style: (dense ? context.type.caption : context.type.label)
                    .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
          ),
        ]),
    ]);
  }
}

// ------------------------------------------------------------------ circles

/// Halka grafik. segments: (deger, renk). Ortada istege bagli icerik.
class KpiDonut extends StatelessWidget {
  const KpiDonut(
      {super.key, required this.segments, this.stroke = 14, this.center});
  final List<(double, Color)> segments;
  final double stroke;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    return AspectRatio(
      aspectRatio: 1,
      child: Stack(alignment: Alignment.center, children: [
        Positioned.fill(
            child: CustomPaint(
                painter: _DonutPainter(
                    segments, stroke, context.palette.surfaceAlt))),
        if (center != null)
          Padding(
              padding: EdgeInsets.all(stroke + 2),
              child: FittedBox(child: center)),
      ]),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter(this.segs, this.stroke, this.track);
  final List<(double, Color)> segs;
  final double stroke;
  final Color track;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = (math.min(size.width, size.height) - stroke) / 2;
    final rect = Rect.fromCircle(center: c, radius: r);
    canvas.drawCircle(
        c,
        r,
        Paint()
          ..color = track
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke);
    final total = segs.fold<double>(0, (a, b) => a + math.max(0, b.$1));
    if (total <= 0) return;
    final n = segs.where((s) => s.$1 > 0).length;
    final gap = n > 1 ? 0.06 : 0.0;
    var start = -math.pi / 2;
    for (final s in segs) {
      if (s.$1 <= 0) continue;
      final full = s.$1 / total * 2 * math.pi;
      canvas.drawArc(
        rect,
        start + gap / 2,
        math.max(0.001, full - gap),
        false,
        Paint()
          ..color = s.$2
          ..style = PaintingStyle.stroke
          ..strokeWidth = stroke
          ..strokeCap = StrokeCap.butt,
      );
      start += full;
    }
  }

  @override
  bool shouldRepaint(_DonutPainter o) =>
      o.segs != segs || o.track != track || o.stroke != stroke;
}

/// Tek oranli ilerleme halkasi.
class KpiRing extends StatelessWidget {
  const KpiRing(
      {super.key,
      required this.fraction,
      required this.color,
      this.stroke = 10,
      this.center});
  final double fraction;
  final Color color;
  final double stroke;
  final Widget? center;

  @override
  Widget build(BuildContext context) {
    final f = fraction.isNaN ? 0.0 : fraction.clamp(0.0, 1.0);
    return KpiDonut(
      stroke: stroke,
      segments:
          f >= 1 ? [(1, color)] : [(f, color), (1 - f, Colors.transparent)],
      center: center,
    );
  }
}

// ------------------------------------------------------------------ lines

/// Bir ya da iki serili cizgi + alan grafigi. Eksen etiketleri seyreltilir.
class KpiLineChart extends StatelessWidget {
  const KpiLineChart(
      {super.key,
      required this.series,
      this.labels = const [],
      this.showLabels = true});

  /// (degerler, renk). Ilki alanli cizilir.
  final List<(List<double>, Color)> series;
  final List<String> labels;
  final bool showLabels;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hasData = series.any((s) => s.$1.any((v) => v != 0));
    if (!hasData) {
      return KpiEmpty(text: context.l10n.dashboardKpiEmptyMovements);
    }
    final n = labels.length;
    final every = n <= 8 ? 1 : (n / 6).ceil();
    return Column(children: [
      Expanded(
          child: CustomPaint(
              size: Size.infinite, painter: _LinePainter(series, p.line))),
      if (showLabels && n > 0) ...[
        const SizedBox(height: 4),
        Row(children: [
          for (var i = 0; i < n; i++)
            Expanded(
              child: Text(i % every == 0 || i == n - 1 ? labels[i] : '',
                  textAlign: i == 0
                      ? TextAlign.left
                      : (i == n - 1 ? TextAlign.right : TextAlign.center),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.visible,
                  style:
                      context.type.micro.copyWith(fontWeight: FontWeight.w400)),
            ),
        ]),
      ],
    ]);
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.series, this.grid);
  final List<(List<double>, Color)> series;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final gp = Paint()
      ..color = grid
      ..strokeWidth = 1;
    for (var i = 0; i <= 3; i++) {
      final y = size.height * i / 3;
      canvas.drawLine(Offset(0, y), Offset(size.width, y), gp);
    }
    final all = [for (final s in series) ...s.$1];
    if (all.isEmpty) return;
    final mx = all.reduce(math.max);
    final maxV = mx <= 0 ? 1.0 : mx * 1.12;
    const pad = 4.0;
    final h = size.height - pad * 2;
    Offset pt(List<double> s, int i) {
      final dx = s.length <= 1 ? 0.0 : size.width / (s.length - 1);
      return Offset(dx * i, pad + h - (s[i] / maxV) * h);
    }

    Path path(List<double> s) {
      final pth = Path();
      for (var i = 0; i < s.length; i++) {
        final o = pt(s, i);
        i == 0 ? pth.moveTo(o.dx, o.dy) : pth.lineTo(o.dx, o.dy);
      }
      return pth;
    }

    for (var k = 0; k < series.length; k++) {
      final s = series[k].$1;
      if (s.isEmpty) continue;
      final color = series[k].$2;
      if (k == 0 && s.length > 1) {
        final area = path(s)
          ..lineTo(pt(s, s.length - 1).dx, size.height)
          ..lineTo(0, size.height)
          ..close();
        canvas.drawPath(
          area,
          Paint()
            ..shader = LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [
                color.withValues(alpha: 0.22),
                color.withValues(alpha: 0.02)
              ],
            ).createShader(Offset.zero & size),
        );
      }
      canvas.drawPath(
        path(s),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.2
          ..strokeJoin = StrokeJoin.round
          ..strokeCap = StrokeCap.round,
      );
      final last = pt(s, s.length - 1);
      canvas.drawCircle(last, 3.5, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.series != series || o.grid != grid;
}

// ------------------------------------------------------------------ heatmap

/// Gun x saat yogunluk haritasi. cells[gun][saat] (gun 0=Pzt).
class KpiHeatmap extends StatelessWidget {
  const KpiHeatmap(
      {super.key, required this.cells, this.fromHour = 8, this.toHour = 20});
  final List<List<double>> cells;
  final int fromHour;
  final int toHour; // dahil degil

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    var mx = 0.0;
    for (final r in cells) {
      for (var hI = fromHour; hI < toHour && hI < r.length; hI++) {
        mx = math.max(mx, r[hI]);
      }
    }
    if (mx <= 0) return KpiEmpty(text: context.l10n.dashboardKpiEmptyVisits);
    final hours = [for (var h = fromHour; h < toHour; h++) h];
    return Column(children: [
      for (var d = 0; d < 7; d++)
        Expanded(
          child: Row(children: [
            SizedBox(
                width: 28,
                child: Text(weekdayShort(context.l10n, d + 1),
                    style: context.type.micro
                        .copyWith(fontWeight: FontWeight.w400))),
            for (final h in hours)
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.all(1.2),
                  child: Container(
                    decoration: BoxDecoration(
                      color: () {
                        final v = d < cells.length && h < cells[d].length
                            ? cells[d][h]
                            : 0.0;
                        return v <= 0
                            ? p.surfaceAlt
                            : Color.lerp(p.bar, p.primary, v / mx)!;
                      }(),
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                ),
              ),
          ]),
        ),
      SizedBox(
        height: 13,
        child: Row(children: [
          const SizedBox(width: 28),
          for (final h in hours)
            Expanded(
              child: Text(h % 3 == 0 ? '$h' : '',
                  textAlign: TextAlign.center,
                  style:
                      context.type.micro.copyWith(fontWeight: FontWeight.w400)),
            ),
        ]),
      ),
    ]);
  }
}

// ------------------------------------------------------------------ list rows

/// Liste satiri: (bas harfli avatar) + baslik/alt yazi + sag deger.
class KpiListRow extends StatelessWidget {
  const KpiListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    this.trailingColor,
    this.badge,
    this.avatar = true,
    this.divider = true,
    this.onTap,
  });

  /// Doluysa satir kayda gider (kartin kendi dokunusundan ayri).
  final VoidCallback? onTap;

  final String title;
  final String? subtitle;
  final String? trailing;
  final Color? trailingColor;
  final Widget? badge;
  final bool avatar;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final initials = title.trim().isEmpty
        ? '?'
        : title
            .trim()
            .split(RegExp(r'\s+'))
            .take(2)
            .map((e) => e.characters.first)
            .join()
            .toUpperCase();
    final ac = p.chartSeries[title.hashCode.abs() % p.chartSeries.length];
    final row = LayoutBuilder(
        builder: (context, c) => _row(context, p, initials, ac, c.maxWidth));
    final tap = onTap;
    if (tap == null) return row;
    return Semantics(
      button: true,
      label: title,
      child: Material(
        color: Colors.transparent,
        child: InkWell(onTap: tap, child: row),
      ),
    );
  }

  Widget _row(BuildContext context, AppPalette p, String initials, Color ac,
      double maxWidth) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
          border: divider ? Border(bottom: BorderSide(color: p.line)) : null),
      child: Row(children: [
        if (avatar) ...[
          CircleAvatar(
            radius: 13,
            backgroundColor: ac.withValues(alpha: 0.16),
            child: Text(initials,
                style: context.type.micro
                    .copyWith(color: ac, fontWeight: FontWeight.w800)),
          ),
          const SizedBox(width: 9),
        ],
        Expanded(
          child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: context.type.label.copyWith(color: p.onSurface)),
                if (subtitle != null && subtitle!.isNotEmpty)
                  Text(subtitle!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.micro
                          .copyWith(fontWeight: FontWeight.w400)),
              ]),
        ),
        if (badge != null) ...[const SizedBox(width: 6), badge!],
        if (trailing != null) ...[
          const SizedBox(width: 8),
          // Dar kartta tutar ("1,23 Mn TRY") satiri tasirmasin: en fazla
          // satirin %40'i, sigmazsa kuculur.
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth * 0.4),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Text(trailing!,
                  maxLines: 1,
                  style: context.type.label.copyWith(
                      fontWeight: FontWeight.w800,
                      color: trailingColor ?? p.onSurface)),
            ),
          ),
        ],
      ]),
    );
  }
}

/// Satirlari kartin yuksekligine sigacak kadar gosterir (tasmayi onler).
class KpiFitList extends StatelessWidget {
  const KpiFitList(
      {super.key, required this.children, this.rowHeight = 41, this.empty});
  final List<Widget> children;
  final double rowHeight;

  /// Liste bosken metin; null: "Kayıt yok".
  final String? empty;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return KpiEmpty(text: empty ?? context.l10n.dashboardKpiEmptyRecords);
    }
    return LayoutBuilder(builder: (context, c) {
      final n = math.max(1, (c.maxHeight / rowHeight).floor());
      // Satir yuksekligi yazi olcegine gore degisebilir: tasma hatasi yerine kirp.
      return ClipRect(
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: 0,
          maxHeight: double.infinity,
          child: Column(
              mainAxisSize: MainAxisSize.min,
              children: children.take(n).toList()),
        ),
      );
    });
  }
}

/// Donem metni: "Bu ay · geçen aya göre".
String kCaption(String period) =>
    '${periodLabel(period)} · ${periodCompareLabel(period)}';
