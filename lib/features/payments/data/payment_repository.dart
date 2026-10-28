import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';

class PaymentRepository {
  final Dio _dio = sl<DioClient>().dio;

  Future<({List<Map<String, dynamic>> items, int total})> list(
      {String? customerId, int page = 1, int limit = 20}) async {
    final resp = await _dio.get('/payments', queryParameters: {
      'page': page,
      'limit': limit,
      if (customerId != null && customerId.isNotEmpty)
        'customer_id': customerId,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/payments/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> create(Map<String, dynamic> body) async {
    final resp = await _dio.post('/payments', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Musterinin acik (odenmemis) taksitleri.
  Future<List<Map<String, dynamic>>> openInstallments(String customerId) async {
    final resp = await _dio.get('/wallet/open-installments',
        queryParameters: {'customer_id': customerId});
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<Map<String, String>> partnerNames() async {
    final resp = await _dio.get('/customers', queryParameters: {'limit': 100});
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['id'] ?? '').toString(): (e['name'] ?? '').toString()
    };
  }

  // ---- kasalar ----
  Future<List<Map<String, dynamic>>> cashAccounts() async {
    final resp = await _dio.get('/cash-accounts');
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  Future<void> createCashAccount(Map<String, dynamic> body) async =>
      _dio.post('/cash-accounts', data: body);

  /// {account, summary: {total_in, total_out, commission_total, commission_count, transferred_out}}
  Future<Map<String, dynamic>> cashAccount(String id) async {
    final resp = await _dio.get('/cash-accounts/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> updateCashAccount(
      String id, Map<String, dynamic> body) async {
    final resp = await _dio.put('/cash-accounts/$id', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Hesap hareketleri (yeni -> eski). [type]: payment | transfer | commission.
  Future<({List<Map<String, dynamic>> items, int total})> accountTransactions(
      String id,
      {String? type,
      int page = 1,
      int limit = 20}) async {
    final resp =
        await _dio.get('/cash-accounts/$id/transactions', queryParameters: {
      'page': page,
      'limit': limit,
      if (type != null && type.isNotEmpty) 'type': type,
    });
    final data = (resp.data['data'] as List?) ?? const [];
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (
      items: data.map((e) => Map<String, dynamic>.from(e as Map)).toList(),
      total: total
    );
  }

  /// Vade takvimi: {items: [{kind, customer_name, received_at, due_date, amount,
  /// remaining, days_to_due, matured}], totals: {matured, upcoming}, maturity_days}
  Future<Map<String, dynamic>> accountMaturities(String id) async {
    final resp = await _dio.get('/cash-accounts/$id/maturities');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Hesaplar arasi aktarim. amount = kaynaktan cikan BRUT tutar; kesinti
  /// kaynak hesapta komisyon gideri olarak yazilir, hedefe net tutar girer.
  Future<Map<String, dynamic>> createTransfer(Map<String, dynamic> body) async {
    final resp = await _dio.post('/cash-accounts/transfers', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Aktarimi (net + komisyon hareketleriyle) geri alir.
  Future<void> deleteTransfer(String id) async =>
      _dio.delete('/cash-accounts/transfers/$id');

  // ---- cek/senet portfoyu ----

  /// Portfoy listesi. [endorsable]: yalniz tedarikciye verilebilenler
  /// (portfoyde + vadesi gelmemis). Vadesi en yakin once.
  Future<List<Map<String, dynamic>>> checks(
      {String? status, String? kind, bool endorsable = false}) async {
    final resp = await _dio.get('/checks', queryParameters: {
      if (status != null && status.isNotEmpty) 'status': status,
      if (kind != null && kind.isNotEmpty) 'kind': kind,
      if (endorsable) 'endorsable': '1',
    });
    final data = (resp.data['data'] as List?) ?? const [];
    return data.map((e) => Map<String, dynamic>.from(e as Map)).toList();
  }

  /// {check, attachments, payment?, endorsed_payment?}
  Future<Map<String, dynamic>> checkDetail(String id) async {
    final resp = await _dio.get('/checks/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Dosyayi yukler: {url, file_name, mime_type, size_bytes}.
  Future<Map<String, dynamic>> uploadFile(
      Uint8List bytes, String name, String mime) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes,
          filename: name, contentType: DioMediaType.parse(mime)),
      'folder': 'checks',
    });
    final resp = await _dio.post('/uploads', data: form);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> addCheckAttachment(
      String checkId, Map<String, dynamic> file) async {
    final resp = await _dio.post('/checks/$checkId/attachments', data: file);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> deleteCheckAttachment(
          String checkId, String attachmentId) async =>
      _dio.delete('/checks/$checkId/attachments/$attachmentId');

  /// Guncel kurlar: {'USD': 34.2, 'EUR': 37.1}
  Future<Map<String, double>> latestRates() async {
    final resp = await _dio.get('/exchange-rates/latest');
    final data = (resp.data['data'] as List?) ?? const [];
    return {
      for (final e in data)
        (e['currency'] ?? '').toString(): (e['rate'] as num?)?.toDouble() ?? 0,
    };
  }
}
