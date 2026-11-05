import 'dart:typed_data';

import 'package:hanio_app/features/payments/data/payment_repository.dart';
import 'package:hanio_app/features/payments/logic/card_terms.dart';
import 'package:hanio_app/features/payments/logic/payment_filter.dart';
import 'package:hanio_app/features/payments/logic/payment_rules.dart';

/// Testler icin bellek ici [PaymentRepository]. Cagrilari kaydeder;
/// [failOn] icindeki metotlar hata firlatir.
class MockPaymentRepository implements PaymentRepository {
  MockPaymentRepository({
    Map<String, String>? partners,
    List<Map<String, dynamic>>? accounts,
    List<Map<String, dynamic>>? checkList,
    Map<String, Map<String, dynamic>>? details,
  })  : partners = partners ?? {'c1': 'Yildiz Yapi', 's1': 'Ege Toptan'},
        accounts = accounts ??
            [
              {'id': 'k1', 'name': 'Merkez Kasa', 'type': 'cash'},
            ],
        checkList = checkList ?? [],
        details = details ?? {};

  Map<String, String> partners;
  List<Map<String, dynamic>> accounts;
  List<Map<String, dynamic>> checkList;
  Map<String, Map<String, dynamic>> details;

  final Set<String> failOn = {};
  final Map<String, List<Object?>> calls = {};
  final Map<String, int> _counts = {};
  int countOf(String m) => _counts[m] ?? 0;

  Future<T> _run<T>(String m, List<Object?> args, T Function() result) async {
    calls[m] = args;
    _counts[m] = countOf(m) + 1;
    if (failOn.contains(m)) throw Exception('mock hata');
    return result();
  }

  @override
  Future<List<Map<String, dynamic>>> searchPartners(
          {String q = '', String role = 'customer'}) =>
      _run('searchPartners', [q, role], () {
        return [
          for (final e in partners.entries)
            if (q.isEmpty || e.value.toLowerCase().contains(q.toLowerCase()))
              {'id': e.key, 'name': e.value}
        ];
      });

  @override
  Future<Map<String, dynamic>> partner(String id) =>
      _run('partner', [id], () => {'id': id, 'name': partners[id] ?? ''});

  /// Siparis on doldurma: id -> siparis.
  Map<String, Map<String, dynamic>> orders = {};

  @override
  Future<Map<String, dynamic>> order(String id) =>
      _run('order', [id], () => orders[id] ?? {'id': id});

  List<Map<String, dynamic>> users_ = [];

  @override
  Future<List<Map<String, dynamic>>> users() => _run('users', [], () => users_);

  @override
  Future<List<Map<String, dynamic>>> cashAccounts({bool mine = false}) =>
      _run('cashAccounts', [mine], () {
        if (!mine) return accounts;
        return accounts.where((a) => a['mine'] == true).toList();
      });

  // ---- tahsilat listesi / detay ----
  List<Map<String, dynamic>> payments = [];
  Map<String, dynamic> summaryData = {
    'totals': {'in': 0, 'out': 0, 'count': 0, 'unallocated': 0},
    'net': 0,
    'by_method': [],
    'by_account': [],
    'cancelled_count': 0,
  };

  @override
  Future<({List<Map<String, dynamic>> items, int total})> list(
          {PaymentFilter filter = const PaymentFilter(),
          String? customerId,
          int page = 1,
          int limit = 20}) =>
      _run('list', [filter, customerId, page],
          () => (items: payments, total: payments.length));

  @override
  Future<Map<String, dynamic>> summary(
          {PaymentFilter filter = const PaymentFilter()}) =>
      _run('summary', [filter], () => summaryData);

  @override
  Future<Map<String, dynamic>> detail(String id) =>
      _run('detail', [id], () => details[id] ?? {'id': id});

  Map<String, dynamic> vatData = {
    'from': '2026-10',
    'opening_carry': 0,
    'periods': [],
    'totals': {'payable': 0, 'paid': 0, 'remaining': 0},
  };

  @override
  Future<Map<String, dynamic>> vat() => _run('vat', [], () => vatData);

  @override
  Future<Map<String, dynamic>> saveVatSettings(
          {String? from, double? openingCarry}) =>
      _run('saveVatSettings', [from, openingCarry], () => vatData);

  @override
  Future<Map<String, dynamic>> confirm(String id, Map<String, dynamic> body) =>
      _run('confirm', [id, body],
          () => {...?details[id], 'status': 'cleared', 'code': 'ODM-0009'});

  @override
  Future<Map<String, dynamic>> cancel(String id, {String? reason}) => _run(
      'cancel',
      [id, reason],
      () => {...?details[id], 'status': 'cancelled', 'can_cancel': false});

  @override
  Future<Map<String, dynamic>> allocate(String id,
          {bool auto = false, List<Map<String, dynamic>>? allocations}) =>
      _run(
          'allocate',
          [id, auto, allocations],
          () => {
                ...?details[id],
                'unallocated_amount': 0,
                'can_allocate': false
              });

  @override
  Future<Map<String, dynamic>> releaseAllocation(
          String id, String allocationId) =>
      _run('releaseAllocation', [id, allocationId], () => details[id] ?? {});

  @override
  Future<String> receiptUrl(String id) =>
      _run('receiptUrl', [id], () => 'https://api.test/receipt/$id');

  @override
  Future<Map<String, dynamic>> checkAction(String id, String action,
          {String? accountId, DateTime? date, String? note}) =>
      _run(
          'checkAction',
          [id, action, accountId, note],
          () =>
              details[id] ??
              {
                'check': {'id': id}
              });

  // ---- POS taksit tablosu ----
  Map<String, List<PosRate>> pos = {};

  @override
  Future<List<PosRate>> posRates(String accountId) =>
      _run('posRates', [accountId], () => pos[accountId] ?? const <PosRate>[]);

  @override
  Future<List<PosRate>> savePosRates(String accountId, List<PosRate> rows) =>
      _run('savePosRates', [accountId, rows], () => pos[accountId] = rows);

  // ---- tahsilat takibi ----
  List<Map<String, dynamic>> collectionItems = [];
  Map<String, dynamic> collectionTotals = {};
  Map<String, List<Map<String, dynamic>>> notes = {};

  @override
  Future<({List<Map<String, dynamic>> items, Map<String, dynamic> totals})>
      collections({String? bucket, String? q, bool mine = false}) => _run(
          'collections',
          [bucket, q, mine],
          () => (items: collectionItems, totals: collectionTotals));

  @override
  Future<List<Map<String, dynamic>>> collectionNotes(String customerId) =>
      _run('collectionNotes', [customerId], () => notes[customerId] ?? []);

  @override
  Future<void> createCollectionNote(Map<String, dynamic> body) =>
      _run('createCollectionNote', [body], () {});

  @override
  Future<void> updateCollectionNote(String id, String status) =>
      _run('updateCollectionNote', [id, status], () {});

  @override
  Future<Map<String, double>> latestRates() =>
      _run('latestRates', [], () => {'USD': 40, 'EUR': 50});

  /// customerId -> acik taksitler.
  Map<String, List<Map<String, dynamic>>> installments = {};

  @override
  Future<List<Map<String, dynamic>>> openInstallments(String customerId,
          {String? direction, String? orderId}) =>
      _run('openInstallments', [customerId, direction, orderId],
          () => installments[customerId] ?? <Map<String, dynamic>>[]);

  /// Son create cagrisinin Idempotency-Key'i.
  String? lastIdempotencyKey;

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body,
          {String? idempotencyKey}) =>
      _run('create', [body], () {
        lastIdempotencyKey = idempotencyKey;
        return {'id': 'p-new', ...body};
      });

  @override
  Future<List<Map<String, dynamic>>> checks(
          {String? status, String? kind, bool endorsable = false}) =>
      _run('checks', [status, kind, endorsable], () {
        return checkList.where((c) {
          if (status != null &&
              status.isNotEmpty &&
              !status.split(',').contains(c['status'])) {
            return false;
          }
          if (kind != null && kind.isNotEmpty && c['kind'] != kind) {
            return false;
          }
          if (endorsable && c['can_endorse'] != true) return false;
          return true;
        }).toList();
      });

  @override
  Future<Map<String, dynamic>> checkDetail(String id) => _run(
      'checkDetail',
      [id],
      () =>
          details[id] ?? {'check': checkList.firstWhere((c) => c['id'] == id)});

  @override
  Future<Map<String, dynamic>> uploadFile(
          Uint8List bytes, String name, String mime,
          {String folder = 'checks'}) =>
      _run(
          'uploadFile',
          [name, mime, folder],
          () => {
                'url': 'https://cdn/$name',
                'file_name': name,
                'mime_type': mime,
                'size_bytes': bytes.length
              });

  @override
  Future<Map<String, dynamic>> uploadInvoice(
          Uint8List bytes, String name, String mime) =>
      uploadFile(bytes, name, mime, folder: 'invoices');

  @override
  Future<Map<String, dynamic>> addPaymentAttachment(
          String paymentId, Map<String, dynamic> file) =>
      _run('addPaymentAttachment', [paymentId, file],
          () => {'id': 'pa-${countOf('addPaymentAttachment')}', ...file});

  @override
  Future<void> deletePaymentAttachment(String paymentId, String attachmentId) =>
      _run('deletePaymentAttachment', [paymentId, attachmentId], () {});

  List<String> categories = [];

  /// Kategori -> kayit sayisi (yoksa 1).
  Map<String, int> categoryCounts = {};
  @override
  Future<List<CategoryCount>> paymentCategoryCounts(
          {required String direction}) =>
      _run(
          'paymentCategoryCounts',
          [direction],
          () => [
                for (final c in categories)
                  (category: c, count: categoryCounts[c] ?? 1)
              ]);

  @override
  Future<List<String>> paymentCategories({required String direction}) =>
      _run('paymentCategories', [direction], () => categories);

  Map<String, dynamic> taxEstimateData = {
    'year': 2026,
    'rate': 25,
    'quarters': [],
    'totals': {'income': 0, 'cost': 0, 'profit': 0, 'tax': 0},
    'estimate': true,
  };
  @override
  Future<Map<String, dynamic>> taxEstimate({int? year}) =>
      _run('taxEstimate', [year], () => taxEstimateData);

  @override
  Future<Map<String, dynamic>> saveTaxEstimateRate(double rate) =>
      _run('saveTaxEstimateRate', [rate], () => taxEstimateData);

  List<Map<String, dynamic>> forecastItems = [];
  @override
  Future<List<Map<String, dynamic>>> forecast(
          {int days = 60, String? direction}) =>
      _run(
          'forecast',
          [days, direction],
          () => [
                for (final f in forecastItems)
                  if (direction == null || f['direction'] == direction) f
              ]);

  @override
  Future<void> dismissForecast(String key) =>
      _run('dismissForecast', [key], () {
        forecastItems.removeWhere((f) => f['key'] == key);
      });

  @override
  Future<void> restoreForecast(String key) =>
      _run('restoreForecast', [key], () {});

  @override
  Future<int> renameCategory(
          {required String from, required String to, String? direction}) =>
      _run('renameCategory', [from, to, direction], () {
        final i = categories.indexOf(from);
        if (i >= 0) {
          categories.removeAt(i);
          if (!categories.contains(to)) categories.insert(i, to);
        }
        return 1;
      });

  @override
  Future<void> discardUpload(String url) => _run('discardUpload', [url], () {});

  @override
  Future<Map<String, dynamic>> addCheckAttachment(
          String checkId, Map<String, dynamic> file) =>
      _run('addCheckAttachment', [checkId, file],
          () => {'id': 'a-${countOf('addCheckAttachment')}', ...file});

  @override
  Future<void> deleteCheckAttachment(String checkId, String attachmentId) =>
      _run('deleteCheckAttachment', [checkId, attachmentId], () {});

  // ---- hesap detayi / aktarim ----
  Map<String, dynamic> accountHead = {
    'account': {
      'id': 'cc',
      'name': 'POS',
      'type': 'credit_card',
      'balance': 1000,
      'commission_rate': 5,
      'currency': 'TRY'
    },
    'summary': {
      'total_in': 1000,
      'commission_total': 0,
      'commission_count': 0,
      'transferred_out': 0
    },
  };
  List<Map<String, dynamic>> accountTx = [];
  Map<String, dynamic> maturities = {
    'items': [],
    'totals': {'matured': 0, 'upcoming': 0}
  };

  @override
  Future<Map<String, dynamic>> accountMaturities(String id) =>
      _run('accountMaturities', [id], () => maturities);

  @override
  Future<Map<String, dynamic>> cashAccount(String id) =>
      _run('cashAccount', [id], () => accountHead);

  @override
  Future<({List<Map<String, dynamic>> items, int total})> accountTransactions(
          String id,
          {String? type,
          int page = 1,
          int limit = 20}) =>
      _run('accountTransactions', [id, type, page], () {
        final items = accountTx
            .where((t) => type == null || type.isEmpty || t['ref_type'] == type)
            .toList();
        return (items: items, total: items.length);
      });

  @override
  Future<Map<String, dynamic>> updateCashAccount(
          String id, Map<String, dynamic> body) =>
      _run('updateCashAccount', [id, body],
          () => {...accountHead['account'] as Map<String, dynamic>, ...body});

  @override
  Future<Map<String, dynamic>> createTransfer(Map<String, dynamic> body) =>
      _run('createTransfer', [body], () => {'id': 't-new', ...body});

  @override
  Future<void> deleteTransfer(String id) => _run('deleteTransfer', [id], () {});

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnimplementedError('mock: ${invocation.memberName}');
}

/// Portfoy satiri ornegi.
Map<String, dynamic> sampleNote(
  String id, {
  String kind = 'promissory_note',
  String status = 'in_portfolio',
  num amount = 1000,
  int days = 30,
  String? no,
  String currency = 'TRY',
  int files = 0,
}) =>
    {
      'id': id,
      'kind': kind,
      'status': status,
      'check_no': no ?? 'S-$id',
      'amount': amount,
      'currency': currency,
      'due_date': '2026-11-11T00:00:00Z',
      'days_to_due': days,
      'can_endorse': status == 'in_portfolio' && days > 0,
      'customer_name': 'Yildiz Yapi',
      'drawer_name': 'Yildiz Yapi',
      'attachment_count': files,
    };
