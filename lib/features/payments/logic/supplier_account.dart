// Tedarikciye bagli hesap (API wallet/supplier_account_logic.go ile ayni
// kurallar; kesin denetim API'de). Hesap kartina tedarikci baglanir; musteri
// bu hesaba odeyince ayni islemde tedarikciye odeme (ODM) yazilir, hesap
// bakiyesi 0 kalir. Iki kayit linked_payment_id ile birbirini gosterir.

bool isSupplierLinked(Map<String, dynamic>? a) =>
    a != null && (a['supplier_id'] ?? '').toString().isNotEmpty;

String supplierNameOf(Map<String, dynamic> a) =>
    (a['supplier_name'] ?? '').toString();

/// Hesaba tedarikci baglanabilir mi: temsilci kasasi olmayan banka hesabi ya da
/// POS (tedarikcinin kart cihazi). Hareketi olan hesabi API reddeder.
bool canLinkSupplier(Map<String, dynamic> a) =>
    (a['type'] == 'bank' || a['type'] == 'credit_card') &&
    (a['owner_user_id'] ?? '').toString().isEmpty;

/// Odeme formunun hesap secicisinde gosterilir mi. Bagli hesap yalniz
/// cariden (musteri) havale/EFT, nakit ya da kart tahsilatinda secilir.
bool accountSelectable(Map<String, dynamic> a,
    {required String direction,
    required bool partner,
    required String method}) {
  if (a['type'] == 'check_portfolio') return false;
  if (!isSupplierLinked(a)) return true;
  return direction == 'in' &&
      partner &&
      (method == 'eft' || method == 'cash' || method == 'credit_card');
}

/// Diger hesap secicileri (aktarim, cek tahsili, KDV ve iade odemesi):
/// bagli hesap bu islemlerde kullanilamaz.
List<Map<String, dynamic>> withoutSupplierLinked(
        List<Map<String, dynamic>> accounts) =>
    [
      for (final a in accounts)
        if (!isSupplierLinked(a)) a
    ];

/// Bagli karsi kaydin kisa metni: "ODM-0001 · Medikal Tedarik".
String? linkedPaymentText(Map<String, dynamic> pay) {
  final code = (pay['linked_code'] ?? '').toString();
  if (code.isEmpty) return null;
  final name = (pay['linked_partner_name'] ?? '').toString();
  return name.isEmpty ? code : '$code · $name';
}
