import 'package:flutter/widgets.dart';

/// Mobil kabuktaki yuzen hub'in (Anasayfa + menu) ekranin altinda kapladigi
/// serit: hub yuksekligi + alt bosluk + kucuk ara + cihazin alt guvenli alani.
/// Kabuk saglar; geniste (web, hub yok) ve klavye acikken (hub gizli) 0'dir.
///
/// Sabit alt cubuklar (Kaydet/Vazgec gibi) bu kadar alttan bosluk birakir ki
/// hub'in altinda kalmasinlar: bkz. `HanioBottomBar`.
class HubInset extends InheritedWidget {
  const HubInset({super.key, required this.height, required super.child});

  final double height;

  /// Hub'in kendisi (ic bosluk + 44px dugme) ve ekran altina uzakligi.
  static const hubHeight = 58.0;
  static const hubBottom = 14.0;

  /// Asistan acikken hub'in dugmeleri daha buyuktur (56 + ic bosluk).
  static const assistantHubHeight = 70.0;

  /// Hub ile ustundeki icerik arasindaki ara.
  static const gap = 10.0;

  static double of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<HubInset>()?.height ?? 0;

  @override
  bool updateShouldNotify(HubInset oldWidget) => oldWidget.height != height;
}
