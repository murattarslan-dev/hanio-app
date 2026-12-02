import 'package:flutter_test/flutter_test.dart';
import 'package:hanio_app/features/payments/logic/supplier_account.dart';

void main() {
  final linked = <String, dynamic>{
    'id': 'a1',
    'type': 'bank',
    'supplier_id': 's1',
    'supplier_name': 'Medikal Tedarik'
  };
  final bank = <String, dynamic>{'id': 'a2', 'type': 'bank'};

  test('bagli hesap yalniz cariden EFT/nakit tahsilatinda secilir', () {
    expect(
        accountSelectable(linked,
            direction: 'in', partner: true, method: 'eft'),
        isTrue);
    expect(
        accountSelectable(linked,
            direction: 'in', partner: true, method: 'cash'),
        isTrue);
    expect(
        accountSelectable(linked,
            direction: 'out', partner: true, method: 'eft'),
        isFalse);
    expect(
        accountSelectable(linked,
            direction: 'in', partner: false, method: 'eft'),
        isFalse);
    expect(
        accountSelectable(linked,
            direction: 'in', partner: true, method: 'credit_card'),
        isTrue);
    expect(
        accountSelectable(linked,
            direction: 'in', partner: true, method: 'check'),
        isFalse);
    expect(
        accountSelectable(bank,
            direction: 'out', partner: false, method: 'eft'),
        isTrue);
    expect(
        accountSelectable({'type': 'check_portfolio'},
            direction: 'in', partner: true, method: 'eft'),
        isFalse);
  });

  test('diger secicilerden bagli hesap cikar', () {
    expect(withoutSupplierLinked([linked, bank]).map((a) => a['id']), ['a2']);
  });

  test('yalniz temsilcisiz banka hesabi baglanabilir', () {
    expect(canLinkSupplier(bank), isTrue);
    expect(canLinkSupplier({'type': 'credit_card'}), isTrue);
    expect(canLinkSupplier({'type': 'cash'}), isFalse);
    expect(canLinkSupplier({'type': 'bank', 'owner_user_id': 'u1'}), isFalse);
  });

  test('bagli kayit metni', () {
    expect(
        linkedPaymentText(
            {'linked_code': 'ODM-0001', 'linked_partner_name': 'Medikal'}),
        'ODM-0001 · Medikal');
    expect(linkedPaymentText({'linked_code': 'THS-0002'}), 'THS-0002');
    expect(linkedPaymentText({}), isNull);
  });
}
