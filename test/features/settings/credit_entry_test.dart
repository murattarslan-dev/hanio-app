import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/settings/logic/credit_entry.dart';

void main() {
  test('tur etiketleri', () {
    expect(creditKindLabel('welcome'), 'Hoş geldin hakkı');
    expect(creditKindLabel('purchase'), 'Paket alımı');
    expect(creditKindLabel('manual'), 'Hak düzeltmesi');
    expect(creditKindLabel('refund'), 'İptal iadesi');
    expect(creditKindLabel('bilinmeyen'), 'Hareket');
    expect(creditKindLabel('reactivation'), 'Yeniden aktif etme');
    expect(creditKindLabel('reactivation_refund'), 'İptal iadesi');
  });

  test('yeniden aktif etme satirlari da teklife referans verir', () {
    for (final k in ['reactivation', 'reactivation_refund']) {
      final m = {'kind': k, 'order_id': 'o1', 'order_code': 'T-12'};
      expect(creditLinksOrder(m), isTrue, reason: k);
      expect(creditOrderId(m), 'o1', reason: k);
    }
  });

  test('iptal iadesi satiri da teklife referans verir', () {
    final m = {
      'kind': 'refund',
      'delta': 1,
      'order_id': 'o1',
      'order_code': 'T-12',
      'customer_name': 'Alfa'
    };
    expect(creditLinksOrder(m), isTrue);
    expect(creditEntryTitle(m), 'T-12 · Alfa');
    expect(creditOrderId(m), 'o1');
    expect(creditDeltaText(m['delta']), '+1');
  });

  test('kullanim satiri teklife referans verir', () {
    final m = {
      'kind': 'usage',
      'delta': -1,
      'order_id': 'o1',
      'order_code': 'T-12',
      'customer_name': 'Alfa'
    };
    expect(creditEntryTitle(m), 'T-12 · Alfa');
    expect(creditOrderId(m), 'o1');
    expect(
        creditEntryTitle(
            {'kind': 'usage', 'order_id': 'o1', 'customer_name': 'Alfa'}),
        'Teklif · Alfa');
    expect(creditEntryTitle({'kind': 'usage', 'order_id': null}),
        'Teklif (silinmiş)');
    expect(creditOrderId({'kind': 'usage', 'order_id': null}), isNull);
  });

  test('kullanim disi satirlar teklife gitmez', () {
    final m = {'kind': 'welcome', 'delta': 200, 'note': 'Hos geldin hakki'};
    expect(creditEntryTitle(m), 'Hoş geldin hakkı');
    expect(creditOrderId(m), isNull);
  });

  test('isaretli miktar', () {
    expect(creditDeltaText(200), '+200');
    expect(creditDeltaText(-1), '-1');
    expect(creditDeltaText(null), '0');
  });
}
