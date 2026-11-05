/// Cek/senet yasam dongusu etiketleri (API: POST /checks/:id/{action}).
library;

const checkStatusLabels = {
  'in_portfolio': 'Portföyde',
  'deposited': 'Tahsilde',
  'collected': 'Tahsil edildi',
  'bounced': 'Karşılıksız',
  'returned': 'İade edildi',
  'endorsed': 'Ciro edildi',
  'cancelled': 'İptal',
};

/// Aksiyon dugmeleri (sirasiyla). Dugme bir eylemdir; durum adi degil.
const checkActionLabels = {
  'deposit': 'Bankaya tahsile ver',
  'collect': 'Tahsil edildi olarak işaretle',
  'bounce': 'Karşılıksız olarak işaretle',
  'return': 'Kişiye iade et',
};

/// Gecmis satiri basliklari (check_events.action).
const checkEventLabels = {
  'receive': 'Portföye alındı',
  'deposit': 'Bankaya tahsile verildi',
  'collect': 'Tahsil edildi',
  'bounce': 'Karşılıksız çıktı',
  'return': 'Kişiye iade edildi',
  'endorse': 'Tedarikçiye ciro edildi',
  'endorse_cancel': 'Ciro iptal edildi, portföye döndü',
  'cancel': 'Tahsilat iptal edildi',
};

/// Aksiyon icin kasa/hesap secimi gerekir mi (deposit: banka zorunlu,
/// collect: paranin girecegi hesap; bos ise tahsile verilen hesap).
bool checkActionNeedsAccount(String action) =>
    action == 'deposit' || action == 'collect';

/// Onay metni (kullanici geri alamaz).
String checkActionConfirm(String action, {bool endorsed = false}) =>
    switch (action) {
      'deposit' => 'Çek/senet bankaya tahsile verilecek. Para hareketi olmaz.',
      'collect' =>
        'Tutar portföyden çıkar ve seçilen hesaba girer. Bu işlem geri alınamaz.',
      'bounce' => endorsed
          ? 'Tedarikçiden geri dönen çek/senet karşılıksız işlenecek: tedarikçiye borcunuz ve keşidecinin borcu geri yazılır, ilgili taksitler yeniden açılır. Bu işlem geri alınamaz.'
          : 'Karşılıksız işlenecek: portföyden çıkar, müşteri yeniden borçlanır ve ilgili taksitler yeniden açılır. Bu işlem geri alınamaz.',
      'return' => 'Karşılıksız çek/senet kişiye fiziksel olarak iade edildi.',
      _ => '',
    };

/// Portfoy filtre cipleri: (etiket, status sorgusu).
const checkFilterChips = [
  ('Portföyde', 'in_portfolio'),
  ('Tahsilde', 'deposited'),
  ('Tahsil edildi', 'collected'),
  ('Ciro edildi', 'endorsed'),
  ('Karşılıksız', 'bounced,returned'),
];
