import '../../../l10n/l10n.dart';
import '../../documents/documents_module.dart' show DocKind;

/// Ekranda gosterilen siparis durum etiketleri (metinler ARB'de). PDF'teki
/// sabit etiketler `logic/order_document.dart`'tadir.
const orderStatusKeys = ['draft', 'confirmed', 'delivered', 'cancelled'];
const orderPaymentKeys = ['unpaid', 'partial', 'paid'];
const orderDeliveryKeys = ['pending', 'partial', 'delivered'];

String orderStatusLabel(AppLocalizations l, String k) => switch (k) {
      'draft' => l.ordersStatusDraft,
      'confirmed' => l.ordersStatusConfirmed,
      'delivered' => l.ordersStatusDelivered,
      'cancelled' => l.ordersStatusCancelled,
      _ => k,
    };

String orderPaymentLabel(AppLocalizations l, String k) => switch (k) {
      'unpaid' => l.ordersPaymentUnpaid,
      'partial' => l.ordersPaymentPartial,
      'paid' => l.ordersPaymentPaid,
      _ => k,
    };

String orderDeliveryLabel(AppLocalizations l, String k) => switch (k) {
      'pending' => l.ordersDeliveryPending,
      'partial' => l.ordersDeliveryPartial,
      'delivered' => l.ordersDeliveryDelivered,
      _ => k,
    };

String installmentStatusLabel(AppLocalizations l, String k) => switch (k) {
      'pending' => l.ordersInstPending,
      'partial' => l.ordersInstPartial,
      'paid' => l.ordersInstPaid,
      'overdue' => l.ordersInstOverdue,
      _ => k,
    };

/// Belge turunun ekran basligi (Teklif / Satis Ozeti / Alis Ozeti).
String docKindTitle(AppLocalizations l, DocKind k) => switch (k) {
      DocKind.draft => l.ordersDocKindDraft,
      DocKind.sales => l.ordersDocKindSales,
      DocKind.purchase => l.ordersDocKindPurchase,
    };
