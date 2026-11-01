import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/utils/format.dart';

void main() {
  test('dayText: tek tarih bicimi', () {
    expect(dayText(DateTime(2026, 3, 5)), '05.03.2026');
    expect(dayText('2026-10-28'), '28.10.2026');
    expect(dayText('2026-10-28T00:00:00Z'), '28.10.2026');
    expect(dayText(null), '');
    expect(dayText('x'), '');
  });
}
