import 'package:material_ui/material_ui.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../l10n/l10n.dart';
import '../../../leads/leads_module.dart';
import '../../../orders/orders_module.dart';
import '../../../payments/payments_module.dart';
import '../../../visits/visits_module.dart';

class _QuickItem {
  const _QuickItem(this.label, this.icon, this.route, {this.accent = false});
  final String label;
  final IconData icon;
  final String route;
  final bool accent; // ikon turuncu (accent) renkte mi
}

// Path'ler ilgili modullerin Route sabitlerinden gelir (tek kaynak).
// Ziyaret/aday formlari liste uzerinde acilir (`?new=1`).
List<_QuickItem> _items(AppLocalizations l) => [
      _QuickItem(l.dashboardQuickSuggestLead, Icons.person_add_alt_1_outlined,
          LeadRoutes.create),
      _QuickItem(l.dashboardQuickCollect, Icons.account_balance_wallet_outlined,
          PaymentRoutes.create),
      _QuickItem(l.dashboardQuickVisit, Icons.location_on_outlined,
          VisitRoutes.create),
      _QuickItem(
          l.dashboardQuickQuote, Icons.note_add_outlined, OrderRoutes.create,
          accent: true),
    ];

/// Header altındaki hızlı erişim menüsü — 2x2 ayrı kartlar (mobil).
class QuickAccess extends StatelessWidget {
  const QuickAccess({super.key});

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final cols = c.maxWidth >= 560 ? 4 : 2;
      const spacing = 12.0;
      final w = (c.maxWidth - spacing * (cols - 1)) / cols;
      return Wrap(
        spacing: spacing,
        runSpacing: spacing,
        children: [
          for (final it in _items(context.l10n))
            SizedBox(width: w, child: _tile(context, it))
        ],
      );
    });
  }

  Widget _tile(BuildContext context, _QuickItem it) {
    final p = context.palette;
    final iconColor = it.accent ? p.accent : p.primary;
    return Material(
      color: p.surface,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.go(it.route),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 18),
          decoration: BoxDecoration(
            color: p.surface,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: p.line),
            boxShadow: p.shadowSm,
          ),
          child: Row(children: [
            Icon(it.icon, color: iconColor, size: 26),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                it.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: context.type.title
                    .copyWith(fontWeight: FontWeight.w700, height: 1.15),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}
