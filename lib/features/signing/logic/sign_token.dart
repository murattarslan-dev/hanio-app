/// Herkese acik imza/aydinlatma rotalarindaki yol parametreleri API yoluna
/// dogrudan eklenir. Bicim denetimi olmadan `..%2F` gibi bir deger istegi
/// baska bir uc noktaya yonlendirebilirdi (path traversal). API token'i
/// 48 hex karakter uretir (RandomToken(24)) ve 32-128 uzunluk kabul eder.
final _tokenRe = RegExp(r'^[A-Za-z0-9_-]{32,128}$');
final _uuidRe = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$');

/// Imza linki token'i gecerli bicimde mi?
bool isValidSignToken(String token) => _tokenRe.hasMatch(token);

/// Sirket id'si (kvkk/:companyId) gecerli UUID mi?
bool isValidCompanyId(String id) => _uuidRe.hasMatch(id);
