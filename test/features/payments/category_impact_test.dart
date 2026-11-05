import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/payment_rules.dart';

void main() {
  const rows = <CategoryCount>[
    (category: 'Yakıt', count: 12),
    (category: 'Yakit', count: 3),
    (category: 'yakit ', count: 2),
    (category: 'Kira', count: 5),
  ];

  test('categoryRenameImpact: buyuk/kucuk harf ve bosluk duyarsiz toplar', () {
    expect(categoryRenameImpact(rows, 'Yakit'), 5);
    expect(categoryRenameImpact(rows, 'Kira'), 5);
    expect(categoryRenameImpact(rows, 'Yok'), 0);
  });

  test('categoryImpactText', () {
    expect(categoryImpactText(5), '5 kayıt etkilenecek.');
    expect(categoryImpactText(0), '');
  });
}
