import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/auth/presentation/widgets/otp_form.dart';

void main() {
  test('yapistirilan koddan yalniz rakamlar alinir', () {
    expect(otpDigits('123456'), '123456');
    expect(otpDigits('123 456'), '123456');
    expect(otpDigits('Kod: 123-456'), '123456');
  });

  test('en fazla 6 hane', () {
    expect(otpDigits('12345678'), '123456');
    expect(otpDigits('12'), '12');
    expect(otpDigits(''), '');
  });
}
