/// Siparisin odeme/borc dogurup dogurmadigi.
///
/// Taslak teklif henuz borc degildir; iptal edilmis siparisin cari kaydi ve
/// tahsilat dagitimlari API'de geri alinir (`reverseConfirmation`). Ikisinde de
/// "Ödenecek / Kalan / Ödenmedi" gosterilmez, taksitleri odenemez.
library;

/// Odeme beklenen (onayli ya da teslim edilmis) siparis mi?
bool orderOwesPayment(String? status) => status != 'draft' && status != 'cancelled';

/// Borc dogurmayan siparis icin odeme alaninda gosterilecek kisa not
/// (borc doguran sipariste null).
String? orderNoPaymentNote(String? status) => switch (status) {
      'draft' => 'Onaylanınca',
      'cancelled' => 'İptal edildi',
      _ => null,
    };
