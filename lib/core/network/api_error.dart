import 'package:dio/dio.dart';

import '../../l10n/l10n.dart';

/// API hata zarfindan ({error:{message}}) okunabilir mesaj cikarir.
String apiErrorMessage(Object e) {
  final l = l10nCurrent;
  if (e is DioException) {
    final d = e.response?.data;
    if (e.response?.statusCode == 426) {
      return l.coreErrorUpgradeRequired;
    }
    if (d is Map && d['error'] is Map && d['error']['code'] == 'no_credits') {
      return l.coreErrorNoCredits;
    }
    final code = d is Map && d['error'] is Map ? d['error']['code'] : null;
    if (code == 'expired_lot') {
      return l.coreErrorExpiredLot(expiredLotNames(e) ?? '').trim();
    }
    if (code == 'warehouse_has_stock') {
      return l.coreErrorWarehouseHasStock;
    }
    if (code == 'sku_taken') {
      return l.coreErrorSkuTaken;
    }
    if (d is Map && d['error'] is Map && d['error']['message'] != null) {
      return d['error']['message'].toString();
    }
    if (e.type == DioExceptionType.connectionError ||
        e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.sendTimeout ||
        e.type == DioExceptionType.receiveTimeout) {
      return l.coreErrorConnection;
    }
    final status = e.response?.statusCode ?? 0;
    if (status >= 500) {
      return l.coreErrorServer;
    }
  }
  return l.coreErrorUnknown;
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

/// API 402 `no_credits`: teklif hakki bitti (formda "Hak paketi al" CTA'si).
bool isNoCreditsError(Object e) {
  if (e is! DioException) return false;
  final d = e.response?.data;
  return d is Map && d['error'] is Map && d['error']['code'] == 'no_credits';
}
