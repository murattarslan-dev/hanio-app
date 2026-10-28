import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/partners/logic/partner_revenue.dart';

void main() {
  test('yalniz onayli/teslim satislar ciroya girer', () {
    expect(countsTowardRevenue({'direction': 'sale', 'status': 'confirmed'}),
        isTrue);
    expect(countsTowardRevenue({'direction': 'sale', 'status': 'delivered'}),
        isTrue);
    expect(
        countsTowardRevenue({'direction': 'sale', 'status': 'draft'}), isFalse);
    expect(countsTowardRevenue({'direction': 'sale', 'status': 'cancelled'}),
        isFalse);
    expect(
        countsTowardRevenue({'direction': 'purchase', 'status': 'delivered'}),
        isFalse);
    // Yon alani yoksa satis varsayilir.
    expect(countsTowardRevenue({'status': 'confirmed'}), isTrue);
  });

  test('12 ay cirosu taslak ve iptali atlar, eski siparisi saymaz', () {
    final since = DateTime(2025, 10, 28);
    final orders = [
      {'status': 'confirmed', 'order_date': '2026-09-01', 'grand_total': 1000},
      {'status': 'draft', 'order_date': '2026-09-02', 'grand_total': 5000},
      {'status': 'cancelled', 'order_date': '2026-09-03', 'grand_total': 7000},
      {'status': 'delivered', 'order_date': '2026-10-01', 'grand_total': 250},
      {'status': 'delivered', 'order_date': '2025-01-01', 'grand_total': 9000},
      {'status': 'delivered', 'order_date': '', 'grand_total': 9000},
    ];
    final total = revenueSince(
        orders, since, (o) => (o['grand_total'] as num).toDouble());
    expect(total, 1250);
  });
}
