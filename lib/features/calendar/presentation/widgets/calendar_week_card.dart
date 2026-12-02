import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/network/api_error.dart';
import '../../../../core/router/route_reload.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../l10n/l10n.dart';
import '../../../payments/payments_module.dart';
import '../../../tasks/tasks_module.dart';
import '../../calendar_module.dart';
import '../../data/calendar_event.dart';
import '../../data/calendar_repository.dart';
import '../../logic/calendar_cubit.dart' show moneyTotals;
import '../calendar_l10n.dart';
import 'event_visuals.dart';

/// Anasayfa karti: bugunden itibaren 7 gun, her gunde tur ikonlari; hafta
/// ozeti (beklenen giris / odenecek / ziyaret / gorev) ve gecikenler.
/// Gune dokununca takvim o gun secili acilir.
/// Anasayfanin asagi cekip yenilemesi karti da yenilesin diye disaridan
/// tetikleme.
class CalendarWeekController {
  Future<void> Function()? _reload;

  Future<void> reload() => _reload?.call() ?? Future.value();
}

class CalendarWeekCard extends StatelessWidget {
  const CalendarWeekCard(
      {super.key, this.repository, this.today, this.controller});
  final CalendarRepository? repository;
  final DateTime? today;
  final CalendarWeekController? controller;

  @override
  Widget build(BuildContext context) {
    final t = dayOnly(today ?? DateTime.now());
    return BlocProvider(
      create: (_) => _WeekCubit(repository ?? CalendarRepository(), t),
      // RouteReloadListener Stack(expand) kullanir; anasayfa ListView'inde
      // sinirsiz yukseklikte cokerdi. Mixin yalniz yeniden yukler.
      child: _ReloadOnReveal(
        controller: controller,
        child: BlocBuilder<_WeekCubit, _WeekState>(
            builder: (context, s) => _card(context, s, t)),
      ),
    );
  }

  Widget _card(BuildContext context, _WeekState s, DateTime t) {
    final p = context.palette;
    final days = [for (var i = 0; i < 7; i++) t.add(Duration(days: i))];
    final byDay = <DateTime, List<CalendarEvent>>{};
    for (final e in s.data.events) {
      (byDay[e.date] ??= []).add(e);
    }
    final (inc, out) = moneyTotals(s.data.events);
    final visits =
        s.data.events.where((e) => e.type == CalendarEventType.visit).length;
    final tasks = s.data.events
        .where((e) => e.type == CalendarEventType.task && e.status != 'done')
        .length;
    final od = s.data;
    final l = context.l10n;

    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.calendar_month_outlined, size: 17, color: p.primaryInk),
          const SizedBox(width: 7),
          Expanded(
            child: Text(l.calendarWeekTitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption
                    .copyWith(fontWeight: FontWeight.w800, letterSpacing: 0.6)),
          ),
          InkWell(
            borderRadius: BorderRadius.circular(8),
            onTap: () => context.goCalendar(),
            child: Container(
              constraints: const BoxConstraints(minHeight: 44, minWidth: 64),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(l.calendarWeekOpen,
                    style: context.type.bodySm.copyWith(
                        fontWeight: FontWeight.w800, color: p.primaryInk)),
                Icon(Icons.chevron_right, size: 18, color: p.primaryInk),
              ]),
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (final d in days)
            Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => context.goCalendarDay(d),
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 1.5),
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  constraints: const BoxConstraints(minHeight: 66),
                  decoration: BoxDecoration(
                    color: d == t ? p.primaryTint : null,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Column(children: [
                    Text(weekdayShort(l, d.weekday),
                        style: context.type.micro
                            .copyWith(fontWeight: FontWeight.w700)),
                    Text('${d.day}',
                        style: context.type.title.copyWith(
                            color: d == t ? p.primaryInk : p.onSurface)),
                    const SizedBox(height: 3),
                    DayTypeIcons(
                        events: byDay[d] ?? const [], size: 11, max: 3),
                  ]),
                ),
              ),
            ),
        ]),
        if (s.loading && s.data.events.isEmpty) ...[
          const SizedBox(height: 8),
          const LinearProgressIndicator(minHeight: 2),
        ] else if (s.error != null && s.data.events.isEmpty) ...[
          // Hata "kayit yok" gibi gorunmesin.
          const SizedBox(height: 8),
          Row(children: [
            Icon(Icons.error_outline, size: 16, color: p.danger),
            const SizedBox(width: 6),
            Expanded(
              child: Text(l.calendarWeekLoadError('${s.error}'),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: context.type.label
                      .copyWith(color: p.danger, fontWeight: FontWeight.w400)),
            ),
            TextButton(
                onPressed: () => context.read<_WeekCubit>().load(),
                child: Text(l.commonRetry)),
          ]),
        ] else ...[
          const SizedBox(height: 10),
          Wrap(spacing: 12, runSpacing: 4, children: [
            if (inc > 0)
              _stat(
                  p,
                  Icons.south_west,
                  l.calendarWeekIncoming(money(inc, currency: 'TRY')),
                  p.primaryInk),
            if (out > 0)
              _stat(
                  p,
                  Icons.north_east,
                  l.calendarPayableAmount(money(out, currency: 'TRY')),
                  p.danger),
            if (visits > 0)
              _stat(p, Icons.place_outlined, l.calendarVisitCount(visits),
                  p.ink2),
            if (tasks > 0)
              _stat(p, Icons.task_alt, l.calendarTaskCount(tasks), p.ink2),
            if (inc == 0 && out == 0 && visits == 0 && tasks == 0)
              Text(l.calendarWeekEmpty,
                  style: context.type.label
                      .copyWith(color: p.ink3, fontWeight: FontWeight.w400)),
          ]),
          if (od.overdueInstallments > 0 || od.overdueTasks > 0) ...[
            const SizedBox(height: 8),
            InkWell(
              // Gecikmis taksit -> tahsilat takibi, yalniz gorev -> gecikmis gorevler.
              onTap: () => od.overdueInstallments > 0
                  ? context.goCollections()
                  : context.goTasksOverdue(),
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                child: Row(children: [
                  Icon(Icons.warning_amber_rounded, size: 15, color: p.danger),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      l.calendarOverdueSummary([
                        if (od.overdueInstallments > 0)
                          l.calendarInstallmentCount(od.overdueInstallments),
                        if (od.overdueTasks > 0)
                          l.calendarTaskCount(od.overdueTasks),
                      ].join(' · ')),
                      style: context.type.label.copyWith(color: p.danger),
                    ),
                  ),
                  Icon(Icons.chevron_right, size: 18, color: p.danger),
                ]),
              ),
            ),
          ],
        ],
      ]),
    );
  }

  Widget _stat(AppPalette p, IconData icon, String text, Color color) =>
      Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: color),
        const SizedBox(width: 4),
        Text(text, style: HanioType(p).label.copyWith(color: color)),
      ]);
}

/// Ustteki sayfa (takvim, detay) kapaninca haftayi yeniden yukler.
class _ReloadOnReveal extends StatefulWidget {
  const _ReloadOnReveal({required this.child, this.controller});
  final Widget child;
  final CalendarWeekController? controller;

  @override
  State<_ReloadOnReveal> createState() => _ReloadOnRevealState();
}

class _ReloadOnRevealState extends State<_ReloadOnReveal>
    with RouteReloadStateMixin {
  @override
  void initState() {
    super.initState();
    widget.controller?._reload = () => context.read<_WeekCubit>().load();
  }

  @override
  void dispose() {
    widget.controller?._reload = null;
    super.dispose();
  }

  @override
  void onRouteReappear() => context.read<_WeekCubit>().load();

  @override
  Widget build(BuildContext context) => widget.child;
}

class _WeekState {
  const _WeekState(
      {this.loading = true, this.data = const CalendarData(), this.error});
  final bool loading;
  final CalendarData data;
  final String? error;
}

class _WeekCubit extends Cubit<_WeekState> {
  _WeekCubit(this._repo, this._today) : super(const _WeekState()) {
    load();
  }

  final CalendarRepository _repo;
  final DateTime _today;

  Future<void> load() async {
    emit(_WeekState(loading: true, data: state.data));
    try {
      final data =
          await _repo.range(_today, _today.add(const Duration(days: 6)));
      if (!isClosed) emit(_WeekState(loading: false, data: data));
    } catch (e) {
      // Onceki veri varsa korunur; yoksa kart hatayi + "Tekrar dene"yi gosterir.
      if (!isClosed) {
        emit(_WeekState(
            loading: false, data: state.data, error: apiErrorMessage(e)));
      }
    }
  }
}
