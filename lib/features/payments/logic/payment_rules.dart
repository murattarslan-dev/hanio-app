import 'dart:math';

import '../../../core/utils/format.dart';

/// Tahsilat kurallari ve etiketleri (saf fonksiyonlar). Hesaplar API'de
/// yapilir; burada yalniz gosterim ve paylasim metni uretilir.

const paymentStatusLabels = {
  'cleared': 'Kesinleşti',
  'cancelled': 'İptal edildi',
  'bounced': 'Karşılıksız',
  'pending': 'Bekliyor',
  'draft': 'Taslak',
};

/// Otomatik KDV taslagi: kasaya islemez, odeyince onaylanir.
bool isDraft(Map<String, dynamic> p) => p['status'] == 'draft';

/// Taslak odemenin son gunune kalan gun (gecmisse eksi); tarih yoksa null.
int? draftDaysLeft(dynamic due, DateTime today) {
  final d = DateTime.tryParse('${due ?? ''}');
  if (d == null) return null;
  final a = DateTime.utc(d.year, d.month, d.day);
  final b = DateTime.utc(today.year, today.month, today.day);
  return a.difference(b).inDays;
}

/// " · 3 gün kaldı", " · bugün", " · 5 gün gecikti" (null ise '').
String draftDueText(int? days) => switch (days) {
      null => '',
      0 => ' · bugün',
      > 0 => ' · $days gün kaldı',
      _ => ' · ${-days} gün gecikti',
    };

const paymentMethodNames = {
  'cash': 'Nakit',
  'eft': 'Havale/EFT',
  'credit_card': 'Kart',
  'check': 'Çek',
  'promissory_note': 'Senet',
};

double _n(dynamic v) => v is num ? v.toDouble() : (parseNum(v) ?? 0);

/// Kayit kodu (THS-0001); eski kayitlarda yoksa yontem adi.
String paymentTitle(Map<String, dynamic> p) {
  final code = (p['code'] ?? '').toString();
  if (code.isNotEmpty) return code;
  final dir = p['direction'] == 'out' ? 'Ödeme' : 'Tahsilat';
  return dir;
}

/// Acikta (siparise baglanmamis) tutar var mi.
bool hasUnallocated(Map<String, dynamic> p) =>
    p['status'] == 'cleared' && _n(p['unallocated_amount']) > 0.005;

/// Iptal edilmis / karsiliksiz kayit (toplamlara girmez; listede soluk).
bool isVoided(Map<String, dynamic> p) =>
    p['status'] == 'cancelled' || p['status'] == 'bounced';

/// Tekrar gonderimde ayni kalan istek anahtari (form acildiginda bir kez).
String newIdempotencyKey([Random? rnd]) {
  final r = rnd ?? Random.secure();
  const hex = '0123456789abcdef';
  return List.generate(32, (_) => hex[r.nextInt(16)]).join();
}

/// Musteriye WhatsApp / e-posta ile gonderilecek makbuz metni.
String receiptShareText(Map<String, dynamic> p, {String companyName = ''}) {
  final out = p['direction'] == 'out';
  final cur = (p['currency'] ?? 'TRY').toString();
  final date = (p['received_at'] ?? '').toString().split('T').first;
  final method = paymentMethodNames[p['method']] ?? (p['method'] ?? '');
  final b = StringBuffer()
    ..writeln(out ? 'Ödeme bilgisi' : 'Tahsilat makbuzu')
    ..writeln('No: ${paymentTitle(p)}')
    ..writeln('Tarih: ${_trDate(date)}')
    ..writeln('Tutar: ${money(p['amount'], currency: cur)} ($method)');
  final allocs = (p['allocations'] as List?) ?? const [];
  if (allocs.isNotEmpty) {
    b.writeln(out ? 'Kapanan siparişler:' : 'Ödenen siparişler:');
    for (final a in allocs) {
      final m = Map<String, dynamic>.from(a as Map);
      b.writeln(
          '- ${m['order_code'] ?? ''} / ${m['seq'] ?? ''}. taksit: ${money(m['amount'], currency: (m['order_currency'] ?? cur).toString())}');
    }
  }
  if (hasUnallocated(p)) {
    b.writeln('Avans: ${money(p['unallocated_amount'], currency: cur)}');
  }
  if (p['status'] == 'cancelled') b.writeln('Bu kayıt iptal edilmiştir.');
  if (companyName.isNotEmpty) b.write(companyName);
  return b.toString().trimRight();
}

String _trDate(String iso) {
  final p = iso.split('-');
  return p.length == 3 ? '${p[2]}.${p[1]}.${p[0]}' : iso;
}

/// Kartla tahsilat kosullari: "3 taksit · komisyon %5,2 (52,00 TRY) · hesaba
/// geçiş 2026-11-29". Kart bilgisi yoksa bos.
String cardTermsText(Map<String, dynamic> p) {
  final n = (p['card_installments'] as num?)?.toInt();
  if (n == null) return '';
  final rate = _n(p['commission_rate']);
  final rateS = rate == rate.roundToDouble()
      ? rate.toStringAsFixed(0)
      : rate
          .toStringAsFixed(2)
          .replaceAll(RegExp(r'0+$'), '')
          .replaceAll('.', ',');
  final parts = [
    n <= 1 ? 'Tek çekim' : '$n taksit',
    'komisyon %$rateS (${money(p['commission_amount'], currency: 'TRY')})',
    if (p['value_date'] != null)
      'hesaba geçiş ${p['value_date'].toString().split('T').first}',
  ];
  return parts.join(' · ');
}

/// Kategori adi + kayit sayisi (`GET /payments/categories?with_counts=1`).
typedef CategoryCount = ({String category, int count});

/// Yeniden adlandirma/birlestirmede etkilenecek kayit sayisi. API eslemeyi
/// buyuk/kucuk harf ve bosluk duyarsiz yapar: ayni yazimin tum varyantlari
/// sayilir.
int categoryRenameImpact(List<CategoryCount> rows, String from) {
  final key = from.trim().toLowerCase();
  var n = 0;
  for (final r in rows) {
    if (r.category.trim().toLowerCase() == key) n += r.count;
  }
  return n;
}

/// Onay metnindeki etki satiri: "12 kayıt etkilenecek."
String categoryImpactText(int n) => n <= 0 ? '' : '$n kayıt etkilenecek.';
