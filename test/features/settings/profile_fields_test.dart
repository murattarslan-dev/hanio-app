import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/settings/logic/profile_fields.dart';

void main() {
  group('nationalIdText', () {
    test('bos gecilebilir', () {
      expect(nationalIdText(''), isNull);
      expect(nationalIdText(null), isNull);
    });
    test('gecerli numara', () {
      expect(nationalIdText('10000000146'), isNull);
      expect(isValidTcKimlik('10000000146'), isTrue);
    });
    test('hane sayisi ve kontrol hanesi', () {
      expect(nationalIdText('1234'), isNotNull);
      expect(nationalIdText('12345678901'), isNotNull);
      expect(nationalIdText('01234567890'), isNotNull);
      expect(nationalIdText('1000000014a'), isNotNull);
    });
  });

  test('postalCodeText', () {
    expect(postalCodeText(''), isNull);
    expect(postalCodeText('34000'), isNull);
    expect(postalCodeText('3400'), isNotNull);
  });

  test('dateOnlyValue', () {
    expect(dateOnlyValue('1990-05-03T00:00:00Z'), '1990-05-03');
    expect(dateOnlyValue('1990-05-03'), '1990-05-03');
    expect(dateOnlyValue(''), isNull);
    expect(dateOnlyValue(null), isNull);
  });

  test('cinsiyet etiketleri API degerlerini korur', () {
    expect(kGenderLabels.keys, ['erkek', 'kadin', 'diger']);
    expect(kGenderLabels['kadin'], 'Kadın');
  });
}
