import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/transfer_math.dart';

void main() {
  group('splitTransfer', () {
    test('oranla: brut = net + komisyon', () {
      final s = splitTransfer(1000, rate: 5);
      expect(s.commission, 50);
      expect(s.net, 950);
      expect(s.rate, 5);
      expect(s.isValid, isTrue);
    });

    test('kurus yuvarlama API ile ayni', () {
      final s = splitTransfer(333.33, rate: 2.5);
      expect(s.commission, 8.33);
      expect(s.net, 325);
    });

    test('gercek kesinti tutari verilirse oran ondan hesaplanir', () {
      final s = splitTransfer(2000, rate: 5, commission: 30);
      expect(s.commission, 30);
      expect(s.net, 1970);
      expect(s.rate, 1.5);
    });

    test('gecersiz: sifir tutar, komisyon brute esit', () {
      expect(splitTransfer(0, rate: 5).isValid, isFalse);
      expect(splitTransfer(100, commission: 100).isValid, isFalse);
      expect(splitTransfer(100, rate: 100).isValid, isFalse);
    });
  });

  test('rateText', () {
    expect(rateText(5), '5');
    expect(rateText(2.5), '2,5');
    expect(rateText(3.125), '3,125');
    expect(rateText(null), '0');
  });
}
