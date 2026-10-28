import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/hanio_logo.dart';
import 'device_frames.dart';
import 'onboarding_slides.dart';

/// Bir slaytin duyarli cizimi.
/// - Genis (>= 900): solda metin blogu, sagda tarayici cercevesinde gorsel.
/// - Dar: ustte telefon cercevesinde gorsel, altta metin blogu.
/// Marka slaytinda gorsel yerine teal marka paneli cizilir.
class OnboardingSlideView extends StatelessWidget {
  const OnboardingSlideView(
      {super.key, required this.slide, required this.wide});

  final OnboardingSlide slide;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    if (wide) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 48, vertical: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          Expanded(flex: 5, child: _TextBlock(slide: slide, wide: true)),
          const SizedBox(width: 48),
          Expanded(flex: 6, child: _visual(context)),
        ]),
      );
    }
    return LayoutBuilder(builder: (context, c) {
      final visualH = (c.maxHeight * 0.46).clamp(220.0, 420.0);
      return SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          SizedBox(height: visualH, child: _visual(context)),
          const SizedBox(height: 22),
          _TextBlock(slide: slide, wide: false),
        ]),
      );
    });
  }

  Widget _visual(BuildContext context) {
    if (slide.isBrand) {
      // Genis duzende panel tum yuksekligi kaplamasin; tarayici cercevesine
      // yakin bir oranla ortalansin.
      return wide
          ? const AspectRatio(aspectRatio: 1.3, child: _BrandPanel())
          : const _BrandPanel();
    }
    if (wide) return BrowserFrame(image: slide.webImage!);
    return Align(
      alignment: Alignment.bottomCenter,
      child: ClipRect(
        child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: PhoneFrame(image: slide.mobileImage!),
          ),
        ),
      ),
    );
  }
}

class _TextBlock extends StatelessWidget {
  const _TextBlock({required this.slide, required this.wide});

  final OnboardingSlide slide;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
            decoration: BoxDecoration(
                color: p.primaryTint, borderRadius: BorderRadius.circular(999)),
            child: Text(slide.eyebrow.toUpperCase(),
                style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .6,
                    color: p.primaryInk)),
          ),
          SizedBox(height: wide ? 18 : 12),
          Text(slide.title,
              style: TextStyle(
                  fontSize: wide ? 38 : 27,
                  fontWeight: FontWeight.w800,
                  height: 1.08,
                  letterSpacing: -1,
                  color: p.onSurface)),
          SizedBox(height: wide ? 16 : 10),
          Text(slide.body,
              style: TextStyle(
                  fontSize: wide ? 16 : 14.5, height: 1.6, color: p.ink2)),
          SizedBox(height: wide ? 22 : 16),
          for (final b in slide.bullets)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Row(children: [
                Container(
                  width: 30,
                  height: 30,
                  decoration: BoxDecoration(
                      color: p.primaryTint,
                      borderRadius: BorderRadius.circular(10)),
                  child: Icon(b.$1, size: 17, color: p.primaryInk),
                ),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(b.$2,
                        style: TextStyle(
                            fontSize: wide ? 15 : 14,
                            fontWeight: FontWeight.w600,
                            color: p.onSurface))),
              ]),
            ),
        ]);
  }
}

/// Giris ekranindaki marka paneliyle ayni dil: teal zemin, koyu logo kutusu,
/// istatistik satiri.
class _BrandPanel extends StatelessWidget {
  const _BrandPanel();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
        color: p.primary,
        borderRadius: BorderRadius.circular(22),
        boxShadow: p.shadowMd,
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(children: [
              Container(
                width: 48,
                height: 48,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                    color: const Color(0xFF0C3A30),
                    borderRadius: BorderRadius.circular(14)),
                child: const HanioLogo(size: 30, color: Color(0xFF57C79A)),
              ),
              const SizedBox(width: 12),
              const Text('Hanio',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 26,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.5)),
            ]),
            const Spacer(),
            Text('Saha satış, CRM\nve ön muhasebe.',
                style: TextStyle(
                    color: Colors.white.withValues(alpha: .95),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -.6)),
            const SizedBox(height: 22),
            Wrap(spacing: 28, runSpacing: 14, children: [
              _stat('%86', 'Tahsilat oranı'),
              _stat('6 modül', 'Tek panelde'),
              _stat('2 dk', 'İlk sipariş'),
            ]),
          ]),
    );
  }

  Widget _stat(String value, String label) => Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value,
                style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    fontWeight: FontWeight.w800)),
            Text(label,
                style: TextStyle(
                    color: Colors.white.withValues(alpha: .72), fontSize: 13)),
          ]);
}
