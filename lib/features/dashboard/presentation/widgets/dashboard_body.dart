import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../../core/router/route_reload.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../../calendar/presentation/widgets/calendar_week_card.dart';
import '../../../partners/partners_module.dart';
import '../../data/dashboard_repository.dart';
import '../../logic/dashboard_cubit.dart';
import 'profile_menu.dart' show initialsOf;
import 'pro_dashboard.dart';
import 'quick_access.dart';
import 'dash_charts.dart';
import '../../../settings/settings_module.dart';

const _trMonths = ['', 'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
const _trDays = ['', 'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

String _todayStr() {
  final n = DateTime.now();
  return '${n.day} ${_trMonths[n.month]} ${_trDays[n.weekday]}';
}

/// Header (selamlama teal bandı + kurlar + segment) + hızlı erişim
/// + Görevlerim + Satış (aylık bar) + Partner dağılımı. Web ve mobil ortak.
class DashboardBody extends StatelessWidget {
  const DashboardBody({super.key, this.showMenu = false});

  final bool showMenu;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DashboardCubit(DashboardRepository()),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<DashboardCubit>().load(),
        child: BlocBuilder<DashboardCubit, DashboardState>(
          builder: (context, state) {
            return Column(children: [
              _TopBar(rates: (state.data['rates'] as List?) ?? const [], data: state.data, showMenu: showMenu),
              Expanded(child: _content(context, state)),
            ]);
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, DashboardState state) {
    // Veri henuz yoksa: yukleniyor / hata. Veri varsa donem degisiminde
    // eldeki veriyi gostermeye devam et (spinner ile ekrani bosaltma).
    if (state.data.isEmpty) {
      if (state.status == DashboardStatus.error) {
        final p = context.palette;
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline, color: p.danger, size: 34),
            const SizedBox(height: 10),
            Text(state.error ?? 'Hata', style: TextStyle(color: p.ink2)),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: () => context.read<DashboardCubit>().load(),
                child: const Text('Tekrar dene')),
          ]),
        );
      }
      return const Center(child: CircularProgressIndicator());
    }
    {
      final data = state.data;
      final mob = !isWide(context);
      final gap = mob ? 14.0 : 16.0;

      final tasksCard = DashTodayTasks(tasks: (data['today_tasks'] as List?) ?? const []);
      final salesCard = _salesCard(context, (data['trend'] as Map?) ?? const {});
      final collCard = _collectionCard(context, (data['orders'] as Map?) ?? const {});
      final recentCard = DashRecentOrders(orders: (data['recent_orders'] as List?) ?? const []);
      final partnersCard = _partnersCard(context, (data['partners'] as Map?) ?? const {});

      final List<Widget> children;
      if (mob) {
        children = [
          const CalendarWeekCard(),
          SizedBox(height: gap),
          const QuickAccess(),
          SizedBox(height: gap),
          tasksCard,
          SizedBox(height: gap),
          salesCard,
          if (partnersCard != null) ...[
            SizedBox(height: gap),
            partnersCard,
          ],
        ];
      } else {
        children = [
          const CalendarWeekCard(),
          SizedBox(height: gap),
          const QuickAccess(),
          SizedBox(height: gap),
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(flex: 3, child: Column(children: [salesCard, SizedBox(height: gap), tasksCard])),
              SizedBox(width: gap),
              Expanded(flex: 2, child: Column(children: [collCard, SizedBox(height: gap), recentCard])),
            ]),
          ),
        ];
      }

      return RefreshIndicator(
        onRefresh: () => context.read<DashboardCubit>().load(),
        child: ListView(
          // Mobilde alttaki yüzen hub'ı geçmesi için ekstra alt boşluk.
          padding: EdgeInsets.fromLTRB(mob ? 15 : 22, 16, mob ? 15 : 22, mob ? 116 : 30),
          children: children,
        ),
      );
    }
  }

  BoxDecoration _cardDeco(AppPalette p) => BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      );

  Widget _sectionLabel(AppPalette p, String text) => Text(
        text.toUpperCase(),
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, letterSpacing: 0.6, color: p.ink3),
      );

  Widget _tealChip(AppPalette p, String text) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: p.primaryTint, borderRadius: BorderRadius.circular(999)),
        child: Text(text, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: p.primaryInk)),
      );

  String _revDelta(List<double> s) {
    if (s.length < 2 || s[s.length - 2] <= 0) return '';
    final pct = ((s.last - s[s.length - 2]) / s[s.length - 2]) * 100;
    final sign = pct >= 0 ? '+' : '-';
    return '$sign%${pct.abs().toStringAsFixed(0)}';
  }

  // -------- Satış (aylık bar) --------
  Widget _salesCard(BuildContext context, Map trend) {
    final p = context.palette;
    final months = ((trend['months'] as List?) ?? const []).map((e) => e.toString()).toList();
    final rev = ((trend['revenue'] as List?) ?? const []).map((e) => e is num ? e.toDouble() : 0.0).toList();
    final n = rev.length;
    final maxV = n == 0 ? 1.0 : rev.reduce((a, b) => a > b ? a : b).clamp(1, double.infinity);
    final total = rev.fold<double>(0, (s, v) => s + v);
    final delta = _revDelta(rev);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDeco(p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
          _sectionLabel(p, 'Satış'),
          const Spacer(),
          if (delta.isNotEmpty) _tealChip(p, delta),
        ]),
        const SizedBox(height: 8),
        Text(money(total), style: TextStyle(fontSize: 26, fontWeight: FontWeight.w800, letterSpacing: -0.5, color: p.onSurface)),
        const SizedBox(height: 16),
        SizedBox(
          height: 120,
          child: n == 0
              ? Center(child: Text('Veri yok', style: TextStyle(color: p.ink3)))
              : Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  for (var i = 0; i < n; i++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 5),
                        child: Column(mainAxisAlignment: MainAxisAlignment.end, children: [
                          Container(
                            height: (90 * (rev[i] / maxV)).clamp(6, 90).toDouble(),
                            decoration: BoxDecoration(
                              color: i == n - 1 ? p.accent : (i >= n - 3 ? p.bar2 : p.bar),
                              borderRadius: const BorderRadius.vertical(top: Radius.circular(5), bottom: Radius.circular(2)),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(i < months.length ? months[i] : '',
                              maxLines: 1,
                              overflow: TextOverflow.clip,
                              style: TextStyle(fontSize: 10, height: 1.1, color: i == n - 1 ? p.onSurface : p.ink3, fontWeight: i == n - 1 ? FontWeight.w700 : FontWeight.w400)),
                        ]),
                      ),
                    ),
                ]),
        ),
      ]),
    );
  }

  // -------- Partner dağılımı (donut + legend) --------
  Widget? _partnersCard(BuildContext context, Map partners) {
    final p = context.palette;
    int gi(dynamic v) => v is num ? v.toInt() : 0;
    final cust = gi(partners['customers']);
    final sup = gi(partners['suppliers']);
    final lead = gi(partners['leads']);
    final total = cust + sup + lead;
    if (total <= 0) return null;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => context.goPartners(),
        child: Container(
          padding: const EdgeInsets.all(18),
          decoration: _cardDeco(p),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
              _sectionLabel(p, 'Partnerler'),
              const Spacer(),
              Text('Tümü', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.primary)),
            ]),
            const SizedBox(height: 14),
            Center(
              child: DonutChart(
                size: 128,
                stroke: 20,
                segments: [
                  (cust.toDouble(), p.primary),
                  (sup.toDouble(), p.primaryVariant),
                  (lead.toDouble(), p.accent),
                ],
                center: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$total', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: p.onSurface)),
                  Text('Toplam', style: TextStyle(fontSize: 11, color: p.ink3)),
                ]),
              ),
            ),
            const SizedBox(height: 16),
            _partnerLegend(p, p.primary, 'Müşteri', cust),
            _partnerLegend(p, p.primaryVariant, 'Tedarikçi', sup),
            _partnerLegend(p, p.accent, 'Aday', lead),
          ]),
        ),
      ),
    );
  }

  Widget _partnerLegend(AppPalette p, Color c, String label, int count) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(children: [
        Container(width: 11, height: 11, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: TextStyle(fontSize: 13.5, color: p.ink2))),
        Text('$count', style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w800, color: p.onSurface)),
      ]),
    );
  }

  // -------- Tahsilat (oran + segment) — geniş (web) düzeninde kullanılır --------
  Widget _collectionCard(BuildContext context, Map orders) {
    final p = context.palette;
    final paid = (orders['paid_amount'] is num) ? (orders['paid_amount'] as num).toDouble() : (orders['paid'] is num ? (orders['paid'] as num).toDouble() : 0.0);
    final pending = (orders['pending_amount'] is num) ? (orders['pending_amount'] as num).toDouble() : (orders['partial'] is num ? (orders['partial'] as num).toDouble() : 0.0);
    final overdue = (orders['overdue_amount'] is num) ? (orders['overdue_amount'] as num).toDouble() : (orders['unpaid'] is num ? (orders['unpaid'] as num).toDouble() : 0.0);
    final tot = paid + pending + overdue;
    final pct = tot <= 0 ? 0 : (paid / tot * 100).round();
    double f(double v) => tot <= 0 ? 0 : v / tot;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: _cardDeco(p),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          _sectionLabel(p, 'Tahsilat'),
          const Spacer(),
          Text('%$pct tahsil', style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: p.primary)),
        ]),
        const SizedBox(height: 14),
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: Row(children: [
            Expanded(flex: (f(paid) * 1000).round().clamp(0, 1000), child: Container(height: 12, color: p.primary)),
            Expanded(flex: (f(pending) * 1000).round().clamp(0, 1000), child: Container(height: 12, color: p.accent)),
            Expanded(flex: (f(overdue) * 1000).round().clamp(0, 1000), child: Container(height: 12, color: p.danger)),
            if (tot <= 0) Expanded(flex: 1000, child: Container(height: 12, color: p.surfaceAlt)),
          ]),
        ),
        const SizedBox(height: 16),
        _legendRow(context, p.primary, 'Tahsil edilen', money(paid)),
        _legendRow(context, p.accent, 'Bekleyen', money(pending)),
        _legendRow(context, p.danger, 'Gecikmiş', money(overdue)),
      ]),
    );
  }

  Widget _legendRow(BuildContext context, Color c, String label, String value) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(children: [
        Container(width: 11, height: 11, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(3))),
        const SizedBox(width: 10),
        Expanded(child: Text(label, style: TextStyle(fontSize: 14, color: p.ink2))),
        Text(value, style: TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: p.onSurface)),
      ]),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.rates, required this.data, required this.showMenu});
  final List rates;
  final Map data;
  final bool showMenu;

  String _rate(String cur) {
    for (final r in rates) {
      final m = Map<String, dynamic>.from(r as Map);
      if (m['currency'] == cur && m['quote_currency'] == 'TRY') return money(m['rate']);
    }
    return '—';
  }

  @override
  Widget build(BuildContext context) {
    final band = context.palette.primary;
    final user = context.select((AuthCubit c) => c.state.user);
    return Container(
      color: band,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 720;
        final firstRow = Row(children: [
          if (showMenu)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: const Icon(Icons.menu, color: Colors.white),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          if (showMenu) const SizedBox(width: 6),
          if (!wide) ...[
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.goSettings(),
              child: CircleAvatar(radius: 21, backgroundColor: Colors.white.withValues(alpha: 0.2), child: Text(initialsOf(user?.name), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800))),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Günaydın, ${user?.name ?? ''}',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(color: Colors.white, fontSize: wide ? 25 : 21, fontWeight: FontWeight.w800, letterSpacing: -.4)),
              const SizedBox(height: 3),
              Text(_todayStr(),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: wide ? 14 : 13, color: Colors.white.withValues(alpha: 0.78))),
            ]),
          ),
          if (wide) ...[
            _rateChip(context, 'USD', _rate('USD')),
            const SizedBox(width: 8),
            _rateChip(context, 'EUR', _rate('EUR')),
            const SizedBox(width: 12),
            _segment(context),
          ],
        ]);

        if (wide) {
          return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            firstRow,
            const SizedBox(height: 16),
            _bandKpis(context),
          ]);
        }
        return Column(children: [
          firstRow,
          const SizedBox(height: 14),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _rateChip(context, 'USD', _rate('USD')),
              const SizedBox(width: 8),
              _rateChip(context, 'EUR', _rate('EUR')),
            ]),
          ),
        ]);
      }),
    );
  }

  Widget _bandKpis(BuildContext context) {
    final orders = (data['orders'] as Map?) ?? const {};
    final collected = (data['trend'] as Map?)?['collected'] as List?;
    final lastColl = (collected != null && collected.isNotEmpty && collected.last is num) ? (collected.last as num).toDouble() : null;
    final taskCount = (data['today_tasks'] as List?)?.length ?? 0;
    return Row(children: [
      const Spacer(),
      _kpiCard('Ciro', money(orders['revenue'])),
      const SizedBox(width: 12),
      _kpiCard('Tahsilat', lastColl == null ? '—' : money(lastColl)),
      const SizedBox(width: 12),
      _kpiCard('Bugün görev', '$taskCount'),
    ]);
  }

  Widget _kpiCard(String label, String value) => Container(
        constraints: const BoxConstraints(minWidth: 140),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        decoration: BoxDecoration(
          color: Colors.white.withValues(alpha: 0.12),
          border: Border.all(color: Colors.white.withValues(alpha: 0.2)),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(label, style: TextStyle(fontSize: 13, color: Colors.white.withValues(alpha: 0.78), fontWeight: FontWeight.w600)),
          const SizedBox(height: 6),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Colors.white, letterSpacing: -0.3)),
        ]),
      );

  Widget _rateChip(BuildContext c, String label, String value) {
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 13, 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.18)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 24, height: 24, alignment: Alignment.center,
          decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.16), shape: BoxShape.circle),
          child: Text(label == 'USD' ? '\$' : '€', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 13)),
        ),
        const SizedBox(width: 8),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 14, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _segment(BuildContext c) {
    final period = c.select((DashboardCubit x) => x.state.period);
    final band = c.palette.primary;
    Widget seg(String key, String label) {
      final on = period == key;
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => c.read<DashboardCubit>().setPeriod(key),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(color: on ? Colors.white : null, borderRadius: BorderRadius.circular(8)),
          child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: on ? band : Colors.white.withValues(alpha: 0.8))),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.1), border: Border.all(color: Colors.white.withValues(alpha: 0.16)), borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [seg('today', 'Bugün'), seg('month', 'Bu Ay'), seg('year', 'Yıl')]),
    );
  }
}
