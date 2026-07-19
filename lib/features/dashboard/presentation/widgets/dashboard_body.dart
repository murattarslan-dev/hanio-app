import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../../core/utils/format.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../data/dashboard_repository.dart';
import '../../logic/dashboard_cubit.dart';
import 'intro_slider.dart';
import 'profile_menu.dart' show initialsOf;
import 'pro_dashboard.dart';
import 'quick_access.dart';

const _brand = Color(0xFF0F6E56);

const _trMonths = ['', 'Ocak', 'Şubat', 'Mart', 'Nisan', 'Mayıs', 'Haziran', 'Temmuz', 'Ağustos', 'Eylül', 'Ekim', 'Kasım', 'Aralık'];
const _trDays = ['', 'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];

String _todayStr() {
  final n = DateTime.now();
  return '${n.day} ${_trMonths[n.month]} ${_trDays[n.weekday]}';
}

/// Header (profil sol + kurlar + segment) + hızlı erişim + bugün yapılacaklar
/// + KPI + grafikler + son siparişler. Web ve mobil ortak.
class DashboardBody extends StatelessWidget {
  const DashboardBody({super.key, this.showMenu = false});

  final bool showMenu;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => DashboardCubit(DashboardRepository()),
      child: BlocBuilder<DashboardCubit, DashboardState>(
        builder: (context, state) {
          return Column(children: [
            _TopBar(rates: (state.data['rates'] as List?) ?? const [], showMenu: showMenu),
            Expanded(child: _content(context, state)),
          ]);
        },
      ),
    );
  }

  Widget _content(BuildContext context, DashboardState state) {
    // Veri henuz yoksa: yukleniyor / hata. Veri varsa donem degisiminde
    // eldeki veriyi gostermeye devam et (spinner ile ekrani bosaltma).
    if (state.data.isEmpty) {
      if (state.status == DashboardStatus.error) {
        return Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(state.error ?? 'Hata'),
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
        final gap = mob ? 22.0 : 18.0;
        return RefreshIndicator(
          onRefresh: () => context.read<DashboardCubit>().load(),
          child: ListView(
            padding: EdgeInsets.fromLTRB(mob ? 18 : 20, 14, mob ? 18 : 20, 30),
            children: [
              const IntroSlider(),
              SizedBox(height: mob ? 24 : 20),
              const QuickAccess(),
              SizedBox(height: gap),
              DashTodayTasks(tasks: (data['today_tasks'] as List?) ?? const []),
              SizedBox(height: gap),
              DashKpis(data: data),
              SizedBox(height: gap),
              DashCharts(data: data),
              SizedBox(height: gap),
              DashRecentOrders(orders: (data['recent_orders'] as List?) ?? const []),
            ],
          ),
        );
    }
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.rates, required this.showMenu});
  final List rates;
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
    final scheme = Theme.of(context).colorScheme;
    final user = context.select((AuthCubit c) => c.state.user);
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(bottom: BorderSide(color: scheme.outlineVariant)),
      ),
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 720;
        final firstRow = Row(children: [
          if (showMenu)
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
              icon: const Icon(Icons.menu),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          if (showMenu) const SizedBox(width: 6),
          InkWell(
            customBorder: const CircleBorder(),
            onTap: () => context.go('/settings'),
            child: CircleAvatar(radius: 21, backgroundColor: _brand, child: Text(initialsOf(user?.name), style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700))),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Text('Merhaba, ${user?.name ?? ''} 👋',
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: wide ? 18 : 19, fontWeight: FontWeight.w800, letterSpacing: -.2)),
              Text(_todayStr(),
                  maxLines: 1, overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: wide ? 12 : 12.5, color: scheme.outline)),
            ]),
          ),
          if (wide) ...[
            _rateChip(context, 'USD/TRY', _rate('USD')),
            const SizedBox(width: 8),
            _rateChip(context, 'EUR/TRY', _rate('EUR')),
            const SizedBox(width: 12),
            _segment(context),
            const SizedBox(width: 10),
            _icon(context, Icons.search),
          ],
          const SizedBox(width: 8),
          _icon(context, Icons.notifications_outlined, dot: true),
        ]);

        if (wide) return firstRow;
        // Mobil: kurlar + zaman filtresi ikinci satirda
        return Column(children: [
          firstRow,
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(children: [
              _rateChip(context, 'USD/TRY', _rate('USD')),
              const SizedBox(width: 8),
              _rateChip(context, 'EUR/TRY', _rate('EUR')),
              const SizedBox(width: 12),
              _segment(context),
            ]),
          ),
        ]);
      }),
    );
  }

  Widget _rateChip(BuildContext c, String label, String value) {
    final scheme = Theme.of(c).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        border: Border.all(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Text(label, style: TextStyle(fontSize: 10.5, fontWeight: FontWeight.w700, color: scheme.outline)),
        const SizedBox(width: 7),
        Text(value, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _segment(BuildContext c) {
    final scheme = Theme.of(c).colorScheme;
    final period = c.select((DashboardCubit x) => x.state.period);
    Widget seg(String key, String label) {
      final on = period == key;
      return InkWell(
        borderRadius: BorderRadius.circular(8),
        onTap: () => c.read<DashboardCubit>().setPeriod(key),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          decoration: BoxDecoration(color: on ? _brand : null, borderRadius: BorderRadius.circular(8)),
          child: Text(label, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: on ? Colors.white : scheme.outline)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [seg('today', 'Bugün'), seg('month', 'Bu Ay'), seg('year', 'Yıl')]),
    );
  }

  Widget _icon(BuildContext c, IconData icon, {bool dot = false}) {
    final scheme = Theme.of(c).colorScheme;
    return Stack(children: [
      Container(
        width: 38, height: 38,
        decoration: BoxDecoration(border: Border.all(color: scheme.outlineVariant), borderRadius: BorderRadius.circular(10)),
        child: Icon(icon, size: 19),
      ),
      if (dot)
        Positioned(right: 9, top: 9, child: Container(width: 7, height: 7, decoration: BoxDecoration(color: const Color(0xFFDC2626), shape: BoxShape.circle, border: Border.all(color: scheme.surface, width: 1.5)))),
    ]);
  }
}
