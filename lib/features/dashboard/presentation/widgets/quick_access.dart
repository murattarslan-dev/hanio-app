import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

class _QuickItem {
  const _QuickItem(this.label, this.icon, this.route, this.color);
  final String label;
  final IconData icon;
  final String route;
  final Color color;
}

const _items = [
  _QuickItem('Ziyaret gir', Icons.location_on_outlined, '/m/visits', Color(0xFFEA580C)),
  _QuickItem('Odeme al', Icons.account_balance_wallet_outlined, '/m/payments/new', Color(0xFFD97706)),
  _QuickItem('Musteri oner', Icons.person_add_alt_1_outlined, '/m/leads', Color(0xFF2563EB)),
  _QuickItem('Teklif olustur', Icons.receipt_long_outlined, '/m/orders/new', Color(0xFF059669)),
];

/// Header altindaki hizli erisim menusu.
class QuickAccess extends StatelessWidget {
  const QuickAccess({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      // Genis alanda tek satir, dar alanda 2 sutun.
      final cols = c.maxWidth >= 560 ? 4 : 2;
      final spacing = 12.0;
      final w = (c.maxWidth - spacing * (cols - 1)) / cols;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [for (final it in _items) SizedBox(width: w, child: _tile(context, it))],
      );
    });
  }

  Widget _tile(BuildContext context, _QuickItem it) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.surface,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => context.go(it.route),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: scheme.outlineVariant),
          ),
          child: Row(children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: it.color.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(it.icon, color: it.color, size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Text(it.label,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis),
            ),
          ]),
        ),
      ),
    );
  }
}
