import 'dart:typed_data';

import 'package:dio/dio.dart';

import '../../../core/config/env.dart';
import '../../../core/di/locator.dart';
import '../../../core/network/dio_client.dart';
import '../logic/card_terms.dart';
import '../logic/payment_filter.dart';
import '../logic/payment_rules.dart';

List<Map<String, dynamic>> _maps(dynamic data) => ((data as List?) ?? const [])
    .map((e) => Map<String, dynamic>.from(e as Map))
    .toList();

class PaymentRepository {
  final Dio _dio = sl<DioClient>().dio;

  /// Liste: satirda code, customer_name, account_name, user_name,
  /// unallocated_amount. Filtreler [PaymentFilter]'dan.
  Future<({List<Map<String, dynamic>> items, int total})> list(
      {PaymentFilter filter = const PaymentFilter(),
      String? customerId,
      int page = 1,
      int limit = 20}) async {
    final resp = await _dio.get('/payments', queryParameters: {
      'page': page,
      'limit': limit,
      ...filter.query(),
      if (customerId != null && customerId.isNotEmpty)
        'customer_id': customerId,
    });
    final data = _maps(resp.data['data']);
    final total = (resp.data['meta']?['total'] as num?)?.toInt() ?? data.length;
    return (items: data, total: total);
  }

  /// Gun sonu / donem ozeti: {totals:{in,out,count,unallocated}, net,
  /// by_method:[{direction,method,count,amount}], by_account, cancelled_count}.
  Future<Map<String, dynamic>> summary(
      {PaymentFilter filter = const PaymentFilter()}) async {
    final resp =
        await _dio.get('/payments/summary', queryParameters: filter.query());
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Detay: allocations (order_code, seq, due_date, amount, payment_amount),
  /// checks, unallocated_amount, can_cancel, cancel_block, can_allocate.
  Future<Map<String, dynamic>> detail(String id) async {
    final resp = await _dio.get('/payments/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// [idempotencyKey]: ayni formun tekrar gonderimi (cift dokunma, zayif
  /// baglanti) ikinci kayit acmaz; API ilk kaydi doner.
  Future<Map<String, dynamic>> create(Map<String, dynamic> body,
      {String? idempotencyKey}) async {
    final resp = await _dio.post('/payments',
        data: body,
        options: Options(headers: {
          if (idempotencyKey != null) 'Idempotency-Key': idempotencyKey,
        }));
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Ters kayitla iptal (owner ya da kaydi giren).
  /// Otomatik KDV: takip baslangici, devreden ve aylik donemler (owner).
  Future<Map<String, dynamic>> vat() async {
    final resp = await _dio.get('/payments/vat');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// KDV takip baslangici ("2026-09") ve o ayin devreden KDV'si.
  Future<Map<String, dynamic>> saveVatSettings(
      {String? from, double? openingCarry}) async {
    final resp = await _dio.put('/payments/vat/settings', data: {
      if (from != null) 'from': from,
      if (openingCarry != null) 'opening_carry': openingCarry,
    });
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Taslak odemeyi (otomatik KDV) odendi olarak onaylar.
  Future<Map<String, dynamic>> confirm(
      String id, Map<String, dynamic> body) async {
    final resp = await _dio.post('/payments/$id/confirm', data: body);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> cancel(String id, {String? reason}) async {
    final resp = await _dio.post('/payments/$id/cancel',
        data: {if (reason != null && reason.isNotEmpty) 'reason': reason});
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Acikta kalan tutari taksitlere bagla: [auto] = FIFO, ya da secilenler
  /// (tutar taksit para biriminde).
  Future<Map<String, dynamic>> allocate(String id,
      {bool auto = false, List<Map<String, dynamic>>? allocations}) async {
    final resp = await _dio.post('/payments/$id/allocations', data: {
      if (auto) 'auto': true,
      if (allocations != null) 'allocations': allocations,
    });
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> releaseAllocation(
      String id, String allocationId) async {
    final resp = await _dio.delete('/payments/$id/allocations/$allocationId');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Yazdirilabilir makbuzun tam adresi (10 dakika gecerli).
  Future<String> receiptUrl(String id) async {
    final resp = await _dio.post('/payments/$id/receipt-link');
    final path = (resp.data['data']?['path'] ?? '').toString();
    final api = Uri.parse(Env.baseUrl);
    return api
        .replace(
            path: path.split('?').first,
            query: path.contains('?') ? path.split('?').last : null)
        .toString();
  }

  /// Carinin acik (odenmemis) taksitleri. [direction]: in (tahsilat -> satis
  /// taksitleri) | out (odeme -> alis taksitleri). [orderId]: yalniz o siparis.
  Future<List<Map<String, dynamic>>> openInstallments(String customerId,
      {String? direction, String? orderId}) async {
    final resp = await _dio.get('/wallet/open-installments', queryParameters: {
      'customer_id': customerId,
      if (direction != null) 'direction': direction,
      if (orderId != null) 'order_id': orderId,
    });
    return _maps(resp.data['data']);
  }

  /// Aramali partner secici icin (sunucuda arar). role: customer | supplier.
  Future<List<Map<String, dynamic>>> searchPartners(
      {String q = '', String role = 'customer'}) async {
    final resp = await _dio.get('/customers', queryParameters: {
      'limit': 50,
      'active': true,
      'role': role,
      if (q.trim().isNotEmpty) 'q': q.trim(),
    });
    return _maps(resp.data['data']);
  }

  /// Tek partner (on secili partnerin adi icin).
  Future<Map<String, dynamic>> partner(String id) async {
    final resp = await _dio.get('/customers/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Siparis ozeti (on doldurma: musteri + yon).
  Future<Map<String, dynamic>> order(String id) async {
    final resp = await _dio.get('/orders/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Sirket kullanicilari (temsilci kasasi sahibi / filtre).
  Future<List<Map<String, dynamic>>> users() async {
    final resp = await _dio.get('/companies/users');
    return _maps(resp.data['data']);
  }

  // ---- kasalar ----
  /// [mine]: yalniz kullanicinin kendi (temsilci) kasalari. Satirda owner_name.
  Future<List<Map<String, dynamic>>> cashAccounts({bool mine = false}) async {
    final resp = await _dio
        .get('/cash-accounts', queryParameters: {if (mine) 'mine': '1'});
    return _maps(resp.data['data']);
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

  /// POS (kredi karti) hesabinin taksit tablosu.
  Future<List<PosRate>> posRates(String accountId) async {
    final resp = await _dio.get('/cash-accounts/$accountId/pos-rates');
    return [for (final e in _maps(resp.data['data'])) PosRate.fromJson(e)];
  }

  /// Tabloyu tumuyle degistirir (gecmis tahsilatlar etkilenmez).
  Future<List<PosRate>> savePosRates(
      String accountId, List<PosRate> rows) async {
    final resp = await _dio.put('/cash-accounts/$accountId/pos-rates', data: {
      'rates': [for (final r in rows) r.toJson()]
    });
    return [for (final e in _maps(resp.data['data'])) PosRate.fromJson(e)];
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

  /// Portfoy listesi. [status]: tek ya da virgulle birden fazla.
  /// [endorsable]: yalniz tedarikciye verilebilenler (portfoyde + vadesi
  /// gelmemis). Vadesi en yakin once.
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

  /// {check, attachments, events, actions, payment?, endorsed_payment?}
  Future<Map<String, dynamic>> checkDetail(String id) async {
    final resp = await _dio.get('/checks/$id');
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Yasam dongusu: deposit | collect | bounce | return. Doner: guncel detay.
  Future<Map<String, dynamic>> checkAction(String id, String action,
      {String? accountId, DateTime? date, String? note}) async {
    final resp = await _dio.post('/checks/$id/$action', data: {
      if (accountId != null) 'account_id': accountId,
      if (date != null) 'date': date.toIso8601String().split('T').first,
      if (note != null && note.trim().isNotEmpty) 'note': note.trim(),
    });
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  // ---- tahsilat takibi ----

  /// Carilerin acik alacaklari. Doner: (items, totals). [bucket]: overdue |
  /// today | week | 0_30 | 31_60 | 60_plus | promise | late_promise.
  Future<({List<Map<String, dynamic>> items, Map<String, dynamic> totals})>
      collections({String? bucket, String? q, bool mine = false}) async {
    final resp = await _dio.get('/collections', queryParameters: {
      if (bucket != null && bucket.isNotEmpty) 'bucket': bucket,
      if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
      if (mine) 'mine': '1',
    });
    return (
      items: _maps(resp.data['data']),
      totals: Map<String, dynamic>.from(
          (resp.data['meta']?['totals'] as Map?) ?? const {}),
    );
  }

  Future<List<Map<String, dynamic>>> collectionNotes(String customerId) async {
    final resp = await _dio.get('/collections/customers/$customerId/notes');
    return _maps(resp.data['data']);
  }

  /// Takip notu (kind=note) ya da odeme sozu (kind=promise).
  Future<void> createCollectionNote(Map<String, dynamic> body) async =>
      _dio.post('/collections/notes', data: body);

  /// Acik kaydi kapat: kept | broken | cancelled.
  Future<void> updateCollectionNote(String id, String status) async =>
      _dio.patch('/collections/notes/$id', data: {'status': status});

  /// Dosyayi yukler: {url, file_name, mime_type, size_bytes}. [folder]: ozel
  /// klasor (checks = cek/senet, invoices = tahsilat/odeme faturasi).
  Future<Map<String, dynamic>> uploadFile(
      Uint8List bytes, String name, String mime,
      {String folder = 'checks'}) async {
    final form = FormData.fromMap({
      'file': MultipartFile.fromBytes(bytes,
          filename: name, contentType: DioMediaType.parse(mime)),
      'folder': folder,
    });
    final resp = await _dio.post('/uploads', data: form);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Fatura/belge yukle (ozel invoices klasoru).
  Future<Map<String, dynamic>> uploadInvoice(
          Uint8List bytes, String name, String mime) =>
      uploadFile(bytes, name, mime, folder: 'invoices');

  Future<Map<String, dynamic>> addPaymentAttachment(
      String paymentId, Map<String, dynamic> file) async {
    final resp =
        await _dio.post('/payments/$paymentId/attachments', data: file);
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<void> deletePaymentAttachment(
          String paymentId, String attachmentId) async =>
      _dio.delete('/payments/$paymentId/attachments/$attachmentId');

  /// Formdaki kategori onerileri (kullanilanlar, cok kullanilan once).
  Future<List<String>> paymentCategories({required String direction}) async {
    final resp = await _dio
        .get('/payments/categories', queryParameters: {'direction': direction});
    return [for (final c in (resp.data['data'] as List?) ?? const []) '$c'];
  }

  /// Kategoriler kayit sayisiyla (cok kullanilan once); kategori yonetimi
  /// birlestirme onayinda etkilenecek kayit sayisini gosterir.
  Future<List<CategoryCount>> paymentCategoryCounts(
      {required String direction}) async {
    final resp = await _dio.get('/payments/categories',
        queryParameters: {'direction': direction, 'with_counts': 1});
    return [
      for (final r in (resp.data['data'] as List?) ?? const [])
        if (r is Map)
          (
            category: '${r['category'] ?? ''}',
            count: (r['count'] as num?)?.toInt() ?? 0
          )
    ];
  }

  /// Ceyreklik tahmini kar/vergi (owner; tahmindir).
  Future<Map<String, dynamic>> taxEstimate({int? year}) async {
    final resp = await _dio.get('/payments/tax-estimate',
        queryParameters: {if (year != null) 'year': year});
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  Future<Map<String, dynamic>> saveTaxEstimateRate(double rate) async {
    final resp =
        await _dio.put('/payments/tax-estimate/settings', data: {'rate': rate});
    return Map<String, dynamic>.from(resp.data['data'] as Map);
  }

  /// Duzenli odeme/tahsilat tahmini (kayit degil; toplama katilmaz).
  Future<List<Map<String, dynamic>>> forecast(
      {int days = 60, String? direction}) async {
    final resp = await _dio.get('/payments/forecast', queryParameters: {
      'days': days,
      if (direction != null) 'direction': direction,
    });
    return _maps((resp.data['data'] as Map?)?['items']);
  }

  /// Tahmin kalibini "duzenli degil" diye gizler / geri acar (key: item.key).
  Future<void> dismissForecast(String key) async =>
      _dio.post('/payments/forecast/dismiss', data: {'key': key});
  Future<void> restoreForecast(String key) async =>
      _dio.post('/payments/forecast/restore', data: {'key': key});

  /// Kategoriyi yeniden adlandirir / var olanla birlestirir (owner). Guncellenen
  /// kayit sayisi.
  Future<int> renameCategory(
      {required String from, required String to, String? direction}) async {
    final resp = await _dio.post('/payments/categories/rename', data: {
      'from': from,
      'to': to,
      if (direction != null) 'direction': direction,
    });
    return ((resp.data['data'] as Map?)?['updated'] as num?)?.toInt() ?? 0;
  }

  /// Kayda baglanmadan birakilan fatura yuklemesini siler (form vazgecilince).
  Future<void> discardUpload(String url) async =>
      _dio.delete('/uploads', data: {'url': url});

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
