import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/orders/presentation/widgets/share_document_sheet.dart';

void main() {
  test('whatsappNumber TR yerel formatlari ulke koduyla tamamlar', () {
    expect(whatsappNumber('0532 123 45 67'), '905321234567');
    expect(whatsappNumber('532-123-4567'), '905321234567');
    expect(whatsappNumber('+90 (532) 123 45 67'), '905321234567');
    expect(whatsappNumber('0090 532 123 45 67'), '905321234567');
    expect(whatsappNumber('+49 151 2345678'), '491512345678');
  });
}
