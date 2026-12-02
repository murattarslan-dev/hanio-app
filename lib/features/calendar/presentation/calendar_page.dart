import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/router/route_reload.dart';
import '../../../core/shell/hub_inset.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../l10n/l10n.dart';
import '../../payments/payments_module.dart';
import '../../tasks/tasks_module.dart';
import '../data/calendar_event.dart';
import '../data/calendar_repository.dart';
import '../logic/calendar_cubit.dart';
import '../logic/day_timeline.dart';
import 'calendar_l10n.dart';
import 'widgets/day_timeline_view.dart';
import 'widgets/event_visuals.dart';

/// Takvim: ay izgarasi (her gunde tur ikonlari), tur filtresi, ay ozeti,
/// gecikenler ve secili gunun ayrintili listesi.
class CalendarPage extends StatelessWidget {
  const CalendarPage({super.key, this.initialDay, this.repository, this.today});
  final DateTime? initialDay;
  final CalendarRepository? repository;

  /// Testler icin "bugun".
  final DateTime? today;

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => CalendarCubit(repository ?? CalendarRepository(),
          initialDay: initialDay, today: today),
      child: RouteReloadListener(
        onReappear: (ctx) => ctx.read<CalendarCubit>().load(),
        child: _View(today: dayOnly(today ?? DateTime.now())),
      ),
    );
  }
}

class _View extends StatelessWidget {
  const _View({required this.today});
  final DateTime today;

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<CalendarCubit, CalendarState>(builder: (context, s) {
      final Widget body;
      if (s.status == CalendarStatus.loading &&
          s.data.events.isEmpty &&
          !s.busy) {
        body = const Center(child: CircularProgressIndicator());
      } else if (s.status == CalendarStatus.error) {
        body = HanioError(
            message: s.error,
            onRetry: () => context.read<CalendarCubit>().load());
      } else {
        body = isWide(context) ? _wide(context, s) : _mobile(context, s);
      }
      return Scaffold(body: body);
    });
  }

  double _bottom(BuildContext context) => HubInset.of(context) > 0
      ? HanioScale.bodyBottom
      : 24 + MediaQuery.viewPaddingOf(context).bottom;

  Widget _mobile(BuildContext context, CalendarState s) {
    return ListView(
      padding: EdgeInsets.fromLTRB(12, 12, 12, _bottom(context)),
      children: [
        _MonthCard(s: s, today: today),
        const SizedBox(height: 10),
        _TypeFilter(s: s),
        if (_hasOverdue(s)) ...[
          const SizedBox(height: 10),
          _OverdueBanner(data: s.data)
        ],
        const SizedBox(height: 14),
        ..._dayDetail(context, s),
      ],
    );
  }

  Widget _wide(BuildContext context, CalendarState s) {
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 18, 22, 30),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
          flex: 3,
          child: Column(children: [
            _MonthCard(s: s, today: today, cellHeight: 84),
            const SizedBox(height: 12),
            _TypeFilter(s: s),
          ]),
        ),
        const SizedBox(width: 18),
        Expanded(
          flex: 2,
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            if (_hasOverdue(s)) ...[
              _OverdueBanner(data: s.data),
              const SizedBox(height: 14)
            ],
            ..._dayDetail(context, s),
          ]),
        ),
      ]),
    );
  }

  bool _hasOverdue(CalendarState s) =>
      s.data.overdueInstallments > 0 || s.data.overdueTasks > 0;

  List<Widget> _dayDetail(BuildContext context, CalendarState s) {
    final p = context.palette;
    final l = context.l10n;
    final d = s.selected;
    final events = s.selectedEvents;
    final (inc, out) = moneyTotals(events);
    final isToday = d == today;
    final timeline = layoutDayTimeline(events);
    return [
      Row(children: [
        Expanded(
          child: Text(
            isToday
                ? l.calendarDayTitleToday(
                    d.day, monthName(l, d.month), weekdayName(l, d.weekday))
                : l.calendarDayTitle(
                    d.day, monthName(l, d.month), weekdayName(l, d.weekday)),
            style: context.type.title,
          ),
        ),
        Text(l.calendarRecordCount(events.length),
            style: context.type.label
                .copyWith(color: p.ink3, fontWeight: FontWeight.w600)),
      ]),
      if (inc > 0 || out > 0) ...[
        const SizedBox(height: 4),
        Text.rich(
          TextSpan(children: [
            if (inc > 0)
              TextSpan(
                  text: l.calendarExpectedInAmount(money(inc, currency: 'TRY')),
                  style: TextStyle(color: p.primaryInk)),
            if (inc > 0 && out > 0)
              TextSpan(text: '  ·  ', style: TextStyle(color: p.ink3)),
            if (out > 0)
              TextSpan(
                  text: l.calendarPayableAmount(money(out, currency: 'TRY')),
                  style: TextStyle(color: p.danger)),
          ]),
          style: context.type.bodySm.copyWith(fontWeight: FontWeight.w700),
        ),
      ],
      const SizedBox(height: 10),
      if (!timeline.isEmpty) ...[
        DayTimelineView(layout: timeline),
        const SizedBox(height: 10),
      ],
      if (events.isEmpty)
        HanioEmptyState(
            icon: Icons.event_available_outlined, title: l.calendarDayEmpty)
      else
        for (final e in events) ...[
          CalendarEventTile(event: e),
          const SizedBox(height: 8)
        ],
    ];
  }
}

/// Ay basligi + ozet + izgara.
class _MonthCard extends StatelessWidget {
  const _MonthCard(
      {required this.s, required this.today, this.cellHeight = 58});
  final CalendarState s;
  final DateTime today;
  final double cellHeight;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final cubit = context.read<CalendarCubit>();
    final (inc, out) = moneyTotals(s.monthEvents);
    final (start, end) = monthGrid(s.month);
    final days = end.difference(start).inDays + 1;
    final byDay = s.byDay;
    final isThisMonth =
        today.year == s.month.year && today.month == s.month.month;

    return HanioCard(
      padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
      child: Column(children: [
        Row(children: [
          IconButton(
              tooltip: l.calendarPrevMonth,
              onPressed: () => cubit.shiftMonth(-1),
              icon: const Icon(Icons.chevron_left)),
          Expanded(
            child: Text(
                l.calendarMonthTitle(
                    monthName(l, s.month.month), '${s.month.year}'),
                textAlign: TextAlign.center,
                style: context.type.subtitle),
          ),
          IconButton(
              tooltip: l.calendarNextMonth,
              onPressed: () => cubit.shiftMonth(1),
              icon: const Icon(Icons.chevron_right)),
        ]),
        if (!isThisMonth || s.selected != today)
          TextButton(
              onPressed: () => cubit.goToday(today),
              child: Text(l.calendarBackToToday)),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 2, 6, 10),
          child: Row(children: [
            Expanded(
                child: _Total(
                    label: l.calendarExpectedIn,
                    value: money(inc, currency: 'TRY'),
                    color: p.primaryInk)),
            Expanded(
                child: _Total(
                    label: l.calendarPayable,
                    value: money(out, currency: 'TRY'),
                    color: out > 0 ? p.danger : p.onSurface)),
          ]),
        ),
        Row(children: [
          for (var wd = 1; wd <= 7; wd++)
            Expanded(
              child: Text(weekdayShort(l, wd),
                  textAlign: TextAlign.center,
                  style: context.type.caption
                      .copyWith(fontWeight: FontWeight.w800)),
            ),
        ]),
        const SizedBox(height: 4),
        if (s.busy)
          const LinearProgressIndicator(minHeight: 2)
        else
          const SizedBox(height: 2),
        for (var w = 0; w < days ~/ 7; w++)
          Row(children: [
            for (var i = 0; i < 7; i++)
              Expanded(
                child: _DayCell(
                  day: start.add(Duration(days: w * 7 + i)),
                  inMonth: start.add(Duration(days: w * 7 + i)).month ==
                      s.month.month,
                  selected: start.add(Duration(days: w * 7 + i)) == s.selected,
                  today: start.add(Duration(days: w * 7 + i)) == today,
                  events:
                      byDay[start.add(Duration(days: w * 7 + i))] ?? const [],
                  height: cellHeight,
                  onTap: () =>
                      cubit.select(start.add(Duration(days: w * 7 + i))),
                ),
              ),
          ]),
      ]),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.label, required this.value, required this.color});
  final String label;
  final String value;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(children: [
      Text(context.l10n.calendarThisMonthLabel(label),
          style: context.type.caption.copyWith(fontWeight: FontWeight.w600)),
      const SizedBox(height: 2),
      FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(value, style: context.type.title.copyWith(color: color)),
      ),
    ]);
  }
}

class _DayCell extends StatelessWidget {
  const _DayCell({
    required this.day,
    required this.inMonth,
    required this.selected,
    required this.today,
    required this.events,
    required this.height,
    required this.onTap,
  });

  final DateTime day;
  final bool inMonth;
  final bool selected;
  final bool today;
  final List<CalendarEvent> events;
  final double height;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final overdue = events.any((e) => e.overdue);
    final numColor = selected
        ? p.onPrimary
        : (inMonth ? p.onSurface : p.ink3.withValues(alpha: 0.6));
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Container(
        height: height,
        margin: const EdgeInsets.all(1.5),
        decoration: BoxDecoration(
          color: selected ? p.primary : null,
          borderRadius: BorderRadius.circular(10),
          border: today && !selected
              ? Border.all(color: p.primary, width: 1.5)
              : null,
        ),
        padding: const EdgeInsets.only(top: 5),
        child: Stack(children: [
          // Tum hucrelerde numara ve ikonlar ortali (icerik genisligine bagli kaymasin).
          SizedBox(
            width: double.infinity,
            child: Column(children: [
              Text('${day.day}',
                  style: context.type.bodySm.copyWith(
                      fontWeight:
                          today || selected ? FontWeight.w800 : FontWeight.w600,
                      color: numColor)),
              const SizedBox(height: 3),
              if (events.isNotEmpty)
                Opacity(
                  opacity: inMonth ? 1 : 0.45,
                  child: selected
                      ? IconTheme.merge(
                          data: IconThemeData(color: p.onPrimary),
                          child: _OnPrimaryIcons(events: events),
                        )
                      : DayTypeIcons(
                          events: events, size: height > 70 ? 14 : 11.5),
                ),
            ]),
          ),
          if (overdue)
            Positioned(
              top: 0,
              right: 5,
              child: Container(
                width: 6,
                height: 6,
                decoration: BoxDecoration(
                    color: selected ? p.onPrimary : p.danger,
                    shape: BoxShape.circle),
              ),
            ),
        ]),
      ),
    );
  }
}

/// Secili (dolu) hucrede ikonlar beyaz.
class _OnPrimaryIcons extends StatelessWidget {
  const _OnPrimaryIcons({required this.events});
  final List<CalendarEvent> events;

  @override
  Widget build(BuildContext context) {
    final on = context.palette.onPrimary;
    final types = <CalendarEventType>[
      for (final t in CalendarEventType.values)
        if (events.any((e) => e.type == t)) t,
    ];
    final shown = types.take(types.length > 4 ? 3 : 4).toList();
    return Wrap(
        spacing: 2,
        runSpacing: 2,
        alignment: WrapAlignment.center,
        children: [
          for (final t in shown) Icon(eventIcon(t), size: 11.5, color: on),
          if (types.length > shown.length)
            Text('+${types.length - shown.length}',
                style: context.type.micro.copyWith(
                    height: 1.1, fontWeight: FontWeight.w800, color: on)),
        ]);
  }
}

/// Tur filtresi + lejant: dokununca tur gizlenir/gosterilir.
class _TypeFilter extends StatelessWidget {
  const _TypeFilter({required this.s});
  final CalendarState s;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final cubit = context.read<CalendarCubit>();
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final t in CalendarEventType.values)
        Builder(builder: (context) {
          final on = !s.hidden.contains(t);
          final (fg, bg) = eventColors(p, t);
          return InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: () => cubit.toggleType(t),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: on ? bg : Colors.transparent,
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: on ? bg : p.line2),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(eventIcon(t), size: 14, color: on ? fg : p.ink3),
                const SizedBox(width: 5),
                Text(eventTypeLabel(context.l10n, t),
                    style: context.type.label.copyWith(
                        color: on ? fg : p.ink3,
                        decoration: on ? null : TextDecoration.lineThrough)),
              ]),
            ),
          );
        }),
    ]);
  }
}

/// Bugune kadar odenmemis taksitler ve gecikmis gorevler.
class _OverdueBanner extends StatelessWidget {
  const _OverdueBanner({required this.data});
  final CalendarData data;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;
    final parts = [
      if (data.overdueReceivable > 0)
        l.calendarOverdueReceivable(
            money(data.overdueReceivable, currency: 'TRY')),
      if (data.overduePayable > 0)
        l.calendarOverduePayable(money(data.overduePayable, currency: 'TRY')),
      if (data.overdueTasks > 0) l.calendarTaskCount(data.overdueTasks),
    ];
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
          color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.warning_amber_rounded, size: 18, color: p.danger),
          const SizedBox(width: 8),
          Expanded(
            child: Text(l.calendarOverdueSummary(parts.join(' · ')),
                style: context.type.label.copyWith(color: p.danger)),
          ),
        ]),
        // Gecikenlerin listesine git: alacak/borc -> tahsilat takibi,
        // gorev -> gecikmis gorevler.
        Wrap(spacing: 4, children: [
          if (data.overdueReceivable > 0 || data.overduePayable > 0)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: p.danger),
              onPressed: () => context.goCollections(),
              icon: const Icon(Icons.chevron_right, size: 18),
              label: Text(l.calendarCollectionsLink),
            ),
          if (data.overdueTasks > 0)
            TextButton.icon(
              style: TextButton.styleFrom(foregroundColor: p.danger),
              onPressed: () => context.goTasksOverdue(),
              icon: const Icon(Icons.chevron_right, size: 18),
              label: Text(l.calendarOverdueTasksLink),
            ),
        ]),
      ]),
    );
  }
}
