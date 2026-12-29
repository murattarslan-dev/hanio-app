import 'dart:async';
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../logic/icon_motion.dart';

/// Hareketli asistan ikonu: konusma balonu biciminde bas, gozler, agiz.
///
/// Ekran gorunmuyorken (TickerMode), uygulama arka plandayken ve cihazda
/// "animasyonlari azalt" acikken durur. Kareler Ticker degil zamanlayici ile
/// istenir: bosta (ana sayfadaki hub) goz kirpmalar arasinda hic kare cizilmez.
class AssistantIcon extends StatefulWidget {
  const AssistantIcon(
      {super.key,
      this.mood = AssistantMood.idle,
      this.size = 48,
      this.onBand = false,
      this.decorative = false,
      this.frozenAt});

  final AssistantMood mood;
  final double size;

  /// Teal serit (hub, ust bant) uzerinde: beyaz bas, koyu gozler.
  final bool onBand;

  /// Yaninda metin ya da etiketli dugme varsa ekran okuyucuya ayrica okunmaz.
  final bool decorative;

  /// Verilirse hareket etmez, o saniyedeki durus cizilir (golden, katalog).
  final double? frozenAt;

  @override
  State<AssistantIcon> createState() => _AssistantIconState();
}

class _AssistantIconState extends State<AssistantIcon> {
  final _time = ValueNotifier<double>(0);
  late final AppLifecycleListener _lifecycle;
  Timer? _timer;
  bool _visible = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final s = WidgetsBinding.instance.lifecycleState;
    _foreground = s == null || s == AppLifecycleState.resumed;
    _lifecycle = AppLifecycleListener(onStateChange: (s) {
      _foreground = s == AppLifecycleState.resumed;
      _schedule();
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled &&
        !MediaQuery.disableAnimationsOf(context);
    _schedule();
  }

  @override
  void didUpdateWidget(AssistantIcon old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood) _time.value = 0;
    if (old.mood != widget.mood || old.frozenAt != widget.frozenAt) _schedule();
  }

  void _schedule() {
    _timer?.cancel();
    _timer = null;
    if (!_visible || !_foreground || widget.frozenAt != null) return;
    final wait = IconPose.nextFrameIn(widget.mood, _time.value);
    _timer = Timer(Duration(microseconds: (wait * 1e6).round()), () {
      _time.value += wait;
      _schedule();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _lifecycle.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final dark = Theme.of(context).brightness == Brightness.dark;
    // Koyu temada zemin uzerindeki bas acik teal (primaryInk), yuzu koyu.
    final (head, face) = widget.onBand
        ? (p.onPrimary, dark ? p.primary : p.primaryInk)
        : dark
            ? (p.primaryInk, p.background)
            : (p.primary, p.onPrimary);
    final icon = RepaintBoundary(
      child: CustomPaint(
        size: Size.square(widget.size),
        painter: _IconPainter(
            time: _time,
            frozenAt: widget.frozenAt,
            mood: widget.mood,
            head: head,
            face: face),
      ),
    );
    return widget.decorative
        ? ExcludeSemantics(child: icon)
        : Semantics(
            label: context.l10n.assistantTitle, image: true, child: icon);
  }
}

class _IconPainter extends CustomPainter {
  _IconPainter(
      {required this.time,
      required this.frozenAt,
      required this.mood,
      required this.head,
      required this.face})
      : super(repaint: time);

  final ValueNotifier<double> time;
  final double? frozenAt;
  final AssistantMood mood;
  final Color head;
  final Color face;

  /// Konusma balonu; 64 x 64 alan (tasarimdaki SVG yolu).
  static final _bubble = Path()
    ..moveTo(26, 8)
    ..lineTo(38, 8)
    ..cubicTo(49, 8, 58, 17, 58, 28.5)
    ..cubicTo(58, 40, 49, 49, 38, 49)
    ..lineTo(26, 49)
    ..lineTo(15, 57.5)
    ..cubicTo(14, 58.3, 12.7, 57.5, 13, 56.2)
    ..lineTo(14.4, 46.6)
    ..cubicTo(9.4, 43, 6, 36.5, 6, 28.5)
    ..cubicTo(6, 17, 15, 8, 26, 8)
    ..close();
  static final _headCenter = _bubble.getBounds().center;

  static final _smile = Path()
    ..moveTo(25, 38)
    ..cubicTo(27.6, 41, 36.4, 41, 39, 38);
  static final _closedEyes = Path()
    ..moveTo(20, 27)
    ..cubicTo(21.5, 22, 26.5, 22, 28, 27)
    ..moveTo(36, 27)
    ..cubicTo(37.5, 22, 42.5, 22, 44, 27);

  static const _barHeights = [5.0, 9.0, 12.0, 9.0, 5.0];

  @override
  void paint(Canvas canvas, Size size) {
    final pose = IconPose.at(mood, frozenAt ?? time.value);
    final fill = Paint()..color = face;
    final stroke = Paint()
      ..color = face
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.2
      ..strokeCap = StrokeCap.round;

    void pill(double cx, double cy, double w, double h) => canvas.drawRRect(
        RRect.fromRectAndRadius(
            Rect.fromCenter(center: Offset(cx, cy), width: w, height: h),
            Radius.circular(math.min(w, h) / 2)),
        fill);

    void eyes(double cy, double h) {
      for (final cx in const [24.0, 40.0]) {
        pill(cx + pose.lookX, cy + pose.lookY, 6, h * pose.eyeOpen);
      }
    }

    canvas.save();
    canvas.scale(size.width / 64);
    if (mood == AssistantMood.listening) {
      canvas.drawCircle(
          const Offset(32, 29),
          30 * pose.ringScale,
          Paint()
            ..color = head.withValues(alpha: pose.ringOpacity)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 3 * pose.ringScale);
    }
    canvas.translate(_headCenter.dx, _headCenter.dy);
    canvas.rotate(pose.headAngle);
    canvas.translate(-_headCenter.dx, -_headCenter.dy);
    canvas.drawPath(_bubble, Paint()..color = head);
    switch (mood) {
      case AssistantMood.idle:
        eyes(25.5, 11);
        canvas.drawPath(_smile.shift(Offset(pose.lookX, 0)), stroke);
      case AssistantMood.listening:
        eyes(25, 14);
        canvas.drawCircle(const Offset(32, 40), 3, fill);
      case AssistantMood.thinking:
        eyes(23.5, 9);
        canvas.drawLine(const Offset(28, 39), const Offset(36, 39), stroke);
      case AssistantMood.speaking:
        canvas.drawPath(_closedEyes, stroke);
        for (var i = 0; i < 5; i++) {
          pill(22 + 5.0 * i, 38.5, 3, _barHeights[i] * pose.bars[i]);
        }
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_IconPainter old) =>
      old.mood != mood ||
      old.frozenAt != frozenAt ||
      old.head != head ||
      old.face != face;
}
