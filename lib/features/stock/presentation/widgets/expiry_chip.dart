import 'package:material_ui/material_ui.dart';

import '../../../../core/theme/app_theme.dart';
import '../../logic/stock_lots.dart';

/// SKT durumuna gore renkli kucuk etiket (gecmis/kritik: kirmizi, yaklasan:
/// amber, normal: teal). [today] testler icin.
class ExpiryChip extends StatelessWidget {
  const ExpiryChip(this.expiry, {super.key, this.today, this.compact = false});
  final DateTime expiry;
  final DateTime? today;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final d = daysLeft(expiry, today ?? DateTime.now());
    final (bg, fg) = switch (expiryLevel(d)) {
      ExpiryLevel.expired || ExpiryLevel.critical => (p.dangerBg, p.danger),
      ExpiryLevel.soon => (p.accentBg, p.accentInk),
      ExpiryLevel.ok => (p.primaryTint, p.primaryInk),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration:
          BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(d < 0 ? Icons.event_busy_outlined : Icons.event_outlined,
            size: 13, color: fg),
        const SizedBox(width: 4),
        Text(
            compact
                ? dayLabel(expiry)
                : '${dayLabel(expiry)} · ${expiryLabel(d)}',
            style: context.type.caption
                .copyWith(fontWeight: FontWeight.w800, color: fg)),
      ]),
    );
  }
}

/// Parti/seri etiketi (+ varsa SKT).
class LotChip extends StatelessWidget {
  const LotChip({super.key, required this.label, this.expiry});
  final String label;
  final DateTime? expiry;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.fromLTRB(8, 3, 4, 3),
      decoration: BoxDecoration(
          color: p.surfaceAlt,
          border: Border.all(color: p.line),
          borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(Icons.qr_code_2, size: 13, color: p.ink2),
        const SizedBox(width: 4),
        Text(label,
            style: context.type.caption
                .copyWith(fontWeight: FontWeight.w800, color: p.ink2)),
        if (expiry != null) ...[
          const SizedBox(width: 6),
          ExpiryChip(expiry!, compact: true),
        ] else
          const SizedBox(width: 4),
      ]),
    );
  }
}
