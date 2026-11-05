import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/utils/form_values.dart';
import 'package:hanio_app/core/utils/format.dart';

void main() {
  group('putText', () {
    test('olusturmada bos alan gonderilmez', () {
      final b = <String, dynamic>{};
      putText(b, 'phone', '  ', editing: false);
      expect(b.containsKey('phone'), isFalse);
    });
    test('duzenlemede bos alan null gider (temizlenebilsin)', () {
      final b = <String, dynamic>{};
      putText(b, 'phone', '', editing: true);
      expect(b.containsKey('phone'), isTrue);
      expect(b['phone'], isNull);
    });
    test('NOT NULL metin kolonunda bos string gider', () {
      final b = <String, dynamic>{};
      putText(b, 'note', '', editing: true, nullable: false);
      expect(b['note'], '');
    });
    test('dolu alan kirpilir', () {
      final b = <String, dynamic>{};
      putText(b, 'name', '  Ayşe ', editing: true);
      expect(b['name'], 'Ayşe');
    });
  });

  test('putValue', () {
    final b = <String, dynamic>{};
    putValue(b, 'birth', null, editing: true);
    putValue(b, 'x', null, editing: false);
    putValue(b, 'g', 'kadin', editing: false);
    expect(b, {'birth': null, 'g': 'kadin'});
  });

  test('dogrulayicilar', () {
    expect(emailText('a@b.co'), isNull);
    expect(emailText('ab.co'), isNotNull);
    expect(emailText(''), isNull);
    expect(emailText('', required: true), isNotNull);
    expect(phoneText('0532 123 45 67'), isNull);
    expect(phoneText('12345'), isNotNull);
    expect(phoneText('abc'), isNotNull);
    expect(taxNumberText('1234567890'), isNull);
    expect(taxNumberText('12345678901'), isNull);
    expect(taxNumberText('123'), isNotNull);
    expect(taxNumberText('12a4567890'), isNotNull);
    expect(percentText('18'), isNull);
    expect(percentText('12,5'), isNull);
    expect(percentText('150'), isNotNull);
    expect(percentText('-1'), isNotNull);
    expect(amountText('1.250,50'), isNull);
    expect(amountText('-5'), isNotNull);
    expect(amountText('0', allowZero: false), isNotNull);
    expect(rangeText('100', '50'), isNotNull);
    expect(rangeText('50', ''), isNull);
    expect(requiredText(' '), isNotNull);
  });

  test('dateTimeText yerel saate cevirir', () {
    final utc = DateTime.utc(2026, 11, 5, 7, 30);
    final l = utc.toLocal();
    String two(int n) => n.toString().padLeft(2, '0');
    expect(dateTimeText(utc.toIso8601String()),
        '${two(l.day)}.${two(l.month)}.${l.year} ${two(l.hour)}:${two(l.minute)}');
    expect(dateTimeText(null), '');
    expect(timeText('bad'), '');
  });
}
