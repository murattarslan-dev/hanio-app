import 'package:material_ui/material_ui.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/utils/format.dart';
import '../../../../core/widgets/hanio_ui.dart';
import '../../../../l10n/l10n.dart';
import '../../../orders/orders_module.dart';
import '../../../payments/payments_module.dart';
import '../../../tasks/tasks_module.dart';
import '../../../visits/visits_module.dart';
import '../../data/calendar_event.dart';
import '../../logic/calendar_cubit.dart';
import '../../logic/day_timeline.dart';
import '../calendar_l10n.dart';

/// Tur ikonu. Takvim hucresinde kucuk, gun detayinda kutu icinde kullanilir.
IconData eventIcon(CalendarEventType t) => switch (t) {
      CalendarEventType.visit => Icons.place_outlined,
      CalendarEventType.task => Icons.task_alt,
      CalendarEventType.receivable => Icons.south_west,
      CalendarEventType.payable => Icons.north_east,
      CalendarEventType.check => Icons.receipt_outlined,
      CalendarEventType.note => Icons.description_outlined,
      CalendarEventType.pos => Icons.credit_card_outlined,
      CalendarEventType.forecast => Icons.auto_graph,
    };

/// Tur rengi (on plan, arka plan) — yalniz paletten.
(Color, Color) eventColors(AppPalette p, CalendarEventType t) => switch (t) {
      CalendarEventType.visit => (p.primaryInk, p.primaryTint),
      CalendarEventType.task => (p.ink2, p.surfaceAlt),
      CalendarEventType.receivable => (p.primaryInk, p.primaryTint),
      CalendarEventType.payable => (p.danger, p.dangerBg),
      CalendarEventType.check ||
      CalendarEventType.note ||
      CalendarEventType.pos =>
        (p.accentInk, p.accentBg),
      CalendarEventType.forecast => (p.ink3, p.surfaceAlt),
    };

/// Olayin kaydina git (ziyaret, gorev, siparis, cek/senet, kasa).
void openEvent(BuildContext context, CalendarEvent e) {
  final fc = e.forecast;
  if (fc != null) {
    // Tahmin: gerceklesti -> form dolu acilir; duzenli degil -> gizlenir.
    CalendarCubit? cubit;
    try {
      cubit = context.read<CalendarCubit>();
    } catch (_) {
      // Takvim disindan (ust agacta cubit yok) acildiysa yenilenecek liste yok.
    }
    void reload() {
      final c = cubit;
      if (c != null && !c.isClosed) c.load();
    }

    // "Geri al" (gizleme geri alindi) da takvimi yeniler.
    context.openForecast(fc, onRestored: reload).then((changed) {
      if (changed) reload();
    });
    return;
  }
  final id = e.refId;
  if (id == null) return;
  switch (e.refType) {
    case 'visit':
      context.goVisitDetail(id);
    case 'task':
      context.goTaskDetail(id);
    case 'order':
      context.goOrderDetail(id);
    case 'check':
      context.goCheckDetail(id);
    case 'cash_account':
      context.goCashAccountDetail(id);
  }
}

/// Gun detayindaki satir: tur ikonu, baslik/aciklama, tutar ve durum.
class CalendarEventTile extends StatelessWidget {
  const CalendarEventTile({super.key, required this.event});
  final CalendarEvent event;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final e = event;
    final (fg, bg) = eventColors(p, e.type);
    final done = e.status == 'done';
    final sub = [
      if (e.time != null) eventTimeText(e, (d) => dayText(d)),
      eventTypeLabel(context.l10n, e.type),
      if (e.subtitle.isNotEmpty) e.subtitle,
    ].join(' · ');
    final status = e.statusLabel;
    return HanioListCard(
      onTap: e.refId == null && e.forecast == null
          ? null
          : () => openEvent(context, e),
      leading: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
        child: Icon(eventIcon(e.type), size: 19, color: fg),
      ),
      title: Text(
        e.title.isEmpty ? eventTypeLabel(context.l10n, e.type) : e.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: done
            ? TextStyle(color: p.ink3, decoration: TextDecoration.lineThrough)
            : null,
      ),
      subtitle: Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis),
      trailing: Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (e.amount != null && e.type == CalendarEventType.forecast)
              // Tahmin: yaklasik, italik ve soluk (gercek kayitlardan ayrilsin).
              Text(
                '≈ ${e.status == 'out' ? '−' : ''}${money(e.amount, currency: e.currency)}',
                style: context.type.body.copyWith(
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w700,
                    color: p.ink3),
              )
            else if (e.amount != null)
              Text(
                '${e.type == CalendarEventType.payable ? '− ' : ''}${money(e.amount, currency: e.currency)}',
                style: context.type.body.copyWith(
                    fontWeight: FontWeight.w800,
                    color: e.type == CalendarEventType.payable
                        ? p.danger
                        : p.onSurface),
              ),
            if (status.isNotEmpty)
              Text(status,
                  style: context.type.caption.copyWith(
                      fontWeight: FontWeight.w800,
                      color: e.overdue || e.status == 'missed'
                          ? p.danger
                          : (done ? p.ink3 : p.primaryInk))),
          ]),
    );
  }
}

/// Takvim hucresindeki kucuk tur ikonlari (tur basina bir tane, en fazla 4).
class DayTypeIcons extends StatelessWidget {
  const DayTypeIcons(
      {super.key, required this.events, this.size = 12, this.max = 4});
  final List<CalendarEvent> events;
  final double size;
  final int max;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final types = <CalendarEventType>[];
    for (final t in CalendarEventType.values) {
      if (events.any((e) => e.type == t)) types.add(t);
    }
    final shown = types.take(types.length > max ? max - 1 : max).toList();
    final more = types.length - shown.length;
    return Wrap(
      spacing: 2,
      runSpacing: 2,
      alignment: WrapAlignment.center,
      children: [
        for (final t in shown)
          Icon(eventIcon(t), size: size, color: eventColors(p, t).$1),
        if (more > 0)
          Text('+$more',
              style: context.type.micro
                  .copyWith(height: 1.1, fontWeight: FontWeight.w800)),
      ],
    );
  }
}
