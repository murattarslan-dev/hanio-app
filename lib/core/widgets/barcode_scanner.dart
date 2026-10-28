import 'dart:async';

import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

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

String _errorMessage(MobileScannerException error) {
  switch (error.errorCode) {
    case MobileScannerErrorCode.permissionDenied:
      return 'Kamera izni verilmedi. Ayarlardan izin verip tekrar deneyin.';
    case MobileScannerErrorCode.unsupported:
      return 'Bu cihazda kamera taraması desteklenmiyor.';
    default:
      return 'Kamera açılamadı. Tekrar deneyin.';
  }
}

class _BarcodeScannerDialog extends StatefulWidget {
  const _BarcodeScannerDialog();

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
    } catch (_) {}
    if (mounted) Navigator.pop(context, code);
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final code = firstValidBarcode(capture.barcodes);
    if (code == null) return;
    _handled = true;
    _close(code);
  }

  void _onControllerError(Object error) {
    if (!mounted) return;
    setState(() => _error = error is MobileScannerException
        ? _errorMessage(error)
        : 'Kamera açılamadı. Tekrar deneyin.');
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
    super.dispose();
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
    return Dialog(
      insetPadding: const EdgeInsets.all(16),
      child: SizedBox(
        width: size.width < 640 ? size.width - 32 : 480,
        height: size.height < 640 ? size.height - 120 : 520,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 8, 4),
              child: Row(children: [
                Expanded(
                    child: Text('Barkod okut',
                        style: Theme.of(context).textTheme.titleLarge)),
                IconButton(
                    icon: const Icon(Icons.close), onPressed: () => _close()),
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
                            label: const Text('Tekrar dene'),
                          ),
                        ]),
                      ),
                    ),
                  ),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(12),
              child: Text(
                'Barkodu cerceve icine hizalayin, otomatik okunacak.',
                style: TextStyle(color: Theme.of(context).colorScheme.outline),
                textAlign: TextAlign.center,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
