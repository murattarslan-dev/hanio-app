import 'package:dio/dio.dart';

/// API hata zarfindan ({error:{message}}) okunabilir mesaj cikarir.
String apiErrorMessage(Object e) {
  if (e is DioException) {
    final d = e.response?.data;
    if (e.response?.statusCode == 426) {
      return 'Uygulamanın yeni bir sürümü var. Devam etmek için güncelleyin.';
    }
    if (d is Map && d['error'] is Map && d['error']['code'] == 'no_credits') {
      return 'Teklif hakkınız bitti. Yeni teklif oluşturmak için hak paketi alın.';
    }
    final code = d is Map && d['error'] is Map ? d['error']['code'] : null;
    if (code == 'expired_lot') {
      return 'Son kullanma tarihi geçmiş parti: ${expiredLotNames(e) ?? ''}'
          .trim();
    }
    if (code == 'warehouse_has_stock') {
      return 'Depoda stok var. Önce başka depoya transfer edin ya da sayımla sıfırlayın.';
    }
    if (code == 'sku_taken') {
      return 'Bu stok kodu başka bir üründe kullanılıyor.';
    }
    if (d is Map && d['error'] is Map && d['error']['message'] != null) {
      return d['error']['message'].toString();
    }
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Bağlantı kurulamadı. İnternetini kontrol edip tekrar dene.';
    }
    final status = e.response?.statusCode ?? 0;
    if (status >= 500) {
      return 'Sunucuya şu an ulaşılamıyor. Biraz sonra tekrar dene.';
    }
  }
  return 'Bir şeyler ters gitti. Tekrar dene.';
}

/// API `400 expired_lot` hatasi mi (SKT'si gecmis parti onaysiz cikamaz).
bool isExpiredLotError(Object e) =>
    e is DioException &&
    e.response?.data is Map &&
    (e.response!.data as Map)['error'] is Map &&
    (e.response!.data as Map)['error']['code'] == 'expired_lot';

/// expired_lot hatasindaki lot/seri listesi ("SKT'si gecmis: A, B" -> "A, B").
String? expiredLotNames(Object e) {
  if (!isExpiredLotError(e)) return null;
  final msg =
      '${((e as DioException).response!.data as Map)['error']['message'] ?? ''}';
  final i = msg.indexOf(':');
  return i < 0 ? msg : msg.substring(i + 1).trim();
}
