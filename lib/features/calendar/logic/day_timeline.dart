import '../data/calendar_event.dart';

/// Gun programi (saat cizelgesi) yerlesimi: secili gunun saatli olaylari
/// (ziyaret, gorev) dakika araligina cevrilir, cakisanlar yan yana sutunlara
/// dagitilir. Saf ve testli; cizim widgets/day_timeline_view.dart'ta.

/// Bitisi olmayan olayin cizelgedeki varsayilan suresi (dakika).
const kTimelineDefaultMinutes = 30;

/// Cizelgedeki bir blok: [start]/[end] gun icindeki dakika (bitis ertesi
/// gundeyse 1440), [column]/[columns] cakisma grubundaki yer.
class TimelineBlock {
  const TimelineBlock({
    required this.event,
    required this.start,
    required this.end,
    required this.column,
    required this.columns,
    this.openEnd = false,
  });
  final CalendarEvent event;
  final int start;
  final int end;
  final int column;
  final int columns;

  /// Bitis saati yok (varsayilan sureyle cizildi).
  final bool openEnd;
}

class TimelineLayout {
  const TimelineLayout(this.blocks, this.firstHour, this.lastHour);
  final List<TimelineBlock> blocks;

  /// Cizelgenin gosterilen saat araligi [firstHour, lastHour).
  final int firstHour;
  final int lastHour;
  bool get isEmpty => blocks.isEmpty;
}

/// "HH:MM" -> gun icindeki dakika; gecersizse null.
int? minutesOf(String? hm) {
  if (hm == null) return null;
  final p = hm.split(':');
  if (p.length != 2) return null;
  final h = int.tryParse(p[0]), m = int.tryParse(p[1]);
  if (h == null || m == null || h < 0 || h > 23 || m < 0 || m > 59) {
    return null;
  }
  return h * 60 + m;
}

/// Yalniz saatli ziyaret/gorevler cizelgeye girer; para olaylari listede kalir.
TimelineLayout layoutDayTimeline(List<CalendarEvent> events,
    {int minHours = 3}) {
  final items = <({CalendarEvent e, int s, int en, bool open})>[];
  for (final e in events) {
    if (e.type != CalendarEventType.visit && e.type != CalendarEventType.task) {
      continue;
    }
    final s = minutesOf(e.time);
    if (s == null) continue;
    var end = (e.endDate ?? '').isNotEmpty ? 24 * 60 : minutesOf(e.endTime);
    final open = end == null || end <= s;
    if (open) end = (s + kTimelineDefaultMinutes).clamp(0, 24 * 60);
    items.add((e: e, s: s, en: end, open: open));
  }
  if (items.isEmpty) return const TimelineLayout([], 0, 0);
  items.sort((a, b) => a.s != b.s ? a.s.compareTo(b.s) : b.en.compareTo(a.en));

  // Cakisma gruplari: birbirine zincirle degen olaylar ayni gruptadir; grup
  // icinde her olay bos olan ilk sutuna yerlesir.
  final blocks = <TimelineBlock>[];
  var group = <({CalendarEvent e, int s, int en, bool open, int col})>[];
  var groupEnd = -1;
  void flush() {
    if (group.isEmpty) return;
    final cols = group.map((g) => g.col).reduce((a, b) => a > b ? a : b) + 1;
    for (final g in group) {
      blocks.add(TimelineBlock(
          event: g.e,
          start: g.s,
          end: g.en,
          column: g.col,
          columns: cols,
          openEnd: g.open));
    }
    group = [];
  }

  for (final it in items) {
    if (it.s >= groupEnd) {
      flush();
      groupEnd = it.en;
    } else if (it.en > groupEnd) {
      groupEnd = it.en;
    }
    var col = 0;
    while (group.any((g) => g.col == col && g.en > it.s)) {
      col++;
    }
    group.add((e: it.e, s: it.s, en: it.en, open: it.open, col: col));
  }
  flush();

  final minStart = items.map((i) => i.s).reduce((a, b) => a < b ? a : b);
  final maxEnd = items.map((i) => i.en).reduce((a, b) => a > b ? a : b);
  var first = minStart ~/ 60;
  var last = (maxEnd + 59) ~/ 60;
  if (last - first < minHours) {
    last = (first + minHours).clamp(0, 24);
    first = (last - minHours).clamp(0, 24);
  }
  return TimelineLayout(blocks, first, last);
}

/// Olay saat metni: "10:00", "10:00–11:30", bitis baska gundeyse
/// "22:00 – 04.12.2026 01:00".
String eventTimeText(CalendarEvent e, String Function(DateTime) day) {
  final t = e.time;
  if (t == null) return '';
  final endDate = DateTime.tryParse(e.endDate ?? '');
  if (endDate != null) {
    final et = e.endTime;
    return '$t – ${day(endDate)}${et == null ? '' : ' $et'}';
  }
  if (e.endTime != null) return '$t–${e.endTime}';
  return t;
}
