import '../../../l10n/l10n.dart';
import '../data/pdf_template.dart';
import 'pdf_renderer.dart';

/// Editordeki canli onizleme icin ornek belge. Sirket bilgisi GERCEK
/// (logo/unvan/vergi), siparis ve partner uydurmadir. Ornek veri (ad, adres,
/// urun adlari) bilerek Turkce sabit kalir; durum etiketleri uygulama dilinde.
DocumentPdfData demoDocumentData(Map<String, dynamic> company, DocKind kind) {
  return DocumentPdfData(
    kind: kind,
    company: company,
    preparedBy: 'Ahmet Yılmaz',
    partnerContact: 'Zeynep Kaya',
    partner: const {
      'name': 'Örnek Ticaret A.Ş.',
      'tax_office': 'Kadıköy',
      'tax_number': '1234567890',
      'address': 'Bağdat Cad. No: 42, Kadıköy / İstanbul',
      'phone': '0216 000 00 00',
    },
    order: const {
      'code': 'ÖRN-2026-0142',
      'order_date': '2026-07-28T00:00:00Z',
      'currency': 'TRY',
      'fx_rate_to_try': 1,
      'status': 'confirmed',
      'payment_status': 'partial',
      'delivery_status': 'pending',
      'subtotal': 48500,
      'tax_total': 9700,
      'grand_total': 58200,
      'paid_amount': 20000,
      'remaining_amount': 38200,
      'notes':
          'Teslimat adresi fatura adresinden farklıdır, lütfen teyit ediniz.',
      'items': [
        {
          'name_snapshot': 'Paslanmaz Çelik Bağlantı Elemanı 12mm',
          'quantity': 250,
          'unit_price': 120,
          'discount': 0,
          'tax_rate': 20,
          'line_total': 30000,
        },
        // Paket bilesenleri: sablon onizlemesinde paket gorunumu de gorulsun.
        {
          'group_id': 'demo-paket',
          'name_snapshot': 'Endüstriyel Conta Seti (10\'lu)',
          'quantity': 40,
          'unit_price': 350,
          'discount': 1000,
          'tax_rate': 20,
          'line_total': 13000,
        },
        {
          'group_id': 'demo-paket',
          'name_snapshot': 'Montaj ve devreye alma hizmeti',
          'quantity': 1,
          'unit_price': 5500,
          'discount': 0,
          'tax_rate': 20,
          'line_total': 5500,
        },
      ],
      'groups': [
        {
          'id': 'demo-paket',
          'name_snapshot': 'Bakım ve Devreye Alma Paketi',
          'quantity': 1
        },
      ],
      'installments': [
        {
          'seq': 1,
          'due_date': '2026-08-15T00:00:00Z',
          'amount': 29100,
          'paid_amount': 20000,
          'status': 'partial',
        },
        {
          'seq': 2,
          'due_date': '2026-09-15T00:00:00Z',
          'amount': 29100,
          'paid_amount': 0,
          'status': 'pending',
        },
      ],
    },
    orderStatusLabels: {'confirmed': l10nCurrent.ordersStatusConfirmed},
    paymentStatusLabels: {'partial': l10nCurrent.ordersPaymentPartial},
    deliveryStatusLabels: {'pending': l10nCurrent.ordersDeliveryPending},
    installmentStatusLabels: {
      'partial': l10nCurrent.ordersInstPartial,
      'pending': l10nCurrent.ordersInstPending,
    },
  );
}
