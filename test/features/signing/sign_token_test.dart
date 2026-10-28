import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/signing/logic/sign_token.dart';

void main() {
  test('isValidSignToken API token bicimini kabul eder', () {
    expect(isValidSignToken('a' * 48), isTrue);
    expect(isValidSignToken('0123456789abcdef0123456789abcdef'), isTrue);
    expect(isValidSignToken('A-Z_09' * 8), isTrue);
  });

  test('isValidSignToken yol gezinmesi ve kisa/uzun degerleri reddeder', () {
    expect(isValidSignToken('../../orders/x/signature-requests/y/cancel?'),
        isFalse);
    expect(isValidSignToken('..%2F..%2Fauth%2Flogout'), isFalse);
    expect(isValidSignToken('abc'), isFalse);
    expect(isValidSignToken('a' * 129), isFalse);
    expect(isValidSignToken(''), isFalse);
    expect(isValidSignToken('a/b' * 16), isFalse);
  });

  test('isValidCompanyId yalniz UUID', () {
    expect(isValidCompanyId('123e4567-e89b-12d3-a456-426614174000'), isTrue);
    expect(isValidCompanyId('../x'), isFalse);
    expect(isValidCompanyId('123e4567e89b12d3a456426614174000'), isFalse);
  });
}
