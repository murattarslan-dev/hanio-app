/// Siparisin odeme/borc dogurup dogurmadigi.
///
/// Taslak teklif henuz borc degildir; iptal edilmis siparisin cari kaydi ve
/// tahsilat dagitimlari API'de geri alinir (`reverseConfirmation`). Ikisinde de
/// "Ödenecek / Kalan / Ödenmedi" gosterilmez, taksitleri odenemez.
library;

import '../../../l10n/l10n.dart';

/// Odeme beklenen (onayli ya da teslim edilmis) siparis mi?
bool orderOwesPayment(String? status) =>
    status != 'draft' && status != 'cancelled';

/// Borc dogurmayan siparis icin odeme alaninda gosterilecek kisa not
/// (borc doguran sipariste null).
String? orderNoPaymentNote(String? status) => switch (status) {
      'draft' => l10nCurrent.ordersNoPaymentNoteDraft,
      'cancelled' => l10nCurrent.ordersNoPaymentNoteCancelled,
      _ => null,
    };

double _n(dynamic v) => v is num ? v.toDouble() : 0;

/// Iade alinabilir mi: onayli/teslim edilmis siparis (satis ya da alis) ve
/// teslim edilip henuz geri iade edilmemis bir kalemi var (API kurali ile ayni).
bool orderCanReturn(Map<String, dynamic> o) {
  final st = o['status'];
  if (st != 'confirmed' && st != 'delivered') return false;
  return ((o['items'] as List?) ?? const []).any((it) =>
      _n((it as Map)['delivered_quantity']) - _n(it['returned_quantity']) >
      0.00005);
}

/// Siparisin iade/degisim kaydi var mi (varsa API iptale izin vermez).
bool orderHasReturns(Map<String, dynamic> o) =>
    _n(o['returned_amount']) > 0 ||
    ((o['items'] as List?) ?? const [])
        .any((it) => _n((it as Map)['returned_quantity']) > 0);
