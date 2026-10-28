import 'dart:typed_data';

import 'package:hanio_app/features/payments/data/payment_repository.dart';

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
  Future<Map<String, String>> partnerNames() =>
      _run('partnerNames', [], () => partners);

  @override
  Future<List<Map<String, dynamic>>> cashAccounts() =>
      _run('cashAccounts', [], () => accounts);

  @override
  Future<Map<String, double>> latestRates() =>
      _run('latestRates', [], () => {'USD': 40, 'EUR': 50});

  @override
  Future<List<Map<String, dynamic>>> openInstallments(String customerId) =>
      _run('openInstallments', [customerId], () => <Map<String, dynamic>>[]);

  @override
  Future<Map<String, dynamic>> create(Map<String, dynamic> body) =>
      _run('create', [body], () => {'id': 'p-new', ...body});

  @override
  Future<List<Map<String, dynamic>>> checks(
          {String? status, String? kind, bool endorsable = false}) =>
      _run('checks', [status, kind, endorsable], () {
        return checkList.where((c) {
          if (status != null && status.isNotEmpty && c['status'] != status) {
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
          Uint8List bytes, String name, String mime) =>
      _run(
          'uploadFile',
          [name, mime],
          () => {
                'url': 'https://cdn/$name',
                'file_name': name,
                'mime_type': mime,
                'size_bytes': bytes.length
              });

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
