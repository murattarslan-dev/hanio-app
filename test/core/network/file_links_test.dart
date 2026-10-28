import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/core/network/file_links.dart';

void main() {
  test('isPrivate yalniz API /files tabanini ozel sayar', () {
    expect(
        FileLinks.isPrivate(
            'https://api.hanio.app/api/v1/files/checks/c/x.jpg'),
        isTrue);
    expect(
        FileLinks.isPrivate('https://files.hanio.app/products/x.jpg'), isFalse);
    expect(FileLinks.isPrivate(''), isFalse);
  });

  test('FileLinkCache sure dolmadan 60 sn once yeniler', () {
    var now = DateTime(2026, 10, 26, 12, 0, 0);
    final c = FileLinkCache(now: () => now);
    c.put('k', 'signed', const Duration(minutes: 10));
    expect(c.get('k'), 'signed');
    now = now.add(const Duration(minutes: 8, seconds: 59));
    expect(c.get('k'), 'signed');
    now = now.add(const Duration(seconds: 2));
    expect(c.get('k'), isNull, reason: 'son 60 sn icinde link yenilenmeli');
    c.put('k', 'signed2', const Duration(minutes: 10));
    c.remove('k');
    expect(c.get('k'), isNull);
  });
}
