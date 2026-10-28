import 'package:flutter/material.dart';

import '../theme/app_theme.dart';
import '../utils/format.dart';

/// Fiyat girisinde KDV modu. Sunucu her zaman KDV HARIC fiyat saklar; KDV
/// dahil girilen tutar kayitta [vatExclusive] ile hariçe cevrilir.
enum VatMode { excl, incl }

/// KDV dahil tutardan KDV haric tutar (4 hane — numeric(18,4) ile ayni).
double vatExclusive(double incl, double ratePct) {
  if (ratePct <= 0) return incl;
  return (incl / (1 + ratePct / 100) * 10000).roundToDouble() / 10000;
}

/// KDV haric tutardan KDV dahil tutar (kurusa yuvarli; gosterim icin).
double vatInclusive(double excl, double ratePct) =>
    ((excl * (1 + ratePct / 100)) * 100).roundToDouble() / 100;

/// "KDV hariç | KDV dahil" secici. Mod degisince [onChanged] cagrilir; girilen
/// tutari yeni moda cevirmek cagiranin isidir (ayni fiyati korumak icin).
class VatModeToggle extends StatelessWidget {
  const VatModeToggle({super.key, required this.mode, required this.onChanged});
  final VatMode mode;
  final ValueChanged<VatMode> onChanged;

  @override
  Widget build(BuildContext context) {
    return SegmentedButton<VatMode>(
      showSelectedIcon: false,
      style: const ButtonStyle(visualDensity: VisualDensity.compact),
      segments: const [
        ButtonSegment(value: VatMode.excl, label: Text('KDV hariç')),
        ButtonSegment(value: VatMode.incl, label: Text('KDV dahil')),
      ],
      selected: {mode},
      onSelectionChanged: (s) => onChanged(s.first),
    );
  }
}

/// Girilen tutarin diger moddaki karsiligi: "KDV hariç 100,00 · KDV %20".
/// [rateLabel]: oran tek degilse (paket) "ort. %18,3" gibi metin.
class VatHint extends StatelessWidget {
  const VatHint({
    super.key,
    required this.mode,
    required this.amount,
    required this.ratePct,
    this.currency,
    this.rateLabel,
  });

  final VatMode mode;
  final double amount; // girilen tutar (mode cinsinden)
  final double ratePct;
  final String? currency;
  final String? rateLabel;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rate = rateLabel ?? '%${qty(ratePct)}';
    final text = mode == VatMode.incl
        ? 'Kaydedilecek KDV hariç fiyat: ${money(vatExclusive(amount, ratePct), currency: currency)}  ·  KDV $rate'
        : 'KDV dahil: ${money(vatInclusive(amount, ratePct), currency: currency)}  ·  KDV $rate';
    return Text(text,
        style: TextStyle(
            fontSize: 11.5,
            fontWeight:
                mode == VatMode.incl ? FontWeight.w700 : FontWeight.w500,
            color: mode == VatMode.incl ? p.primaryInk : p.ink3));
  }
}
