import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../data/partner_insights.dart';
import '../../../../l10n/l10n.dart';

/// Partner ekranlarinin tasarim prototipiyle birebir ortusen kucuk parcalari.
/// Renkler DAIMA `context.palette`'ten gelir; burada hex yok.

// ---------------------------------------------------------------------------
// Para bicimleri ("186.400,50 TRY", "1,2 Mn TRY"). Uygulamanin geri kalaniyla
// ayni: simge yerine para birimi kodu (Figtree'de TL simgesi yok, kutu cikar).
// Kurus yuvarlanmaz (cari bakiye kurusu kurusuna gosterilir).
// ---------------------------------------------------------------------------
String tl(dynamic v) => money(parseNum(v) ?? 0, currency: 'TRY');

String tlCompact(dynamic v) {
  final d = parseNum(v) ?? 0;
  final a = d.abs();
  if (a >= 1000000) {
    return '${(d / 1000000).toStringAsFixed(1).replaceAll('.', ',')} Mn TRY';
  }
  if (a >= 10000) return '${(d / 1000).round()} B TRY';
  return tl(d);
}

// ---------------------------------------------------------------------------
// Net bakiye: renk + etiket (prototip netKind: alacak / borc / none)
// ---------------------------------------------------------------------------
enum NetKind { receivable, payable, settled }

class PartnerNet {
  const PartnerNet(this.amount, this.kind);

  final double amount;
  final NetKind kind;

  factory PartnerNet.of(Map<String, dynamic> m) {
    final d = parseNum(m['current_balance']) ?? 0;
    if (d > 0) return PartnerNet(d, NetKind.receivable);
    if (d < 0) return PartnerNet(d, NetKind.payable);
    return const PartnerNet(0, NetKind.settled);
  }

  String get text => tl(amount.abs());

  /// Yon etiketi: renge ek olarak yaziyla. Pozitif bakiye (borc kaydi fazla)
  /// partnerin bize borcudur = bizim alacagimiz.
  String label(AppLocalizations l) => switch (kind) {
        NetKind.receivable => l.partnersNetReceivable,
        NetKind.payable => l.partnersNetPayable,
        NetKind.settled => l.partnersNetSettled,
      };

  /// "1.500,00 TRY · Alacak" — kapali bakiyede yalniz tutar.
  String labeledText(AppLocalizations l) =>
      kind == NetKind.settled ? text : '$text · ${label(l)}';

  Color color(AppPalette p) => switch (kind) {
        NetKind.receivable => p.primaryInk,
        NetKind.payable => p.accentInk,
        NetKind.settled => p.ink3,
      };
}

/// Rol cipleri: Musteri (teal) / Tedarikci (amber).
List<Widget> partnerRoleChips(AppLocalizations l, Map<String, dynamic> m) => [
      if (m['is_customer'] == true) HanioChip(l.partnersRoleCustomer),
      if (m['is_supplier'] == true)
        HanioChip(l.partnersRoleSupplier, tone: HanioTone.amber),
      if (isPassivePartner(m))
        HanioChip(l.partnersStatusPassive, tone: HanioTone.neutral),
    ];

/// Pasif partner: silinmez; teklif/siparis secicilerinde listelenmez.
bool isPassivePartner(Map<String, dynamic> m) =>
    (m['status'] ?? '') == 'passive';

/// "Borçlu" kirmizi rozeti — YALNIZCA vadesi gecmis odemesi olan partnerlerde.
/// [amount] verilirse gecikmis toplam da yazilir ("Borçlu · 12 B TRY").
class PartnerDebtorChip extends StatelessWidget {
  const PartnerDebtorChip({super.key, this.amount});
  final double? amount;

  @override
  Widget build(BuildContext context) => HanioChip(
      amount == null || amount! <= 0
          ? context.l10n.partnersDebtorChip
          : context.l10n.partnersDebtorChipAmount(tlCompact(amount)),
      tone: HanioTone.danger);
}

// ---------------------------------------------------------------------------
// Bolum basligi satiri: UPPERCASE etiket + sayac + aksiyon
// ---------------------------------------------------------------------------
class PartnerSectionHeader extends StatelessWidget {
  const PartnerSectionHeader(
      {super.key, required this.label, this.count, this.trailing});

  final String label;
  final int? count;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Row(children: [
      Flexible(flex: 3, child: HanioSectionLabel(label)),
      if (count != null) ...[
        const SizedBox(width: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
          decoration: BoxDecoration(
              color: p.surfaceAlt, borderRadius: BorderRadius.circular(999)),
          child: Text('$count',
              style: context.type.caption
                  .copyWith(fontWeight: FontWeight.w800, color: p.ink2)),
        ),
      ],
      const SizedBox(width: 10),
      // Sondaki ozet (orn. vadesi gecen toplam) dar ekranda kucultulur.
      Expanded(
        flex: 2,
        child: trailing == null
            ? const SizedBox.shrink()
            : Align(
                alignment: Alignment.centerRight,
                child: FittedBox(fit: BoxFit.scaleDown, child: trailing),
              ),
      ),
    ]);
  }
}

/// Kucuk teal buton (prototip: tint zemin + teal kenarlik, "Kişi Ekle").
class PartnerTintButton extends StatelessWidget {
  const PartnerTintButton(
      {super.key, required this.label, required this.icon, this.onPressed});

  final String label;
  final IconData icon;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: p.primaryTint,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onPressed,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: p.primary),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, size: 15, color: p.primaryInk),
            const SizedBox(width: 6),
            Text(label,
                style: context.type.label.copyWith(
                    fontWeight: FontWeight.w800, color: p.primaryInk)),
          ]),
        ),
      ),
    );
  }
}

/// Kare ikon butonu (satir sonu duzenle/sil). Dokunma hedefi 44 dp.
class PartnerIconButton extends StatelessWidget {
  const PartnerIconButton(
      {super.key,
      required this.icon,
      required this.tooltip,
      this.onPressed,
      this.danger = false,
      this.size = 44});

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool danger;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: _box(p),
      ),
    );
  }

  Widget _box(AppPalette p) {
    return Material(
      color: p.surfaceAlt,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onPressed,
        child: Container(
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(9),
            border: Border.all(color: p.line2),
          ),
          child: Icon(icon, size: 17, color: danger ? p.danger : p.ink3),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// "Bize Ödemeler" cubuk grafigi
// ---------------------------------------------------------------------------
class PartnerBarChart extends StatelessWidget {
  const PartnerBarChart({super.key, required this.bars, this.height = 118});

  final List<PartnerMonthBar> bars;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    if (bars.isEmpty) return const SizedBox.shrink();
    final maxV = bars.map((b) => b.value).reduce((a, b) => a > b ? a : b);
    Color toneColor(BarTone t) => switch (t) {
          BarTone.soft => p.bar,
          BarTone.mid => p.bar2,
          BarTone.strong => p.accent,
        };
    // Cubuk + bosluk + etiket TAM olarak [height] etsin (tasma olmasin).
    const labelH = 16.0;
    const gap = 8.0;
    const minBar = 8.0;
    final barMax = height - labelH - gap;
    return SizedBox(
      height: height,
      child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        for (var i = 0; i < bars.length; i++) ...[
          Expanded(
            child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
              Container(
                constraints: const BoxConstraints(maxWidth: 34),
                height: (maxV <= 0 ? 0.0 : bars[i].value / maxV) *
                        (barMax - minBar) +
                    minBar,
                decoration: BoxDecoration(
                  color: toneColor(bars[i].tone),
                  borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(7), bottom: Radius.circular(3)),
                ),
              ),
              const SizedBox(height: gap),
              SizedBox(
                height: labelH,
                child: Text(bars[i].label,
                    maxLines: 1,
                    overflow: TextOverflow.clip,
                    style: context.type.micro
                        .copyWith(fontWeight: FontWeight.w400, height: 1.2)),
              ),
            ]),
          ),
          if (i != bars.length - 1) const SizedBox(width: 12),
        ],
      ]),
    );
  }
}

/// "En Çok Aldığı Ürünler" ilerleme cubugu satiri.
class PartnerProductBar extends StatelessWidget {
  const PartnerProductBar(
      {super.key,
      required this.name,
      required this.quantity,
      required this.ratio,
      this.top = false});

  final String name;
  final double quantity;
  final double ratio;
  final bool top;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
        Expanded(
          child: Text(name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.body.copyWith(fontWeight: FontWeight.w600)),
        ),
        const SizedBox(width: 10),
        Text(context.l10n.partnersProductQty(qty(quantity)),
            style: context.type.bodySm.copyWith(color: p.ink3)),
      ]),
      const SizedBox(height: 7),
      ClipRRect(
        borderRadius: BorderRadius.circular(999),
        child: LinearProgressIndicator(
          value: ratio.clamp(0.0, 1.0),
          minHeight: 8,
          backgroundColor: p.surfaceAlt,
          valueColor: AlwaysStoppedAnimation(top ? p.accent : p.primary),
        ),
      ),
    ]);
  }
}
