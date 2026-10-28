import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/utils/external_url.dart';

void main() {
  test('safeExternalUri yalniz http(s) kabul eder', () {
    expect(safeExternalUri('https://files.hanio.app/signed/a.pdf')?.host,
        'files.hanio.app');
    expect(safeExternalUri(' http://localhost:8080/uploads/x.png ')?.scheme,
        'http');
    for (final bad in [
      'javascript:alert(1)',
      'intent://x#Intent;end',
      'file:///etc/passwd',
      'ftp://x/y',
      '',
      'not a url',
      'https://'
    ]) {
      expect(safeExternalUri(bad), isNull, reason: bad);
    }
  });
}
