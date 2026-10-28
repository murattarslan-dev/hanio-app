import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../theme/app_theme.dart' show AppPaletteX;
import '../widgets/hanio_logo.dart';
import 'force_update.dart';

/// Guncelleme gerektiginde uygulamanin ustune engelleyici ekran koyar.
/// Alttaki uygulama durumunu korur (Offstage); zemin dokusu MaterialApp
/// builder'dan gelir, burada opak zemin yok.
class ForceUpdateGate extends StatelessWidget {
  const ForceUpdateGate({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String?>(
      valueListenable: ForceUpdate.required,
      builder: (context, min, _) {
        final blocked = min != null;
        return Stack(
          children: [
            Offstage(
                offstage: blocked,
                child: TickerMode(enabled: !blocked, child: child)),
            if (blocked) const Positioned.fill(child: _ForceUpdateView()),
          ],
        );
      },
    );
  }
}

class _ForceUpdateView extends StatefulWidget {
  const _ForceUpdateView();

  @override
  State<_ForceUpdateView> createState() => _ForceUpdateViewState();
}

class _ForceUpdateViewState extends State<_ForceUpdateView> {
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    // Android: ekran acilir acilmaz Play guncelleme sheet'ini dene.
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _update());
    }
  }

  Future<void> _update() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await ForceUpdate.update();
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    const web = kIsWeb;
    final android = !web && defaultTargetPlatform == TargetPlatform.android;
    final text = web
        ? 'Hanio\'nun yeni bir sürümü yayında. Sayfayı yenileyerek güncel sürüme geçebilirsiniz.'
        : 'Hanio\'nun yeni bir sürümü var. Devam etmek için uygulamayı güncelleyin.';
    final label = web ? 'Yenile' : 'Güncelle';
    return Material(
      type: MaterialType.transparency,
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: p.surface,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: p.shadowMd,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const HanioLogo(size: 56),
                    const SizedBox(height: 16),
                    Text('Güncelleme gerekli',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w700,
                            color: p.onSurface)),
                    const SizedBox(height: 8),
                    Text(text,
                        textAlign: TextAlign.center,
                        style: TextStyle(color: p.ink2)),
                    if (web || android) ...[
                      const SizedBox(height: 20),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          onPressed: _busy ? null : _update,
                          child: _busy
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child:
                                      CircularProgressIndicator(strokeWidth: 2))
                              : Text(label),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
