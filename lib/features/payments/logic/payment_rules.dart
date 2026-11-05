import 'dart:math';

import '../../../core/utils/format.dart';
import '../../../l10n/l10n.dart';

/// Tahsilat kurallari ve etiketleri (saf fonksiyonlar). Hesaplar API'de
/// yapilir; burada yalniz gosterim ve paylasim metni uretilir.

Map<String, String> get paymentStatusLabels => {
      'cleared': l10nCurrent.paymentsStatusCleared,
      'cancelled': l10nCurrent.paymentsStatusCancelled,
      'bounced': l10nCurrent.paymentsStatusBounced,
      'pending': l10nCurrent.paymentsStatusPending,
      'draft': l10nCurrent.paymentsStatusDraft,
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
      0 => ' · ${l10nCurrent.paymentsDueTodayShort}',
      > 0 => ' · ${l10nCurrent.paymentsDaysLeft(days)}',
      _ => ' · ${l10nCurrent.paymentsDaysLate(-days)}',
    };

Map<String, String> get paymentMethodNames => {
      'cash': l10nCurrent.paymentsMethodCash,
      'eft': l10nCurrent.paymentsMethodEft,
      'credit_card': l10nCurrent.paymentsMethodCard,
      'check': l10nCurrent.paymentsMethodCheck,
      'promissory_note': l10nCurrent.paymentsMethodNote,
    };

double _n(dynamic v) => v is num ? v.toDouble() : (parseNum(v) ?? 0);

/// Kayit kodu (THS-0001); eski kayitlarda yoksa yontem adi.
String paymentTitle(Map<String, dynamic> p) {
  final code = (p['code'] ?? '').toString();
  if (code.isNotEmpty) return code;
  return p['direction'] == 'out'
      ? l10nCurrent.paymentsChipOut
      : l10nCurrent.paymentsChipIn;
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
  final method = paymentMethodNames[p['method']] ?? (p['method'] ?? '');
  final l = l10nCurrent;
  final b = StringBuffer()
    ..writeln(out ? l.paymentsReceiptTitleOut : l.paymentsReceiptTitleIn)
    ..writeln(l.paymentsReceiptNo(paymentTitle(p)))
    ..writeln(l.paymentsReceiptDate(dayText(p['received_at'])))
    ..writeln(
        l.paymentsReceiptAmount(money(p['amount'], currency: cur), '$method'));
  final allocs = (p['allocations'] as List?) ?? const [];
  if (allocs.isNotEmpty) {
    b.writeln(out ? l.paymentsReceiptOrdersOut : l.paymentsReceiptOrdersIn);
    for (final a in allocs) {
      final m = Map<String, dynamic>.from(a as Map);
      b.writeln(l.paymentsReceiptAllocLine(
          '${m['order_code'] ?? ''}',
          '${m['seq'] ?? ''}',
          money(m['amount'],
              currency: (m['order_currency'] ?? cur).toString())));
    }
  }
  if (hasUnallocated(p)) {
    b.writeln(l
        .paymentsReceiptAdvance(money(p['unallocated_amount'], currency: cur)));
  }
  if (p['status'] == 'cancelled') b.writeln(l.paymentsReceiptCancelled);
  if (companyName.isNotEmpty) b.write(companyName);
  return b.toString().trimRight();
}

/// Kartla tahsilat kosullari: "3 taksit · komisyon %5,2 (52,00 TRY) · hesaba
/// geçiş 29.11.2026". Kart bilgisi yoksa bos.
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
  final l = l10nCurrent;
  final parts = [
    n <= 1 ? l.paymentsSingleShotTitle : l.paymentsInstallments(n),
    l.paymentsCardTermsCommission(
        rateS, money(p['commission_amount'], currency: 'TRY')),
    if (p['value_date'] != null)
      l.paymentsCardTermsValueDate(dayText(p['value_date'])),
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
String categoryImpactText(int n) =>
    n <= 0 ? '' : l10nCurrent.paymentsCategoryImpact(n);
