import 'dart:math' as math;

import 'package:flutter/animation.dart' show Curves;

enum AssistantMood { idle, listening, thinking, speaking }

/// Asistan ikonunun [t] saniyesindeki durusu (tasarim: Ikon.dc.html; olculer
/// 64 birimlik cizim alaninda). Saf hesap: cizim ve golden'lar bunu kullanir.
class IconPose {
  const IconPose(
      {required this.headAngle,
      required this.eyeOpen,
      required this.lookX,
      required this.lookY,
      required this.ringScale,
      required this.ringOpacity,
      required this.bars});

  /// Radyan.
  final double headAngle;

  /// 1 acik, 0.12 kapali.
  final double eyeOpen;
  final double lookX;
  final double lookY;
  final double ringScale;
  final double ringOpacity;

  /// Konusurken agizdaki bes cubugun dikey olcegi.
  final List<double> bars;

  factory IconPose.at(AssistantMood mood, double t) {
    // Bosta ilk 6 saniye etrafa bakar, sonra yalniz goz kirpar (ana sayfada
    // surekli cizim yapilmasin).
    final idleRest = mood == AssistantMood.idle && t % _idleLoop >= _sway;
    final sway = idleRest ? 0.0 : t % _sway / _sway;
    final think = mood == AssistantMood.thinking ? _pingPong(t / 1.6) : null;
    final ring = t % 1.8 / 1.8;
    final ringEase = Curves.easeOut.transform(ring);
    return IconPose(
      headAngle: (-2 + 5 * _pingPong(sway)) * math.pi / 180,
      eyeOpen: _blinkAt(t),
      lookX: think != null
          ? -3 + 7 * think
          : (mood == AssistantMood.idle ? _gaze(sway) : 0),
      lookY: think != null ? -2 - think : 0,
      ringScale: .8 + .45 * ringEase,
      ringOpacity: .5 * (1 - ringEase),
      bars: [
        for (var i = 0; i < 5; i++) .45 + .8 * _pingPong((t + .17 * i) / .7),
      ],
    );
  }

  static const _sway = 6.0;
  static const _blink = 4.2;
  static const _blinkStart = _blink * .92;
  static const _idleLoop = _blink * 7; // 29,4 sn

  /// 0 -> 1 -> 0, her yari yumusak gecisli.
  static double _pingPong(double phase) {
    final p = phase % 1;
    return Curves.easeInOut.transform(p < .5 ? p * 2 : (1 - p) * 2);
  }

  static double _blinkAt(double t) {
    final p = t % _blink / _blink;
    if (p < .92) return 1;
    return p < .955
        ? 1 - .88 * (p - .92) / .035
        : .12 + .88 * (p - .955) / .045;
  }

  static double _gaze(double p) {
    double move(double from, double to, double a, double b) =>
        from + (to - from) * Curves.easeInOut.transform((p - a) / (b - a));
    if (p < .30) return 0;
    if (p < .38) return move(0, -4, .30, .38);
    if (p < .52) return -4;
    if (p < .62) return move(-4, 4, .52, .62);
    if (p < .78) return 4;
    if (p < .88) return move(4, 0, .78, .88);
    return 0;
  }

  /// Bir sonraki cizime kadar beklenecek sure (sn). Bosta dinlenirken goz
  /// kirpmaya kadar HIC kare istenmez.
  static double nextFrameIn(AssistantMood mood, double t) {
    const fast = 1 / 30;
    if (mood != AssistantMood.idle) return fast;
    final loop = t % _idleLoop, blink = t % _blink;
    final blinking = blink >= _blinkStart;
    if (blinking) return fast;
    if (loop < _sway) {
      final p = loop / _sway;
      final looking = (p >= .30 && p < .38) ||
          (p >= .52 && p < .62) ||
          (p >= .78 && p < .88);
      return looking ? fast : 1 / 12;
    }
    return math.min(_blinkStart - blink, _idleLoop - loop) + .001;
  }
}
