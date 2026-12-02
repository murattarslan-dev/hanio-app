import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Ziyaret tipi (API `type`) -> etiket (etkin dil).
Map<String, String> get visitTypeLabels => {
      'planned': l10nCurrent.visitsTypePlanned,
      'unplanned': l10nCurrent.visitsTypeUnplanned,
    };

/// API satirlarindaki `customer_name` alanlarini [known]'a ekler (id -> ad).
Map<String, String> visitNamesFromRows(
    Iterable<Map<String, dynamic>> rows, Map<String, String> known) {
  final out = {...known};
  for (final m in rows) {
    final id = (m['customer_id'] ?? '').toString();
    final name = (m['customer_name'] ?? '').toString().trim();
    if (id.isNotEmpty && name.isNotEmpty) out[id] = name;
  }
  return out;
}

/// Adi henuz bilinmeyen, bos olmayan, tekil musteri id'leri.
List<String> visitNameIdsToFetch(
    Iterable<String> ids, Map<String, String> known) {
  final out = <String>[];
  for (final id in ids) {
    if (id.isEmpty || known.containsKey(id) || out.contains(id)) continue;
    out.add(id);
  }
  return out;
}

/// Listede gosterilen zaman: giris (check-in), yoksa planlanan zaman (yerel
/// saatle; saatsiz plan gun olarak, bitisli plan aralik olarak).
String visitWhenText(Map<String, dynamic> m) {
  final checkIn = (m['check_in_at'] ?? '').toString();
  if (checkIn.isNotEmpty) return dateTimeText(checkIn);
  return visitPlannedText(m);
}

/// Ziyaret acik mi (cikis yapilmamis).
bool visitIsOpen(Map<String, dynamic> m) =>
    (m['check_out_at'] ?? '').toString().isEmpty;

/// Planli ziyaretin zamani: gun, istege bagli baslangic ve bitis saati.
/// Saatsiz plan UTC gece yarisi olarak kaydedilir (eski kayitlarla ayni,
/// takvim gunu kaymaz); saatli plan yerel saatten UTC'ye cevrilir.
/// API: planned_at + planned_end_at (bitis baslangictan once olamaz).
({String plannedAt, String? plannedEndAt}) visitPlanBody(
    DateTime day, ({int h, int m})? start, ({int h, int m})? end) {
  String two(int n) => n.toString().padLeft(2, '0');
  if (start == null) {
    return (
      plannedAt:
          '${day.year.toString().padLeft(4, '0')}-${two(day.month)}-${two(day.day)}T00:00:00Z',
      plannedEndAt: null,
    );
  }
  DateTime at(({int h, int m}) t) =>
      DateTime(day.year, day.month, day.day, t.h, t.m);
  return (
    plannedAt: at(start).toUtc().toIso8601String(),
    plannedEndAt: end == null ? null : at(end).toUtc().toIso8601String(),
  );
}

/// Formdaki saat secimi hatasi: bitis baslangicsiz ya da baslangictan once/esit.
enum VisitTimeIssue { endWithoutStart, endNotAfterStart }

VisitTimeIssue? visitTimeIssue(({int h, int m})? start, ({int h, int m})? end) {
  if (end == null) return null;
  if (start == null) return VisitTimeIssue.endWithoutStart;
  if (end.h * 60 + end.m <= start.h * 60 + start.m) {
    return VisitTimeIssue.endNotAfterStart;
  }
  return null;
}

/// Planlanan zaman metni: "03.12.2026", "03.12.2026 10:00",
/// "03.12.2026 10:00–11:30"; bitis baska gundeyse "03.12.2026 22:00 – 04.12.2026 01:00".
/// Planli degilse bos.
String visitPlannedText(Map<String, dynamic> m) {
  final planned = (m['planned_at'] ?? '').toString();
  final start = DateTime.tryParse(planned);
  if (start == null) return '';
  final s = start.toLocal();
  final end = DateTime.tryParse((m['planned_end_at'] ?? '').toString());
  // Saatsiz plan: UTC gece yarisi (eski/gun kaydi) ya da yerel 00:00.
  if (start.isUtc && start.hour == 0 && start.minute == 0) {
    return dayText(planned);
  }
  if (end == null && s.hour == 0 && s.minute == 0) {
    return dayText(DateTime(s.year, s.month, s.day));
  }
  if (end == null) return dateTimeText(planned);
  final e = end.toLocal();
  if (s.year == e.year && s.month == e.month && s.day == e.day) {
    return '${dateTimeText(planned)}–${timeText(end)}';
  }
  return '${dateTimeText(planned)} – ${dateTimeText(end)}';
}
