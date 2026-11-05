import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/widgets/brand_mark.dart';
import 'device_frames.dart';
import 'onboarding_slides.dart';

/// Bir slaytin duyarli cizimi.
/// - Genis (>= 900): solda metin blogu, sagda tarayici cercevesinde gorsel.
/// - Dar: ustte telefon cercevesinde gorsel, altta metin blogu.
/// Marka slaytinda gorsel yerine teal marka paneli cizilir.
/// Bu yuksekligin altinda genis duzen kaydirilabilir olur.
const _kWideMinHeight = 560.0;

class OnboardingSlideView extends StatelessWidget {
  const OnboardingSlideView(
      {super.key, required this.slide, required this.wide});

  final OnboardingSlide slide;
  final bool wide;

  @override
  Widget build(BuildContext context) {
    if (wide) {
      return LayoutBuilder(builder: (context, c) {
        const padding = EdgeInsets.symmetric(horizontal: 48, vertical: 12);
        if (c.maxHeight >= _kWideMinHeight) {
          return Padding(
            padding: padding,
            child:
                Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              Expanded(flex: 5, child: _TextBlock(slide: slide, wide: true)),
              const SizedBox(width: 48),
              Expanded(flex: 6, child: _visual(context)),
            ]),
          );
        }
        // Kisa pencere (yatay tablet, kucuk tarayici): metin tasmasin diye
        // kaydirilabilir; gorsel sabit yukseklikte.
        return SingleChildScrollView(
          padding: padding,
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            Expanded(flex: 5, child: _TextBlock(slide: slide, wide: true)),
            const SizedBox(width: 48),
            Expanded(
                flex: 6, child: SizedBox(height: 340, child: _visual(context))),
          ]),
        );
      });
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
            const BrandMarkRow(box: 48, fontSize: 26),
            const Spacer(),
            Text('Saha satış, CRM\nve ön muhasebe.',
                style: TextStyle(
                    color: p.onPrimary.withValues(alpha: .95),
                    fontSize: 24,
                    fontWeight: FontWeight.w800,
                    height: 1.15,
                    letterSpacing: -.6)),
            const SizedBox(height: 22),
            const Wrap(spacing: 28, runSpacing: 14, children: [
              BrandStat('%86', 'Tahsilat oranı'),
              BrandStat('6 modül', 'Tek panelde'),
              BrandStat('2 dk', 'İlk sipariş'),
            ]),
          ]),
    );
  }
}
