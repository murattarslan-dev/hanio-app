import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/collection_rules.dart';

void main() {
  test('noteClosedMessage: kapatilan kayit SnackBar metni', () {
    expect(
        noteClosedMessage('promise', 'kept'), 'Söz tutuldu olarak işaretlendi');
    expect(noteClosedMessage('promise', 'broken'),
        'Söz tutulmadı olarak işaretlendi');
    expect(noteClosedMessage('promise', 'cancelled'), 'Söz geri çekildi');
    expect(noteClosedMessage('note', 'cancelled'), 'Not geri çekildi');
  });
}
