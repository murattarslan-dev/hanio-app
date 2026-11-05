/// Cek/senet yasam dongusu etiketleri (API: POST /checks/:id/{action}).
library;

import '../../../l10n/l10n.dart';

Map<String, String> get checkStatusLabels => {
      'in_portfolio': l10nCurrent.paymentsCheckStatusInPortfolio,
      'deposited': l10nCurrent.paymentsCheckStatusDeposited,
      'collected': l10nCurrent.paymentsCheckStatusCollected,
      'bounced': l10nCurrent.paymentsCheckStatusBounced,
      'returned': l10nCurrent.paymentsCheckStatusReturned,
      'endorsed': l10nCurrent.paymentsCheckStatusEndorsed,
      'cancelled': l10nCurrent.paymentsCheckStatusCancelled,
    };

/// Aksiyon dugmeleri (sirasiyla). Dugme bir eylemdir; durum adi degil.
Map<String, String> get checkActionLabels => {
      'deposit': l10nCurrent.paymentsCheckActionDeposit,
      'collect': l10nCurrent.paymentsCheckActionCollect,
      'bounce': l10nCurrent.paymentsCheckActionBounce,
      'return': l10nCurrent.paymentsCheckActionReturn,
    };

/// Gecmis satiri basliklari (check_events.action).
Map<String, String> get checkEventLabels => {
      'receive': l10nCurrent.paymentsCheckEventReceive,
      'deposit': l10nCurrent.paymentsCheckEventDeposit,
      'collect': l10nCurrent.paymentsCheckEventCollect,
      'bounce': l10nCurrent.paymentsCheckEventBounce,
      'return': l10nCurrent.paymentsCheckEventReturn,
      'endorse': l10nCurrent.paymentsCheckEventEndorse,
      'endorse_cancel': l10nCurrent.paymentsCheckEventEndorseCancel,
      'cancel': l10nCurrent.paymentsCheckEventCancel,
    };

/// Aksiyon icin kasa/hesap secimi gerekir mi (deposit: banka zorunlu,
/// collect: paranin girecegi hesap; bos ise tahsile verilen hesap).
bool checkActionNeedsAccount(String action) =>
    action == 'deposit' || action == 'collect';

/// Onay metni (kullanici geri alamaz).
String checkActionConfirm(String action, {bool endorsed = false}) =>
    switch (action) {
      'deposit' => l10nCurrent.paymentsCheckConfirmDeposit,
      'collect' => l10nCurrent.paymentsCheckConfirmCollect,
      'bounce' => endorsed
          ? l10nCurrent.paymentsCheckConfirmBounceEndorsed
          : l10nCurrent.paymentsCheckConfirmBounce,
      'return' => l10nCurrent.paymentsCheckConfirmReturn,
      _ => '',
    };

/// Portfoy filtre cipleri: (etiket, status sorgusu).
List<(String, String)> get checkFilterChips => [
      (l10nCurrent.paymentsCheckStatusInPortfolio, 'in_portfolio'),
      (l10nCurrent.paymentsCheckStatusDeposited, 'deposited'),
      (l10nCurrent.paymentsCheckStatusCollected, 'collected'),
      (l10nCurrent.paymentsCheckStatusEndorsed, 'endorsed'),
      (l10nCurrent.paymentsCheckStatusBounced, 'bounced,returned'),
    ];
