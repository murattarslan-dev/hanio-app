import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/returns/logic/return_math.dart';

void main() {
  test('okutulan koddan seri/lot degeri', () {
    const gs1 = '(01)08806169127099(10)L7(21)SN-9';
    expect(scannedTrackingValue(gs1, 'serial'), 'SN-9');
    expect(scannedTrackingValue(gs1, 'lot'), 'L7');
    expect(scannedTrackingValue(' ABC123 ', 'serial'), 'ABC123');
  });

  test('seri listeye eklenir, tekrar reddedilir', () {
    var r = appendSerial('', 'SN1');
    expect(r.text, 'SN1');
    expect(r.error, isNull);
    r = appendSerial(r.text, 'SN2');
    expect(r.text, 'SN1, SN2');
    r = appendSerial('SN1, SN2', 'SN1');
    expect(r.text, 'SN1, SN2');
    expect(r.error, contains('zaten ekli'));
    expect(appendSerial('SN1', '  ').error, isNotNull);
  });
}
