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
    if (d is Map && d['error'] is Map && d['error']['message'] != null) {
      return d['error']['message'].toString();
    }
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return 'Baglanti kurulamadi. Tekrar dene.';
    }
  }
  return 'Bir seyler ters gitti. Tekrar dene.';
}
