import 'dart:convert';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

import '../../l10n/l10n.dart';
import '../theme/app_theme.dart';

/// Parmak/fare ile imza cizimi. Cizgiler [SignaturePadController]'da tutulur;
/// [SignaturePadController.toPngDataUrl] seffaf zeminli PNG data URL uretir
/// (API'nin bekledigi bicim: "data:image/png;base64,...").
class SignaturePadController extends ChangeNotifier {
  final List<List<Offset>> _strokes = [];
  Size _size = Size.zero;

  List<List<Offset>> get strokes => _strokes;

  /// En az bir anlamli cizgi var mi (tek nokta tiklama sayilmaz).
  bool get isEmpty => !_strokes.any((s) => s.length > 2);

  void _start(Offset p) {
    _strokes.add([p]);
    notifyListeners();
  }

  void _extend(Offset p) {
    if (_strokes.isEmpty) return;
    _strokes.last.add(p);
    notifyListeners();
  }

  void clear() {
    _strokes.clear();
    notifyListeners();
  }

  /// Cizimi PNG'ye cevirir (koyu murekkep, seffaf zemin). Bos ise null.
  Future<String?> toPngDataUrl({double pixelRatio = 2}) async {
    if (isEmpty || _size.isEmpty) return null;
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    canvas.scale(pixelRatio);
    _paintStrokes(canvas, _strokes, const Color(0xFF111827));
    final image = await recorder.endRecording().toImage(
        (_size.width * pixelRatio).round(),
        (_size.height * pixelRatio).round());
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return null;
    return 'data:image/png;base64,${base64Encode(bytes.buffer.asUint8List())}';
  }
}

void _paintStrokes(Canvas canvas, List<List<Offset>> strokes, Color color) {
  final paint = Paint()
    ..color = color
    ..strokeWidth = 2.6
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  for (final s in strokes) {
    if (s.length == 1) {
      canvas.drawCircle(s.first, 1.3, paint..style = PaintingStyle.fill);
      paint.style = PaintingStyle.stroke;
      continue;
    }
    final path = Path()..moveTo(s.first.dx, s.first.dy);
    for (var i = 1; i < s.length; i++) {
      // Ara noktalardan gecen yumusak egri.
      final mid =
          Offset((s[i - 1].dx + s[i].dx) / 2, (s[i - 1].dy + s[i].dy) / 2);
      path.quadraticBezierTo(s[i - 1].dx, s[i - 1].dy, mid.dx, mid.dy);
    }
    path.lineTo(s.last.dx, s.last.dy);
    canvas.drawPath(path, paint);
  }
}

/// Imza alani: beyaz kart, alt cizgi, bosken "Buraya imzalayin" ipucu.
class SignaturePad extends StatelessWidget {
  const SignaturePad({super.key, required this.controller, this.height = 190});

  final SignaturePadController controller;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(builder: (context, c) {
        controller._size = Size(c.maxWidth, c.maxHeight);
        // Parmak degdigi anda hareketi sahiplenir: yoksa ustteki dikey
        // surukleyiciler (alt sayfanin asagi cekince kapanmasi, sayfa
        // kaydirma) dikey cizgiyi kendine alir.
        return RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            _EagerPanGestureRecognizer: GestureRecognizerFactoryWithHandlers<
                _EagerPanGestureRecognizer>(
              _EagerPanGestureRecognizer.new,
              (r) => r
                ..dragStartBehavior = DragStartBehavior.down
                ..onStart = ((d) => controller._start(d.localPosition))
                ..onUpdate = ((d) => controller._extend(d.localPosition)),
            ),
          },
          child: AnimatedBuilder(
            animation: controller,
            builder: (context, _) => Stack(children: [
              Positioned(
                left: 22,
                right: 22,
                bottom: 40,
                child: Container(height: 1, color: const Color(0xFFD1D5DB)),
              ),
              if (controller.isEmpty)
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 16,
                  child: Text(context.l10n.coreSignatureHere,
                      textAlign: TextAlign.center,
                      style: context.type.label
                          .copyWith(color: const Color(0xFF9CA3AF))),
                ),
              Positioned.fill(
                  child: CustomPaint(
                      painter: _StrokesPainter(controller.strokes))),
            ]),
          ),
        );
      }),
    );
  }
}

/// Pointer'i hemen kabul eden pan tanimlayici (imza alani icin).
class _EagerPanGestureRecognizer extends PanGestureRecognizer {
  @override
  void addAllowedPointer(PointerDownEvent event) {
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

class _StrokesPainter extends CustomPainter {
  _StrokesPainter(this.strokes);
  final List<List<Offset>> strokes;

  @override
  void paint(Canvas canvas, Size size) =>
      _paintStrokes(canvas, strokes, const Color(0xFF111827));

  @override
  bool shouldRepaint(covariant _StrokesPainter old) => true;
}

/// "data:image/png;base64,..." -> PNG baytlari (gecersizse null).
Uint8List? signatureBytes(Object? dataUrl) {
  final s = (dataUrl ?? '').toString();
  final i = s.indexOf('base64,');
  if (i < 0) return null;
  try {
    return base64Decode(s.substring(i + 7));
  } catch (_) {
    return null;
  }
}

/// Imza cizdirip PNG data URL donduren alt sayfa. Vazgecilirse null.
Future<String?> showSignaturePadSheet(
  BuildContext context, {
  String? title,
  String? subtitle,
}) {
  final l = context.l10n;
  return showModalBottomSheet<String>(
    context: context,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: context.palette.surface,
    constraints: const BoxConstraints(maxWidth: 640),
    builder: (_) => _SignatureSheet(
        title: title ?? l.coreSignatureTitle,
        subtitle: subtitle ?? l.coreSignatureSubtitle),
  );
}

class _SignatureSheet extends StatefulWidget {
  const _SignatureSheet({required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  State<_SignatureSheet> createState() => _SignatureSheetState();
}

class _SignatureSheetState extends State<_SignatureSheet> {
  final _pad = SignaturePadController();
  bool _busy = false;

  @override
  void dispose() {
    _pad.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    setState(() => _busy = true);
    final png = await _pad.toPngDataUrl();
    if (!mounted) return;
    setState(() => _busy = false);
    if (png == null) {
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.coreSignatureEmpty)));
      return;
    }
    Navigator.of(context).pop(png);
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: EdgeInsets.fromLTRB(
          20, 0, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(widget.title,
                style: context.type.subtitle
                    .copyWith(fontWeight: FontWeight.w800, color: p.onSurface)),
            const SizedBox(height: 4),
            Text(widget.subtitle,
                style: context.type.label.copyWith(color: p.ink3)),
            const SizedBox(height: 14),
            SignaturePad(controller: _pad),
            const SizedBox(height: 12),
            Row(children: [
              TextButton.icon(
                onPressed: _pad.clear,
                icon: const Icon(Icons.refresh, size: 18),
                label: Text(context.l10n.coreSignatureClear),
              ),
              const Spacer(),
              FilledButton(
                onPressed: _busy ? null : _save,
                child: Text(context.l10n.commonSave,
                    style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
            ]),
          ]),
    );
  }
}
