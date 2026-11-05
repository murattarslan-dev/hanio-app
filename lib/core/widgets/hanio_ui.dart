import 'package:flutter/material.dart';

import '../analytics/ux_metrics.dart';
import '../shell/hub_inset.dart';
import '../theme/app_theme.dart';

/// # Hanio UI Kit
///
/// Tasarım prototipinin görsel dilini TEK yerde kodlayan paylaşılan bileşenler.
/// Amaç: her ekran aynı yapı taşlarından kurulsun ki radius/padding/gölge asla
/// ekrandan ekrana kaymasın. Yeni ekran çizerken ham `Container` yerine bu
/// bileşenleri kullan. Renkler `context.palette`'ten gelir.
///
/// SABİT ÖLÇEKLER (bunları burada değiştir, her ekran otomatik alır):
/// - Kart radius 18, satır-kartı radius 16, küçük kutu 14, input 12, çip 999.
/// - Kart padding 18; satır-kartı padding 14.
/// - Kartlar arası boşluk 12; gövde alt boşluğu 116 (yüzen hub için).

// ---------------------------------------------------------------------------
// Ölçek sabitleri
// ---------------------------------------------------------------------------
class HanioScale {
  HanioScale._();
  static const cardRadius = 18.0;
  static const rowRadius = 16.0;
  static const boxRadius = 14.0;
  static const cardPad = 18.0;
  static const rowPad = 14.0;
  static const gap = 12.0;
  static const bodyBottom = 116.0; // yüzen hub'ı geçmek için
}

String initialsOf(String s) {
  final t = s.trim();
  if (t.isEmpty) return '?';
  return t
      .split(RegExp(r'\s+'))
      .take(2)
      .map((e) => e.isEmpty ? '' : e[0])
      .join()
      .toUpperCase();
}

// ---------------------------------------------------------------------------
// Gövde sarmalayıcı — kaydırılabilir ekran içeriği + doğru alt boşluk
// ---------------------------------------------------------------------------
class HanioBody extends StatelessWidget {
  const HanioBody(
      {super.key,
      required this.children,
      this.gap = HanioScale.gap,
      this.controller,
      this.eager = false,
      this.physics = const AlwaysScrollableScrollPhysics()});

  final List<Widget> children;
  final double gap;
  final ScrollController? controller;

  /// Varsayilan her zaman kaydirilabilir: kisa icerikte de RefreshIndicator
  /// (asagi cekip yenileme) calissin.
  final ScrollPhysics physics;

  /// Tum cocuklar hemen kurulur (bolume kaydirma: Scrollable.ensureVisible).
  /// Kisa, kart tabanli sayfalar icin; uzun listelerde kullanma.
  final bool eager;

  @override
  Widget build(BuildContext context) {
    final spaced = <Widget>[];
    for (var i = 0; i < children.length; i++) {
      spaced.add(children[i]);
      if (i != children.length - 1) spaced.add(SizedBox(height: gap));
    }
    // Hub yalniz liste ekranlarinda: oradaysa altinda kalmamak icin genis
    // bosluk, yoksa (detay/form) yalniz guvenli alan + kucuk bosluk.
    // Hub alani (guvenli alan dahil) + 24: son kart hub'in altinda kalmasin.
    final hub = HubInset.of(context);
    final bottom = hub > 0
        ? (hub + 24 > HanioScale.bodyBottom ? hub + 24 : HanioScale.bodyBottom)
        : 24 + MediaQuery.viewPaddingOf(context).bottom;
    final padding = EdgeInsets.fromLTRB(16, 16, 16, bottom);
    if (eager) {
      return SingleChildScrollView(
        controller: controller,
        physics: physics,
        padding: padding,
        child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch, children: spaced),
      );
    }
    return ListView(
      controller: controller,
      physics: physics,
      padding: padding,
      children: spaced,
    );
  }
}

// ---------------------------------------------------------------------------
// Kart
// ---------------------------------------------------------------------------
class HanioCard extends StatelessWidget {
  const HanioCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(HanioScale.cardPad),
    this.radius = HanioScale.cardRadius,
    this.onTap,
    this.color,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final double radius;
  final VoidCallback? onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final box = Container(
      decoration: BoxDecoration(
        color: color ?? p.surface,
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: padding,
      child: child,
    );
    if (onTap == null) return box;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(radius),
      child: InkWell(
          borderRadius: BorderRadius.circular(radius),
          onTap: onTap,
          child: box),
    );
  }
}

/// Üstünde UPPERCASE bölüm etiketi (+ opsiyonel aksiyon) olan kart.
class HanioSectionCard extends StatelessWidget {
  const HanioSectionCard(
      {super.key, required this.label, required this.child, this.action});

  final String label;
  final Widget child;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return HanioCard(
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: HanioSectionLabel(label)),
          if (action != null) action!,
        ]),
        const SizedBox(height: 12),
        child,
      ]),
    );
  }
}

class HanioSectionLabel extends StatelessWidget {
  const HanioSectionLabel(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: 12,
        fontWeight: FontWeight.w800,
        letterSpacing: 0.6,
        color: context.palette.ink3,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Çip / rozet
// ---------------------------------------------------------------------------
enum HanioTone { teal, amber, danger, neutral }

class HanioChip extends StatelessWidget {
  const HanioChip(this.label,
      {super.key, this.tone = HanioTone.teal, this.icon});

  final String label;
  final HanioTone tone;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final (bg, fg) = switch (tone) {
      HanioTone.teal => (p.primaryTint, p.primaryInk),
      HanioTone.amber => (p.accentBg, p.accentInk),
      HanioTone.danger => (p.dangerBg, p.danger),
      HanioTone.neutral => (p.surfaceAlt, p.ink2),
    };
    return Container(
      padding:
          EdgeInsets.symmetric(horizontal: icon == null ? 9 : 8, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        if (icon != null) ...[
          Icon(icon, size: 12, color: fg),
          const SizedBox(width: 4)
        ],
        // Dar alanda (satir sonu, kart basligi) cip tasmasin, kirpilsin.
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Avatar (baş harfler) — teal tint zemin
// ---------------------------------------------------------------------------
class HanioAvatar extends StatelessWidget {
  const HanioAvatar(this.text, {super.key, this.size = 44, this.icon});

  final String text;
  final double size;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
          color: p.primaryTint,
          borderRadius: BorderRadius.circular(size * 0.29)),
      child: icon != null
          ? Icon(icon, color: p.primaryInk, size: size * 0.5)
          : Text(initialsOf(text),
              style: TextStyle(
                  color: p.primaryInk,
                  fontWeight: FontWeight.w800,
                  fontSize: size * 0.34)),
    );
  }
}

// ---------------------------------------------------------------------------
// Liste satır kartı — tüm liste ekranlarının ortak satırı
// ---------------------------------------------------------------------------
class HanioListCard extends StatelessWidget {
  const HanioListCard({
    super.key,
    this.leading,
    required this.title,
    this.subtitle,
    this.trailing,
    this.footer,
    this.onTap,
  });

  final Widget? leading;
  final Widget title;
  final Widget? subtitle;
  final Widget? trailing;
  final Widget? footer;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioCard(
      radius: HanioScale.rowRadius,
      padding: const EdgeInsets.all(HanioScale.rowPad),
      onTap: onTap,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        // Sag blok (tutar, rozet) en fazla satirin %45'ini alir: uzun tutar
        // basligi sifira sikistirmasin. Icindeki metinler kirpilir/kuculur.
        LayoutBuilder(
            builder: (context, c) => Row(children: [
                  if (leading != null) ...[leading!, const SizedBox(width: 12)],
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          DefaultTextStyle.merge(
                            style: TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w800,
                                color: p.onSurface),
                            child: title,
                          ),
                          if (subtitle != null) ...[
                            const SizedBox(height: 2),
                            DefaultTextStyle.merge(
                              style: TextStyle(fontSize: 12.5, color: p.ink3),
                              child: subtitle!,
                            ),
                          ],
                        ]),
                  ),
                  if (trailing != null) ...[
                    const SizedBox(width: 10),
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: c.maxWidth * 0.45),
                      child: trailing!,
                    ),
                  ],
                ])),
        if (footer != null) ...[
          const SizedBox(height: 11),
          Divider(height: 1, color: p.line),
          const SizedBox(height: 10),
          footer!,
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Bilgi satırı (detay) — ikon kutusu + etiket/değer
// ---------------------------------------------------------------------------
class HanioInfoRow extends StatelessWidget {
  const HanioInfoRow(
      {super.key,
      required this.icon,
      required this.label,
      required this.value,
      this.divider = true});

  final IconData icon;
  final String label;
  final String value;
  final bool divider;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: divider
          ? BoxDecoration(border: Border(bottom: BorderSide(color: p.line)))
          : null,
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(children: [
        Container(
          width: 36,
          height: 36,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: p.surfaceAlt, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: 16, color: p.ink2),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(label, style: TextStyle(fontSize: 11.5, color: p.ink3)),
            const SizedBox(height: 1),
            Text(value,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: p.onSurface)),
          ]),
        ),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// KPI kutucuğu + 2'li grid
// ---------------------------------------------------------------------------
class HanioKpiTile extends StatelessWidget {
  const HanioKpiTile(
      {super.key, required this.label, required this.value, this.valueColor});

  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return HanioCard(
      padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 15),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                fontSize: 12, color: p.ink3, fontWeight: FontWeight.w600)),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(value,
              style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: valueColor ?? p.onSurface,
                  letterSpacing: -0.3)),
        ),
      ]),
    );
  }
}

/// KPI kutucuklarını 2'li grid'e dizer.
class HanioKpiGrid extends StatelessWidget {
  const HanioKpiGrid({super.key, required this.tiles, this.columns = 2});

  final List<HanioKpiTile> tiles;
  final int columns;

  @override
  Widget build(BuildContext context) {
    final rows = <Widget>[];
    for (var i = 0; i < tiles.length; i += columns) {
      final slice = tiles.sublist(i, (i + columns).clamp(0, tiles.length));
      // IntrinsicHeight: satirin yuksekligini en yuksek kutucuga sabitler, boylece
      // CrossAxisAlignment.stretch (kutucuklar esit yukseklik) SINIRSIZ yukseklik
      // baglamlarinda da (ListView icinde) "infinite height" atmadan calisir.
      // IntrinsicHeight: satirin yuksekligini en yuksek kutucuga sabitler, boylece
      // CrossAxisAlignment.stretch (kutucuklar esit yukseklik) SINIRSIZ yukseklik
      // baglamlarinda da (ListView icinde) "infinite height" atmadan calisir.
      rows.add(IntrinsicHeight(
        child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          for (var j = 0; j < columns; j++) ...[
            Expanded(child: j < slice.length ? slice[j] : const SizedBox()),
            if (j != columns - 1) const SizedBox(width: 10),
          ],
        ]),
      ));
      if (i + columns < tiles.length) rows.add(const SizedBox(height: 10));
    }
    return Column(children: rows);
  }
}

// ---------------------------------------------------------------------------
// Boş / hata durumları
// ---------------------------------------------------------------------------
class HanioEmptyState extends StatelessWidget {
  const HanioEmptyState(
      {super.key,
      required this.icon,
      required this.title,
      this.subtitle,
      this.action});

  final IconData icon;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 34),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HanioScale.rowRadius),
        border: Border.all(color: p.line2),
      ),
      child: Column(children: [
        Icon(icon, size: 30, color: p.ink3),
        const SizedBox(height: 12),
        Text(title,
            textAlign: TextAlign.center,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: p.onSurface)),
        if (subtitle != null) ...[
          const SizedBox(height: 5),
          Text(subtitle!,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: p.ink3)),
        ],
        if (action != null) ...[const SizedBox(height: 14), action!],
      ]),
    );
  }
}

class HanioError extends StatelessWidget {
  const HanioError({super.key, this.message, this.onRetry});
  final String? message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Center(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.error_outline, color: p.danger, size: 30),
        const SizedBox(height: 10),
        Text(message ?? 'Bir hata oluştu',
            textAlign: TextAlign.center, style: TextStyle(color: p.ink2)),
        if (onRetry != null) ...[
          const SizedBox(height: 12),
          FilledButton(
              onPressed: () {
                UxMetrics.errorRetry();
                onRetry!();
              },
              child: const Text('Tekrar dene')),
        ],
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Yatay filtre çipleri (liste üstü)
// ---------------------------------------------------------------------------
class HanioFilter {
  const HanioFilter(this.value, this.label, {this.count});
  final String value;
  final String label;
  final int? count;
}

class HanioFilterChips extends StatelessWidget {
  const HanioFilterChips(
      {super.key,
      required this.filters,
      required this.selected,
      required this.onSelect});

  final List<HanioFilter> filters;
  final String selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(children: [
        for (final f in filters)
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _chip(context, p, f),
          ),
      ]),
    );
  }

  Widget _chip(BuildContext context, AppPalette p, HanioFilter f) {
    final on = f.value == selected;
    return Semantics(
      button: true,
      selected: on,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => onSelect(f.value),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
            decoration: BoxDecoration(
              color: on ? p.primary : p.surface,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: on ? p.primary : p.line2),
              boxShadow: on ? null : p.shadowSm,
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Text(f.label,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: on ? p.onPrimary : p.ink2)),
              if (f.count != null) ...[
                const SizedBox(width: 6),
                Text('${f.count}',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color:
                            on ? p.onPrimary.withValues(alpha: 0.85) : p.ink3)),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Butonlar (tasarım stili)
// ---------------------------------------------------------------------------
class HanioButton extends StatelessWidget {
  const HanioButton(this.label,
      {super.key,
      this.icon,
      this.onPressed,
      this.tone = HanioTone.teal,
      this.expand = false,
      this.loading = false});

  final String label;
  final IconData? icon;

  /// null ise dugme pasif gorunur (soluk) ve dokunulmaz.
  final VoidCallback? onPressed;
  final HanioTone tone;
  final bool expand;

  /// true iken dugme kilitlenir ve ikon yerine ilerleme gostergesi cikar:
  /// kaydetme/istek surerken cift gonderimi engeller.
  final bool loading;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final teal = tone == HanioTone.teal;
    final enabled = onPressed != null && !loading;
    final bg = teal ? p.primary : p.surfaceAlt;
    final fg = teal ? p.onPrimary : p.ink2;
    final child = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (loading) ...[
          SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: fg)),
          const SizedBox(width: 9)
        ] else if (icon != null) ...[
          Icon(icon, size: 17, color: fg),
          const SizedBox(width: 7)
        ],
        Flexible(
          child: Text(label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 14.5, fontWeight: FontWeight.w800, color: fg)),
        ),
      ],
    );
    return Semantics(
      button: true,
      enabled: enabled,
      child: Opacity(
        opacity: enabled || loading ? 1 : 0.45,
        child: Material(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: enabled ? onPressed : null,
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(12),
                border: teal ? null : Border.all(color: p.line2),
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}

/// Filtre/arama aktifken sonuc yoksa: "ilk kaydi ekle" yerine bunu goster.
class HanioNoResults extends StatelessWidget {
  const HanioNoResults(
      {super.key,
      this.title = 'Sonuç yok',
      this.subtitle = 'Arama ya da filtrelere uyan kayıt bulunamadı.',
      this.onClear});

  final String title;
  final String subtitle;

  /// "Filtreleri temizle" eylemi; null ise dugme cikmaz.
  final VoidCallback? onClear;

  @override
  Widget build(BuildContext context) => HanioEmptyState(
        icon: Icons.search_off,
        title: title,
        subtitle: subtitle,
        action: onClear == null
            ? null
            : OutlinedButton.icon(
                onPressed: () {
                  UxMetrics.clearFilters();
                  onClear!();
                },
                icon: const Icon(Icons.filter_alt_off_outlined, size: 18),
                label: const Text('Filtreleri temizle')),
      );
}

// ---------------------------------------------------------------------------
// Form alanı etiketi + sarmalayıcı (tasarım input stili tema'dan gelir)
// ---------------------------------------------------------------------------
class HanioField extends StatelessWidget {
  const HanioField({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: TextStyle(
              fontSize: 12.5, fontWeight: FontWeight.w700, color: p.ink2)),
      const SizedBox(height: 6),
      child,
    ]);
  }
}

// ---------------------------------------------------------------------------
// Sabit alt cubuk (Kaydet/Vazgec, toplam) — mobil hub ile uyumlu
// ---------------------------------------------------------------------------
/// Ekranin altina sabitlenen eylem cubugu. Mobilde kabugun yuzen hub'i
/// cubugun ALTINDAKI seritte durur: icerik hub'in ustunde kalir, hub cubugun
/// yuzeyi uzerinde yuzer. Klavye acikken (hub gizli) ve geniste serit 0'dir;
/// o zaman yalniz cihazin alt guvenli alani birakilir.
///
/// Kullanim: `Column(children: [Expanded(child: liste), HanioBottomBar(child: Row(...))])`.
/// Ustundeki kaydirilabilir icerik ayrica hub boslugu birakmak zorunda degildir.
class HanioBottomBar extends StatelessWidget {
  const HanioBottomBar(
      {super.key,
      required this.child,
      this.padding = const EdgeInsets.fromLTRB(16, 10, 16, 10)});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final hub = HubInset.of(context);
    final bottom = hub > 0 ? hub : MediaQuery.viewPaddingOf(context).bottom;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(top: BorderSide(color: p.line)),
      ),
      child: Padding(
        padding: padding.copyWith(bottom: padding.bottom + bottom),
        child: child,
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Sayfalayici — "1–20 / 45   ‹ 1 / 3 ›"
// ---------------------------------------------------------------------------
/// [inline]: mobilde listenin SONUNDA kart gibi durur (sabit alt cubuk
/// degil; boylece yuzen hub'in altinda kalmaz). Geniste tablo altinda serit.
class HanioPager extends StatelessWidget {
  const HanioPager({
    super.key,
    required this.page,
    required this.pageSize,
    required this.total,
    required this.onPage,
    this.inline = true,
    this.noun = '',
  });

  final int page;
  final int pageSize;
  final int total;
  final ValueChanged<int> onPage;
  final bool inline;

  /// Sayac sonuna eklenen kelime (orn. "siparis"); bos olabilir.
  final String noun;

  int get totalPages => total <= 0 ? 1 : (total + pageSize - 1) ~/ pageSize;

  @override
  Widget build(BuildContext context) {
    if (total == 0) return const SizedBox.shrink();
    final p = context.palette;
    final from = (page - 1) * pageSize + 1;
    final to = (page * pageSize).clamp(0, total);
    Widget nav(IconData ic, bool on, int target, String tip) => IconButton(
          tooltip: tip,
          onPressed: on ? () => onPage(target) : null,
          icon: Icon(ic, size: 20),
        );
    final row = Row(children: [
      Text('$from–$to / $total${noun.isEmpty ? '' : ' $noun'}',
          style: TextStyle(fontSize: 12, color: p.ink3)),
      const Spacer(),
      nav(Icons.chevron_left, page > 1, page - 1, 'Önceki sayfa'),
      Text('$page / $totalPages',
          style: TextStyle(fontWeight: FontWeight.w700, color: p.onSurface)),
      nav(Icons.chevron_right, page < totalPages, page + 1, 'Sonraki sayfa'),
    ]);
    if (inline) {
      return Container(
        margin: const EdgeInsets.only(top: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(HanioScale.boxRadius),
          border: Border.all(color: p.line),
        ),
        child: row,
      );
    }
    return DecoratedBox(
      decoration: BoxDecoration(
          color: p.surface, border: Border(top: BorderSide(color: p.line))),
      child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: row),
    );
  }
}
