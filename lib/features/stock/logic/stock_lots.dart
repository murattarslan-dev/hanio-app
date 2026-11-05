// Depo parti (lot) / SKT kurallari. Hesaplar yalniz onizleme ve oneri icindir;
// kesin dagitim ve dogrulama API'dedir (hanio-api stock/lots_logic.go).

/// Depodaki bir partinin bakiyesi (GET /stock/lots satiri).
class LotBalance {
  const LotBalance(
      {required this.lotNo,
      required this.quantity,
      this.expiry,
      this.received});

  final String lotNo;
  final double quantity;
  final DateTime? expiry;
  final DateTime? received;

  factory LotBalance.fromJson(Map<String, dynamic> m) => LotBalance(
        lotNo: '${m['lot_no'] ?? ''}',
        quantity: (m['quantity'] as num?)?.toDouble() ?? 0,
        expiry: parseDay(m['expiry_date']),
        received: DateTime.tryParse('${m['first_received_at'] ?? ''}'),
      );
}

/// Onerilen parti dagilimi.
typedef LotPick = ({String lotNo, double quantity, DateTime? expiry});

/// API tarih alanindan (YYYY-MM-DD ya da ISO) yalniz gun.
DateTime? parseDay(Object? v) {
  final s = '${v ?? ''}';
  if (s.length < 10) return null;
  final d = DateTime.tryParse(s.substring(0, 10));
  return d == null ? null : DateTime(d.year, d.month, d.day);
}

DateTime _day(DateTime t) => DateTime(t.year, t.month, t.day);

/// SKT'ye kalan gun (gecmisse eksi). SKT gunu hala kullanilabilir (0).
int daysLeft(DateTime expiry, DateTime today) =>
    _day(expiry).difference(_day(today)).inDays;

bool isExpired(DateTime? expiry, DateTime today) =>
    expiry != null && daysLeft(expiry, today) < 0;

/// FEFO sirasi: SKT'si en yakin once (SKT'siz en sonda), sonra ilk giren,
/// sonra lot no.
List<LotBalance> sortFefo(Iterable<LotBalance> lots) {
  final out = lots.toList();
  out.sort((a, b) {
    if ((a.expiry == null) != (b.expiry == null)) {
      return a.expiry == null ? 1 : -1;
    }
    if (a.expiry != null && a.expiry != b.expiry) {
      return a.expiry!.compareTo(b.expiry!);
    }
    if (a.received != null && b.received != null && a.received != b.received) {
      return a.received!.compareTo(b.received!);
    }
    return a.lotNo.compareTo(b.lotNo);
  });
  return out;
}

/// [quantity] icin FEFO parti onerisi. SKT'si gecmis partiler varsayilan
/// olarak atlanir. Yetmeyen miktar oneride yer almaz (kalan lotsuz bakiyeden
/// ya da eksiye duser).
List<LotPick> suggestFefo(List<LotBalance> lots, double quantity,
    {required DateTime today, bool skipExpired = true}) {
  var left = quantity;
  final out = <LotPick>[];
  for (final l in sortFefo(lots)) {
    if (left <= 0.00005) break;
    if (l.quantity <= 0 || (skipExpired && isExpired(l.expiry, today))) {
      continue;
    }
    final q = l.quantity < left ? l.quantity : left;
    out.add((lotNo: l.lotNo, quantity: q, expiry: l.expiry));
    left -= q;
  }
  return out;
}

/// SKT durumu: gecmis, kritik (30 gun), yaklasan (90 gun), normal.
enum ExpiryLevel { expired, critical, soon, ok }

ExpiryLevel expiryLevel(int days) {
  if (days < 0) return ExpiryLevel.expired;
  if (days <= 30) return ExpiryLevel.critical;
  if (days <= 90) return ExpiryLevel.soon;
  return ExpiryLevel.ok;
}

/// Kullaniciya gosterilen SKT metni.
String expiryLabel(int days) {
  if (days < 0) return 'SKT ${-days} gün geçti';
  if (days == 0) return 'SKT bugün';
  if (days == 1) return 'SKT yarın';
  return '$days gün kaldı';
}

/// gg.aa.yyyy
String dayLabel(DateTime? d) {
  if (d == null) return '—';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${two(d.day)}.${two(d.month)}.${d.year}';
}

/// YYYY-MM-DD (API tarih parametresi).
String dayParam(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// Cikis/sayim nedenleri (API: sayim|fire|kayip|kirik|skt|diger).
const stockReasonLabels = {
  'sayim': 'Sayım farkı',
  'fire': 'Fire',
  'kirik': 'Kırık / hasarlı',
  'kayip': 'Kayıp',
  'skt': 'SKT geçti',
  'diger': 'Diğer',
};

/// Stok hareketi turu etiketleri (hareket listesi ve depo detayi ayni metni
/// kullanir).
const stockMoveTypeLabels = {
  'in': 'Giriş',
  'out': 'Çıkış',
  'transfer': 'Transfer',
  'adjustment': 'Düzeltme',
};

/// Hareketin gosterilecek tur etiketi: sayimdan gelen duzeltme "Sayım" olur.
String stockMoveLabel(Map<String, dynamic> m) {
  final type = '${m['type'] ?? ''}';
  if (type == 'adjustment' && '${m['ref_type'] ?? ''}' == 'count') {
    return 'Sayım';
  }
  return stockMoveTypeLabels[type] ?? type;
}
