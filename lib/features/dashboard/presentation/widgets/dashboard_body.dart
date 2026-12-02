import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../../core/router/route_reload.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart' show HanioError;
import '../../../../l10n/l10n.dart';
import '../../../auth/logic/auth_cubit.dart';
import '../../../calendar/presentation/calendar_l10n.dart';
import '../../../calendar/presentation/widgets/calendar_week_card.dart';
import '../../data/dashboard_repository.dart';
import '../../logic/dashboard_cubit.dart';
import '../../logic/greeting.dart';
import '../../logic/kpi_format.dart';
import 'kpi/kpi_board.dart';
import 'kpi/kpi_catalog.dart';
import 'profile_menu.dart' show initialsOf;
import 'quick_access.dart';
import '../../../settings/settings_module.dart';

String _todayStr(AppLocalizations l) {
  final n = DateTime.now();
  return l.dashboardTodayLine(
      n.day, monthName(l, n.month), weekdayName(l, n.weekday));
}

/// Header (selamlama teal bandı + kurlar + dönem filtresi) + takvim + hızlı
/// erişim + kişiselleştirilebilir KPI panosu. Web ve mobil ortak.
class DashboardBody extends StatefulWidget {
  const DashboardBody({super.key, this.showMenu = false});

  final bool showMenu;

  @override
  State<DashboardBody> createState() => _DashboardBodyState();
}

class _DashboardBodyState extends State<DashboardBody> {
  /// Asagi cekip yenileme "Önümüzdeki 7 gün" kartini da yeniler.
  final _week = CalendarWeekController();

  bool get showMenu => widget.showMenu;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) =>
          DashboardCubit(DashboardRepository(), allowedSizes: kKpiSizes),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<DashboardCubit>().load(),
        child: BlocBuilder<DashboardCubit, DashboardState>(
          buildWhen: (a, b) =>
              a.status != b.status ||
              a.rates != b.rates ||
              a.ratesFailed != b.ratesFailed ||
              a.metrics != b.metrics ||
              a.period != b.period,
          builder: (context, state) {
            return Column(children: [
              _TopBar(state: state, showMenu: showMenu),
              Expanded(child: _content(context, state)),
            ]);
          },
        ),
      ),
    );
  }

  Widget _content(BuildContext context, DashboardState state) {
    // Ilk yuklemede API'ye ulasilamadiysa hata; aksi halde kartlar kendi
    // yukleniyor durumunu gosterir (donem degisiminde ekran bosaltilmaz).
    if (state.status == DashboardStatus.error && state.metrics.isEmpty) {
      return HanioError(
          message: state.error,
          onRetry: () {
            context.read<DashboardCubit>().load();
            _week.reload();
          });
    }
    final mob = !isWide(context);
    final gap = mob ? 14.0 : 16.0;
    return RefreshIndicator(
      onRefresh: () =>
          Future.wait([context.read<DashboardCubit>().load(), _week.reload()]),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        // Mobilde alttaki yüzen hub'ı geçmesi için ekstra alt boşluk.
        padding: EdgeInsets.fromLTRB(
            mob ? 15 : 22, 16, mob ? 15 : 22, mob ? 116 : 30),
        children: [
          CalendarWeekCard(controller: _week),
          SizedBox(height: gap),
          const QuickAccess(),
          SizedBox(height: gap + 4),
          const KpiBoard(),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.state, required this.showMenu});
  final DashboardState state;
  final bool showMenu;

  String _rate(String cur) {
    for (final r in state.rates) {
      final m = Map<String, dynamic>.from(r as Map);
      if (m['currency'] == cur && m['quote_currency'] == 'TRY') {
        return money(m['rate'], currency: 'TRY');
      }
    }
    return '—';
  }

  @override
  Widget build(BuildContext context) {
    final band = context.palette.primary;
    final on = context.palette.onPrimary;
    final user = context.select((AuthCubit c) => c.state.user);
    return Container(
      color: band,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 20),
      child: LayoutBuilder(builder: (context, c) {
        final wide = c.maxWidth >= 720;
        final firstRow = Row(children: [
          if (showMenu)
            IconButton(
              tooltip: context.l10n.dashboardMenuTooltip,
              constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
              icon: Icon(Icons.menu, color: context.palette.onPrimary),
              onPressed: () => Scaffold.of(context).openDrawer(),
            ),
          if (showMenu) const SizedBox(width: 6),
          if (!wide) ...[
            InkWell(
              customBorder: const CircleBorder(),
              onTap: () => context.goSettings(),
              child: Semantics(
                button: true,
                label: context.l10n.dashboardSettingsSemantics,
                child: CircleAvatar(
                    radius: 21,
                    backgroundColor: on.withValues(alpha: 0.2),
                    child: Text(initialsOf(user?.name),
                        style:
                            TextStyle(color: on, fontWeight: FontWeight.w800))),
              ),
            ),
            const SizedBox(width: 12),
          ],
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                      [
                        greetingFor(DateTime.now()),
                        if ((user?.name ?? '').isNotEmpty) user!.name,
                      ].join(', '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (wide ? context.type.display : context.type.kpi)
                          .copyWith(color: on, letterSpacing: -.4)),
                  const SizedBox(height: 3),
                  Text(_todayStr(context.l10n),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: (wide ? context.type.body : context.type.bodySm)
                          .copyWith(color: on.withValues(alpha: 0.78))),
                ]),
          ),
          if (wide) ...[
            if (state.ratesFailed)
              _ratesError(context)
            else ...[
              _rateChip(context, 'USD', _rate('USD')),
              const SizedBox(width: 8),
              _rateChip(context, 'EUR', _rate('EUR')),
            ],
            const SizedBox(width: 12),
            _segment(context),
          ],
        ]);

        if (wide) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                firstRow,
                const SizedBox(height: 16),
                _bandKpis(context),
              ]);
        }
        return Column(children: [
          firstRow,
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
              child: SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(children: [
                  if (state.ratesFailed)
                    _ratesError(context)
                  else ...[
                    _rateChip(context, 'USD', _rate('USD')),
                    const SizedBox(width: 8),
                    _rateChip(context, 'EUR', _rate('EUR')),
                  ],
                ]),
              ),
            ),
            const SizedBox(width: 8),
            _segment(context),
          ]),
        ]);
      }),
    );
  }

  Widget _bandKpis(BuildContext context) {
    String val(String key, String Function(num) fmt) {
      final m = state.metric(key);
      return m == null || m['error'] != null
          ? '—'
          : fmt((m['value'] ?? m['count'] ?? 0) as num);
    }

    final l = context.l10n;
    final period = periodLabel(state.period);
    return Row(children: [
      const Spacer(),
      _kpiCard(context, l.dashboardBandRevenue(period),
          val('sales.revenue', moneyShort)),
      const SizedBox(width: 12),
      _kpiCard(context, l.dashboardBandCollected(period),
          val('finance.collected', moneyShort)),
      const SizedBox(width: 12),
      _kpiCard(context, l.dashboardBandOverdueTasks,
          val('tasks.overdue', (v) => '$v')),
    ]);
  }

  Widget _kpiCard(BuildContext context, String label, String value) {
    final on = context.palette.onPrimary;
    return Container(
      constraints: const BoxConstraints(minWidth: 140),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
      decoration: BoxDecoration(
        color: on.withValues(alpha: 0.12),
        border: Border.all(color: on.withValues(alpha: 0.2)),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label,
                style: context.type.bodySm.copyWith(
                    color: on.withValues(alpha: 0.78),
                    fontWeight: FontWeight.w600)),
            const SizedBox(height: 6),
            Text(value,
                style:
                    context.type.kpi.copyWith(color: on, letterSpacing: -0.3)),
          ]),
    );
  }

  /// Kurlar alinamadiysa: dokununca yeniden dener.
  Widget _ratesError(BuildContext c) {
    final on = c.palette.onPrimary;
    return Semantics(
      button: true,
      label: c.l10n.dashboardRatesErrorSemantics,
      excludeSemantics: true,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: () => c.read<DashboardCubit>().retryRates(),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13),
              decoration: BoxDecoration(
                color: on.withValues(alpha: 0.12),
                border: Border.all(color: on.withValues(alpha: 0.18)),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.refresh, size: 18, color: on),
                const SizedBox(width: 6),
                Text(c.l10n.dashboardRatesError,
                    style: c.type.bodySm
                        .copyWith(color: on, fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
        ),
      ),
    );
  }

  Widget _rateChip(BuildContext c, String label, String value) {
    final on = c.palette.onPrimary;
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 13, 6),
      decoration: BoxDecoration(
        color: on.withValues(alpha: 0.12),
        border: Border.all(color: on.withValues(alpha: 0.18)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
          width: 24,
          height: 24,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: on.withValues(alpha: 0.16), shape: BoxShape.circle),
          child: Text(label == 'USD' ? '\$' : '€',
              style: c.type.bodySm
                  .copyWith(color: on, fontWeight: FontWeight.w800)),
        ),
        const SizedBox(width: 8),
        Text(value,
            style:
                c.type.body.copyWith(color: on, fontWeight: FontWeight.w800)),
      ]),
    );
  }

  Widget _segment(BuildContext c) {
    final period = state.period;
    final band = c.palette.primary;
    final on = c.palette.onPrimary;
    Widget seg(String key, String label) {
      final sel = period == key;
      return Semantics(
          button: true,
          selected: sel,
          child: InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => c.read<DashboardCubit>().setPeriod(key),
            child: Container(
              // Dokunma hedefi >= 44 dp.
              constraints: const BoxConstraints(minHeight: 44),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
              decoration: BoxDecoration(
                  color: sel ? on : null,
                  borderRadius: BorderRadius.circular(8)),
              child: Text(label,
                  style: c.type.label
                      .copyWith(color: sel ? band : on.withValues(alpha: 0.8))),
            ),
          ));
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
          color: on.withValues(alpha: 0.1),
          border: Border.all(color: on.withValues(alpha: 0.16)),
          borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        seg('today', c.l10n.dashboardPeriodToday),
        seg('month', c.l10n.dashboardPeriodMonth),
        seg('year', c.l10n.dashboardPeriodYear)
      ]),
    );
  }
}
