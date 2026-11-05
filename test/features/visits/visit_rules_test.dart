import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/utils/format.dart';
import 'package:hanio_app/features/visits/logic/visit_rules.dart';

void main() {
  test('visitNameIdsToFetch: bilinen, bos ve tekrar edenler atlanir', () {
    expect(
        visitNameIdsToFetch(['a', '', 'b', 'a', 'c'], {'b': 'B'}), ['a', 'c']);
  });

  test('visitWhenText: giris yerel saatle, planli gun olarak', () {
    const iso = '2026-10-09T11:00:00Z';
    expect(visitWhenText({'check_in_at': iso}), dateTimeText(iso));
    expect(visitWhenText({'planned_at': '2026-10-09T00:00:00Z'}), '09.10.2026');
    expect(visitWhenText({}), '');
  });

  test('visitIsOpen', () {
    expect(visitIsOpen({}), isTrue);
    expect(visitIsOpen({'check_out_at': '2026-10-09T11:00:00Z'}), isFalse);
  });
}
