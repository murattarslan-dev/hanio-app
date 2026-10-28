import 'dart:async';

import 'package:flutter/material.dart';

class _Slide {
  const _Slide(this.icon, this.title, this.subtitle);
  final IconData icon;
  final String title;
  final String subtitle;
}

/// Uygulama tanitim slider'i (otomatik gecisli). Web + mobil ortak.
class IntroSlider extends StatefulWidget {
  const IntroSlider({super.key, this.height = 172});

  final double height;

  @override
  State<IntroSlider> createState() => _IntroSliderState();
}

class _IntroSliderState extends State<IntroSlider> {
  final _controller = PageController();
  Timer? _timer;
  int _index = 0;

  static const _slides = <_Slide>[
    _Slide(Icons.insights_outlined, 'Hanio ile işini yönet',
        'Sirket verinle konusan asistan; her sey tek yerde.'),
    _Slide(Icons.route_outlined, 'Sahayi kontrol et',
        'Ziyaret, siparis ve tahsilati saha ekibinle canli takip et.'),
    _Slide(Icons.savings_outlined, 'Nakit akisini gor',
        'Kasa, cek ve vadeli tahsilat; bakiyen her an elinin altinda.'),
  ];

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 4), (_) {
      if (!mounted) return;
      final next = (_index + 1) % _slides.length;
      _controller.animateToPage(next,
          duration: const Duration(milliseconds: 450), curve: Curves.easeInOut);
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SizedBox(
          height: widget.height,
          child: PageView.builder(
            controller: _controller,
            itemCount: _slides.length,
            onPageChanged: (i) => setState(() => _index = i),
            itemBuilder: (context, i) => _SlideCard(_slides[i]),
          ),
        ),
        const SizedBox(height: 10),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_slides.length, (i) {
            final active = i == _index;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 250),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 22 : 8,
              height: 8,
              decoration: BoxDecoration(
                color: active
                    ? const Color(0xFF0F766E)
                    : Theme.of(context).colorScheme.outlineVariant,
                borderRadius: BorderRadius.circular(4),
              ),
            );
          }),
        ),
      ],
    );
  }
}

class _SlideCard extends StatelessWidget {
  const _SlideCard(this.slide);
  final _Slide slide;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 2),
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(20),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF0F766E), Color(0xFF0C3A30)],
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(slide.title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 19,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                Text(slide.subtitle,
                    style: const TextStyle(
                        color: Color(0xFF9FE1CB), fontSize: 14, height: 1.35)),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Icon(slide.icon,
              color: Colors.white.withValues(alpha: 0.9), size: 56),
        ],
      ),
    );
  }
}
