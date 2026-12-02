import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../../l10n/l10n.dart';
import 'camera_release.dart';

/// Kamerayi acip barkod okutmak icin dialog acar. Okunan kodu dondurur (iptalde/izin
/// reddinde null). Kamera; okuma, kapatma (buton/geri/disari dokunma) ve uygulama
/// arka plana alindiginda durdurulur — arkada calismaya devam etmez.
Future<String?> showBarcodeScanner(BuildContext context) {
  final fake = debugBarcodeScanner;
  if (fake != null) return fake(context);
  return showDialog<String>(
    context: context,
    builder: (_) => const _BarcodeScannerDialog(),
  );
}

/// Surekli okutma: tarayici acik kalir, her kod [onCode]'a gider. [onCode]
/// bos (null) donerse basarili sayilir (titresim + sayac), metin donerse
/// hata olarak tarayicida gosterilir. Kamera yoksa/izin yoksa kod elle de
/// yazilabilir. "Bitti" ile kapanir; okutulan basarili kod sayisini dondurur.
Future<int> showContinuousScanner(
  BuildContext context, {
  required Future<String?> Function(String code) onCode,
  String? title,
}) async {
  final fake = debugBarcodeScanner;
  if (fake != null) {
    final code = await fake(context);
    if (code == null) return 0;
    return await onCode(code) == null ? 1 : 0;
  }
  final n = await showDialog<int>(
    context: context,
    barrierDismissible: false,
    builder: (_) => _BarcodeScannerDialog(onCode: onCode, title: title),
  );
  return n ?? 0;
}

/// Testlerde kamera yerine kullanilir: okunmus gibi davranilacak kodu dondurur.
@visibleForTesting
Future<String?> Function(BuildContext context)? debugBarcodeScanner;

/// Bir karede algilanan barkodlar arasindan ilk gecerli (bos olmayan) degeri secer.
String? firstValidBarcode(List<Barcode> barcodes) {
  for (final b in barcodes) {
    final v = b.rawValue;
    if (v != null && v.isNotEmpty) return v;
  }
  return null;
}

String _errorMessage(AppLocalizations l, MobileScannerException error) {
  switch (error.errorCode) {
    case MobileScannerErrorCode.permissionDenied:
      return l.coreScannerPermissionDenied;
    case MobileScannerErrorCode.unsupported:
      return l.coreScannerUnsupported;
    default:
      return l.coreScannerCameraFailed;
  }
}

class _BarcodeScannerDialog extends StatefulWidget {
  const _BarcodeScannerDialog({this.onCode, this.title});

  /// null: tek okutma (ilk kodda kapanir). Doluysa surekli okutma.
  final Future<String?> Function(String code)? onCode;

  /// Bos ise "Barkod okut".
  final String? title;

  @override
  State<_BarcodeScannerDialog> createState() => _BarcodeScannerDialogState();
}

class _BarcodeScannerDialogState extends State<_BarcodeScannerDialog>
    with WidgetsBindingObserver {
  final _controller =
      MobileScannerController(detectionSpeed: DetectionSpeed.noDuplicates);
  bool _handled = false;
  bool _closing = false;
  String? _error;

  // Surekli okutma durumu.
  bool _busy = false;
  int _count = 0;
  String? _last;
  String? _lastError;
  String? _recent; // ayni kodu ard arda iki kez islemesin
  DateTime _recentAt = DateTime(0);
  final _manual = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  /// Disaridan verilen controller'in yasam dongusunu MobileScanner yonetmez
  /// (mobile_scanner 7): uygulama arka plana gecince kamerayi biz durdururuz,
  /// donunce yeniden baslatiriz.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_closing || !_controller.value.hasCameraPermission) return;
    switch (state) {
      case AppLifecycleState.detached:
      case AppLifecycleState.hidden:
      case AppLifecycleState.paused:
        return;
      case AppLifecycleState.resumed:
        unawaited(_controller.start().catchError(_onControllerError));
      case AppLifecycleState.inactive:
        releaseCameraStreams();
        unawaited(_controller.stop());
    }
  }

  /// Once kamerayi durdur, sonra kapat: dialog giderken kamera acik kalmasin.
  /// Web'de akis izleri ayrica birakilir (mobile_scanner web stop() birakmiyor).
  Future<void> _close([String? code]) async {
    if (_closing) return;
    _closing = true;
    releaseCameraStreams();
    try {
      await _controller.stop();
    } catch (_) {
      // Bilincli: kamera zaten durmus olabilir; dialog yine kapanir.
    }
    if (!mounted) return;
    if (widget.onCode != null) {
      Navigator.pop(context, _count);
    } else {
      Navigator.pop(context, code);
    }
  }

  void _onDetect(BarcodeCapture capture) {
    final code = firstValidBarcode(capture.barcodes);
    if (code == null) return;
    _accept(code);
  }

  Future<void> _accept(String raw) async {
    final code = raw.trim();
    if (code.isEmpty) return;
    final onCode = widget.onCode;
    if (onCode == null) {
      if (_handled) return;
      _handled = true;
      HapticFeedback.mediumImpact();
      _close(code);
      return;
    }
    final now = DateTime.now();
    if (_busy ||
        (code == _recent && now.difference(_recentAt).inMilliseconds < 1500)) {
      return;
    }
    _recent = code;
    _recentAt = now;
    setState(() => _busy = true);
    String? err;
    try {
      err = await onCode(code);
    } catch (e) {
      err = mounted ? context.l10n.coreScannerCodeFailed('$e') : '$e';
    }
    if (!mounted) return;
    if (err == null) {
      HapticFeedback.mediumImpact();
      SystemSound.play(SystemSoundType.click);
    } else {
      HapticFeedback.heavyImpact();
    }
    setState(() {
      _busy = false;
      if (err == null) _count++;
      _last = code;
      _lastError = err;
    });
  }

  void _onControllerError(Object error) {
    if (!mounted) return;
    final l = context.l10n;
    setState(() => _error = error is MobileScannerException
        ? _errorMessage(l, error)
        : l.coreScannerCameraFailed);
  }

  Future<void> _retry() async {
    setState(() => _error = null);
    try {
      await _controller.start();
    } catch (e) {
      _onControllerError(e);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    // dispose kamerayi da kapatir; _close'tan gecmeyen yollar icin guvence.
    releaseCameraStreams();
    unawaited(_controller.dispose());
    _manual.dispose();
    super.dispose();
  }

  void _submitManual() {
    final t = _manual.text.trim();
    if (t.isEmpty) return;
    _manual.clear();
    _recent = null;
    _accept(t);
  }

  Widget _status(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final ok = _lastError == null;
    return Container(
      margin: const EdgeInsets.fromLTRB(12, 10, 12, 0),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: ok
            ? scheme.primary.withValues(alpha: 0.12)
            : scheme.error.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(children: [
        Icon(ok ? Icons.check_circle : Icons.error_outline,
            size: 18, color: ok ? scheme.primary : scheme.error),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
              ok
                  ? context.l10n.coreScannerAdded(_last ?? '')
                  : '$_last · $_lastError',
              maxLines: 2,
              overflow: TextOverflow.ellipsis),
        ),
        if (_busy)
          const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2)),
      ]),
    );
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    // Geri tusu / disari dokunma: once kamerayi durdurup sonra kapat.
    return PopScope(
      canPop: _closing,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _close();
      },
      child: _dialog(context, size),
    );
  }

  Widget _dialog(BuildContext context, Size size) {
    final l = context.l10n;
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: size.width < 640 ? size.width - 32 : 480,
        // Klavye (elle giris) acikken dialog ekrana sigsin.
        height: (() {
          final h = size.height - MediaQuery.viewInsetsOf(context).bottom;
          return (h < 640 ? h - 120 : 520.0).clamp(260.0, 560.0).toDouble();
        })(),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(children: [
                Expanded(
                    child: Text(widget.title ?? l.coreScannerTitle,
                        style: Theme.of(context).textTheme.titleLarge)),
                if (widget.onCode != null)
                  FilledButton(
                      onPressed: () => _close(),
                      child: Text(l.coreScannerDone(_count)))
                else
                  IconButton(
                      tooltip: l.commonClose,
                      icon: const Icon(Icons.close),
                      onPressed: () => _close()),
              ]),
            ),
            Expanded(
              child: Stack(children: [
                MobileScanner(
                  controller: _controller,
                  onDetect: _onDetect,
                  errorBuilder: (context, error) {
                    WidgetsBinding.instance
                        .addPostFrameCallback((_) => _onControllerError(error));
                    return const SizedBox.shrink();
                  },
                ),
                if (_error == null)
                  Center(
                    child: Container(
                      width: 240,
                      height: 140,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.white, width: 2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  )
                else
                  Container(
                    color: Theme.of(context).dialogTheme.backgroundColor ??
                        Theme.of(context).colorScheme.surface,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _retry,
                            icon: const Icon(Icons.refresh),
                            label: Text(l.commonRetry),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
            if (widget.onCode != null && _last != null) _status(context),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
              child: Text(
                widget.onCode == null
                    ? l.coreScannerHintSingle
                    : l.coreScannerHintContinuous,
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
                textAlign: TextAlign.center,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              child: TextField(
                controller: _manual,
                textInputAction: TextInputAction.done,
                decoration: InputDecoration(
                  isDense: true,
                  hintText: l.coreScannerManualHint,
                  suffixIcon: IconButton(
                    tooltip: l.coreAdd,
                    icon: const Icon(Icons.keyboard_return),
                    onPressed: _submitManual,
                  ),
                ),
                onSubmitted: (_) => _submitManual(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
