import '../../../core/utils/format.dart';

/// Ziyaret tipi (API `type`) -> Turkce etiket.
const visitTypeLabels = {'planned': 'Planlı', 'unplanned': 'Plansız'};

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

/// Listede gosterilen zaman: giris (check-in), yoksa planlanan tarih; yerel
/// saatle. Planli ziyaret saatsiz (gun) kaydedilir, gun olarak gosterilir.
String visitWhenText(Map<String, dynamic> m) {
  final checkIn = (m['check_in_at'] ?? '').toString();
  if (checkIn.isNotEmpty) return dateTimeText(checkIn);
  final planned = (m['planned_at'] ?? '').toString();
  if (planned.isEmpty) return '';
  final d = DateTime.tryParse(planned);
  if (d != null && d.isUtc && d.hour == 0 && d.minute == 0) {
    return dayText(planned);
  }
  return dateTimeText(planned);
}

/// Ziyaret acik mi (cikis yapilmamis).
bool visitIsOpen(Map<String, dynamic> m) =>
    (m['check_out_at'] ?? '').toString().isEmpty;
