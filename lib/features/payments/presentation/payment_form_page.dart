import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/category_field.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/partner_picker.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../../auth/data/models/user.dart';
import '../../auth/logic/auth_cubit.dart';
import '../logic/card_terms.dart';
import '../logic/expense_math.dart';
import '../logic/payment_filter.dart';
import '../logic/payment_rules.dart' show newIdempotencyKey;
import '../logic/transfer_math.dart' show rateText;
import '../payments_module.dart';
import 'payments_list_page.dart' show paymentMethodLabels;
import '../logic/checks_cubit.dart' show checkDate, dueText;
import 'cash_accounts_page.dart' show showNewCashAccountDialog;
import 'widgets/check_attachments.dart';

class PaymentFormPage extends StatefulWidget {
  /// [endorseCheckId]: portfoydeki bu cek/senedi tedarikciye vermek icin
  /// form "Odeme" + ilgili yontem + senet secili acilir.
  const PaymentFormPage(
      {super.key,
      this.endorseCheckId,
      this.customerId,
      this.orderId,
      this.direction,
      this.kind,
      this.taxType,
      this.period,
      this.amount,
      this.category,
      this.vatRate,
      this.withholdingRate,
      this.repository,
      this.currentUser});
  final String? endorseCheckId;

  /// On secili cari / siparis (siparis detayi, partner detayi, takip).
  final String? customerId;
  final String? orderId;

  /// in | out (verilmezse tahsilat).
  final String? direction;

  /// On secili kayit turu (bkz. inKinds / outKinds), vergi turu, donem
  /// ("2026-10") ve tutar: KPI ekranindaki "Ode" vergi/SGK odemesini dolu acar.
  final String? kind;
  final String? taxType;
  final String? period;
  final double? amount;

  /// On dolu gider/gelir kategorisi (duzenli odeme tahmininden).
  final String? category;

  /// Tahminden acilan giderde son kaydin KDV / stopaj orani (%): tutar KDV
  /// haric tabana bunlarla cevrilir.
  final double? vatRate;
  final double? withholdingRate;

  /// Oturumdaki kullanici (testte verilir; yoksa AuthCubit'ten). Maas ve
  /// vergi/SGK turu yalniz sirket sahibine acilir (API de denetler).
  final User? currentUser;

  /// Verilmezse API'ye giden [PaymentRepository] (testte mock).
  final PaymentRepository? repository;

  @override
  State<PaymentFormPage> createState() => _PaymentFormPageState();
}

class _Alloc {
  final Map<String, dynamic> inst;
  final TextEditingController amountC = TextEditingController();
  _Alloc(this.inst);
  double get remaining =>
      (inst['remaining'] is num) ? (inst['remaining'] as num).toDouble() : 0;

  /// Taksitin (siparisin) para birimi; dagitim tutari bu birimdedir.
  String get currency => (inst['currency'] ?? 'TRY').toString();
  double get amount => double.tryParse(unformatInput(amountC.text)) ?? 0;
  void dispose() => amountC.dispose();
}

class _PaymentFormPageState extends State<PaymentFormPage> {
  late final PaymentRepository _repo = widget.repository ?? PaymentRepository();

  List<Map<String, dynamic>> _accounts = const [];
  bool _loading = true;

  /// Ayni formun tekrar gonderimi ikinci kayit acmasin (API Idempotency-Key).
  final String _idemKey = newIdempotencyKey();

  /// Secilen tutarlardan arta kalani en eski vadeli taksitlere bagla (API).
  bool _autoAllocate = true;

  String? _customerId;
  String? _customerName;
  String _direction = 'in'; // in (tahsilat) | out (odeme)
  final _amountC = TextEditingController();
  String _method = 'cash';
  String _currency = 'TRY';
  final _fxC = TextEditingController();
  Map<String, double> _rates = const {};
  String? _accountId;

  /// Kartla tahsilatta POS hesabinin taksit tablosu ve secilen taksit.
  List<PosRate> _posRates = const [];
  String? _posRatesFor;
  int _installments = 1;
  DateTime _receivedAt = DateTime.now();
  final _refC = TextEditingController();
  final _noteC = TextEditingController();
  List<_Alloc> _allocs = [];
  bool _loadingInst = false;

  // cek/senet alanlari (tahsilat)
  final _checkNoC = TextEditingController();
  final _bankC = TextEditingController();
  final _drawerC = TextEditingController();
  final _guarantorC = TextEditingController();
  DateTime? _checkDue;
  final List<Map<String, dynamic>> _files = []; // yuklenen foto/PDF

  /// Fatura / belge (her kayitta istege bagli; ozel invoices klasoru).
  final List<Map<String, dynamic>> _invoiceFiles = [];

  /// Kayit tamamlandi mi (degilse yuklenen faturalar cikista silinir).
  bool _saved = false;

  /// Otomatik KDV taslaklari (donem "2026-10" -> taslak); Vergi/SGK -> KDV
  /// secilince cift odeme olmasin diye taslaga yonlendirilir.
  Map<String, Map<String, dynamic>>? _vatDrafts;
  bool _copyingPayroll = false;

  /// Sirketin kullandigi kategoriler (yon basina; otomatik tamamlama).
  List<String> _usedCategories = const [];
  String? _categoriesFor;

  // portfoyden ciro (odeme)
  List<Map<String, dynamic>> _endorsable = const [];
  final Set<String> _selectedNotes = {};
  bool _loadingNotes = false;

  bool get _isNote => _method == 'check' || _method == 'promissory_note';

  // ---- kayit turu: cari / carisiz gelir / gider / maas / vergi-SGK ----
  String _kind = 'partner';
  final _categoryC = TextEditingController();
  final _baseC = TextEditingController();
  double _vatRate = 20;
  final _withholdC = TextEditingController();
  List<Map<String, dynamic>> _users = const [];
  String? _employeeId;
  DateTime _period = monthOf(DateTime.now());
  final _grossC = TextEditingController();
  final _sgkEC = TextEditingController();
  final _unempEC = TextEditingController();
  final _incomeTaxC = TextEditingController();
  final _stampTaxC = TextEditingController();
  final _otherDedC = TextEditingController();
  final _sgkErC = TextEditingController();
  final _unempErC = TextEditingController();
  String _taxType = 'sgk';

  /// Cari secilen kayit (tahsilat/odeme). Digerlerinde cari ve dagitim yok.
  bool get _partner => _kind == 'partner';

  /// Gider / maas / vergi (API "expense" nesnesi).
  bool get _expense => _direction == 'out' && !_partner;

  bool get _isOwner {
    User? u = widget.currentUser;
    if (u == null) {
      try {
        u = context.read<AuthCubit>().state.user;
      } catch (_) {}
    }
    // Kullanici bilinmiyorsa (onizleme/test) kisitlama yok; API yine denetler.
    return u == null || u.role == 'owner';
  }

  List<String> get _kinds => _direction == 'in'
      ? inKinds
      : [
          for (final k in outKinds)
            if (_isOwner || (k != 'payroll' && k != 'tax')) k
        ];

  double _num(TextEditingController c) =>
      double.tryParse(unformatInput(c.text)) ?? 0;

  ({double vat, double total}) get _expenseTotal => expenseTotal(
      base: _num(_baseC), vatRate: _vatRate, withholding: _num(_withholdC));

  double get _payrollNet => payrollNet(
        gross: _num(_grossC),
        sgkEmployee: _num(_sgkEC),
        unemploymentEmployee: _num(_unempEC),
        incomeTax: _num(_incomeTaxC),
        stampTax: _num(_stampTaxC),
        otherDeduction: _num(_otherDedC),
      );

  /// Gider/gelir turlerinde cek/senet yok.
  List<MapEntry<String, String>> get _methods => [
        for (final e in paymentMethodLabels.entries)
          if (_partner || (e.key != 'check' && e.key != 'promissory_note')) e
      ];

  Future<void> _loadCategories() async {
    final dir = _direction;
    if (_categoriesFor == dir) return;
    _categoriesFor = dir;
    try {
      final list = await _repo.paymentCategories(direction: dir);
      if (mounted && _direction == dir) setState(() => _usedCategories = list);
    } catch (_) {
      _categoriesFor = null;
    }
  }

  void _setKind(String k) {
    setState(() {
      _kind = k;
      if (!_partner && _isNote) _method = 'eft';
      // Maas ve vergi genelde bankadan: havale + (varsa) banka hesabi.
      if (k == 'payroll' || k == 'tax') _preferBank();
      if (k == 'payroll' || k == 'tax') {
        _period = defaultPeriod(k, DateTime.now());
      }
    });
    if (!_partner) _onCustomer(null);
    if (k == 'payroll') _loadUsers();
    if (k == 'expense' || k == 'income') _loadCategories();
    if (k == 'tax' && _taxType == 'vat') _loadVatDrafts();
  }

  void _preferBank() {
    _method = 'eft';
    final bank = _accounts.where((a) => a['type'] == 'bank');
    if (bank.isNotEmpty && _account?['type'] != 'bank') {
      _accountId = '${bank.first['id']}';
    }
  }

  Future<void> _loadUsers() async {
    if (_users.isNotEmpty) return;
    try {
      final list = await _repo.users();
      if (!mounted) return;
      setState(() => _users =
          list.where((u) => u['is_active'] != false).toList(growable: false));
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    }
  }

  Map<String, dynamic>? get _account {
    for (final a in _accounts) {
      if ('${a['id']}' == _accountId) return a;
    }
    return null;
  }

  /// Kartla tahsilat POS hesabina: taksit secimi ve komisyon onizlemesi.
  bool get _isCardPos =>
      _direction == 'in' &&
      _method == 'credit_card' &&
      _account?['type'] == 'credit_card';

  CardPreview? get _cardPreview => cardPreview(
        rates: _posRates,
        installments: _installments,
        accountRate: parseNum(_account?['commission_rate']) ?? 0,
        accountDays: (_account?['maturity_days'] as num?)?.toInt() ?? 0,
        amount: _amount * (_currency == 'TRY' ? 1 : _fxRate),
        date: _receivedAt,
      );

  /// Secili POS hesabinin taksit tablosunu (bir kez) yukler.
  Future<void> _loadPosRates() async {
    final id = _accountId;
    if (!_isCardPos || id == null || _posRatesFor == id) return;
    _posRatesFor = id;
    try {
      final rates = await _repo.posRates(id);
      if (!mounted || _accountId != id) return;
      setState(() {
        _posRates = rates;
        if (!cardInstallmentOptions(rates).contains(_installments)) {
          _installments = 1;
        }
      });
    } catch (_) {
      _posRatesFor = null;
    }
  }

  /// Odemede cek/senet: portfoydeki senetler tedarikciye verilir (ciro).
  bool get _endorseMode => _direction == 'out' && _isNote;
  List<Map<String, dynamic>> get _picked =>
      _endorsable.where((c) => _selectedNotes.contains('${c['id']}')).toList();

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      if (widget.direction == 'out') _direction = 'out';
      final k = widget.kind;
      if (k != null && (_direction == 'in' ? inKinds : outKinds).contains(k)) {
        _kind = k;
        if (k == 'payroll' || k == 'tax') {
          _period = defaultPeriod(k, DateTime.now());
        }
        if (taxTypeLabels.containsKey(widget.taxType)) {
          _taxType = widget.taxType!;
        }
        final per = widget.period;
        if (per != null && per.length >= 7) {
          final y = int.tryParse(per.substring(0, 4));
          final m = int.tryParse(per.substring(5, 7));
          if (y != null && m != null) _period = DateTime(y, m);
        }
        if ((widget.amount ?? 0) > 0) {
          _amountC.text = numToInput(widget.amount!);
          // Gider: tahmin tutari odenen tutardir (KDV dahil - stopaj); taban son
          // kaydin oranlariyla bulunur (oran yoksa %20 KDV varsayilir).
          if (k == 'expense') {
            final vr = widget.vatRate ?? 20;
            final wr = widget.withholdingRate ?? 0;
            final b = expenseBaseFromTotal(widget.amount!,
                vatRate: vr, withholdingRate: wr);
            if (vatRateOptions.contains(vr)) _vatRate = vr;
            _baseC.text = numToInput(b.base);
            if (b.withholding > 0) _withholdC.text = numToInput(b.withholding);
          }
        }
        if ((widget.category ?? '').trim().isNotEmpty) {
          _categoryC.text = widget.category!.trim();
        }
        if (k == 'payroll') _loadUsers();
        if (k == 'expense' || k == 'income') _loadCategories();
        if (k == 'tax' && _taxType == 'vat') _loadVatDrafts();
      }
      final acc = await _repo.cashAccounts();
      // Temsilcinin kendi kasasi varsa o onsecilir.
      List<Map<String, dynamic>> mine = const [];
      try {
        mine = await _repo.cashAccounts(mine: true);
      } catch (_) {}
      Map<String, double> rates = const {};
      try {
        rates = await _repo.latestRates();
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        // Cek/senet portfoyu otomatik yonetilir (API); kasa seciminde gosterilmez.
        _accounts = acc.where((a) => a['type'] != 'check_portfolio').toList();
        _rates = rates;
        final own = mine.where((a) =>
            a['type'] != 'check_portfolio' &&
            _accounts.any((x) => '${x['id']}' == '${a['id']}'));
        if (own.isNotEmpty) {
          _accountId = own.first['id'].toString();
        } else if (_accounts.isNotEmpty) {
          _accountId = _accounts.first['id'].toString();
        }
        if (_kind == 'payroll' || _kind == 'tax') _preferBank();
        _loading = false;
      });
      await _prefill();
      final eid = widget.endorseCheckId;
      if (eid != null) {
        final d = await _repo.checkDetail(eid);
        final kind = (d['check']?['kind'] ?? 'promissory_note').toString();
        if (!mounted) return;
        setState(() {
          _direction = 'out';
          _method = kind;
          _selectedNotes.add(eid);
        });
        await _loadEndorsable();
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack(apiErrorMessage(e));
    }
  }

  /// Siparis / cari ile acilan form: cari, yon ve siparisin taksitleri dolu gelir.
  Future<void> _prefill() async {
    String? cid = widget.customerId;
    final oid = widget.orderId;
    if (oid != null) {
      final o = await _repo.order(oid);
      cid ??= o['customer_id']?.toString();
      if (o['direction'] == 'purchase') _direction = 'out';
      final cur = (o['currency'] ?? '').toString();
      if (cur.isNotEmpty) _onCurrency(cur);
    }
    if (cid == null || cid.isEmpty) return;
    String name = '';
    try {
      name = ((await _repo.partner(cid))['name'] ?? '').toString();
    } catch (_) {}
    if (!mounted) return;
    await _onCustomer(cid, name: name);
    if (oid == null || !mounted) return;
    // Siparisin kalan taksitleri: tutar = toplam kalan, once onlara dagit.
    final mineAllocs = _allocs.where((a) => '${a.inst['order_id']}' == oid);
    final total = mineAllocs.fold<double>(0, (s, a) => s + a.remaining);
    if (total > 0) {
      _amountC.text = numToInput(double.parse(total.toStringAsFixed(2)));
      for (final a in mineAllocs) {
        a.amountC.text =
            numToInput(double.parse(a.remaining.toStringAsFixed(2)));
      }
      setState(() {});
    }
  }

  double get _fxRate {
    if (_currency == 'TRY') return 1;
    return double.tryParse(unformatInput(_fxC.text)) ?? 0;
  }

  void _onCurrency(String v) {
    setState(() {
      _currency = v;
      if (_currency == 'TRY') {
        _fxC.text = '';
      } else {
        final r = _rates[_currency] ?? 0;
        if (r > 0) _fxC.text = numToInput(double.parse(r.toStringAsFixed(4)));
      }
    });
  }

  @override
  void dispose() {
    _amountC.dispose();
    _fxC.dispose();
    _refC.dispose();
    _noteC.dispose();
    _checkNoC.dispose();
    _bankC.dispose();
    _drawerC.dispose();
    _guarantorC.dispose();
    for (final c in [
      _categoryC,
      _baseC,
      _withholdC,
      _grossC,
      _sgkEC,
      _unempEC,
      _incomeTaxC,
      _stampTaxC,
      _otherDedC,
      _sgkErC,
      _unempErC,
    ]) {
      c.dispose();
    }
    for (final a in _allocs) {
      a.dispose();
    }
    // Kaydedilmeden cikildi: yuklenen faturalar kayda baglanmadi, silinsin.
    if (!_saved) {
      for (final f in _invoiceFiles) {
        _discard(f);
      }
    }
    super.dispose();
  }

  void _discard(Map<String, dynamic> f) {
    final url = (f['url'] ?? '').toString();
    if (url.isEmpty) return;
    _repo.discardUpload(url).catchError((_) {});
  }

  /// Vergi/SGK -> KDV: acik otomatik KDV taslaklari (bir kez).
  Future<void> _loadVatDrafts() async {
    if (_vatDrafts != null || !_isOwner) return;
    _vatDrafts = const {};
    try {
      final v = await _repo.vat();
      final out = <String, Map<String, dynamic>>{};
      for (final e in (v['periods'] as List?) ?? const []) {
        if (e is Map && e['draft_id'] != null) {
          out['${e['period']}'] = Map<String, dynamic>.from(e);
        }
      }
      if (mounted) setState(() => _vatDrafts = out);
    } catch (_) {}
  }

  Map<String, dynamic>? get _vatDraft {
    if (_kind != 'tax' || _taxType != 'vat') return null;
    return _vatDrafts?[periodParam(_period)];
  }

  /// Kasa yoksa formdan ekle; yeni kasa secili gelir.
  Future<void> _addAccount() async {
    final before = _accounts.map((a) => '${a['id']}').toSet();
    final ok = await showNewCashAccountDialog(context, _repo);
    if (ok != true || !mounted) return;
    try {
      final acc = await _repo.cashAccounts();
      if (!mounted) return;
      setState(() {
        _accounts = acc.where((a) => a['type'] != 'check_portfolio').toList();
        final added =
            _accounts.where((a) => !before.contains('${a['id']}')).toList();
        if (added.isNotEmpty) {
          _accountId = '${added.first['id']}';
        } else if (_accountId == null && _accounts.isNotEmpty) {
          _accountId = '${_accounts.first['id']}';
        }
      });
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    }
  }

  /// Secili personelin son bordrosunu forma kopyalar (donem ayni kalir).
  Future<void> _copyLastPayroll() async {
    final id = _employeeId;
    if (id == null) return;
    setState(() => _copyingPayroll = true);
    try {
      final r = await _repo.list(
          filter: PaymentFilter(
              expenseKind: 'payroll', employeeId: id, status: 'cleared'),
          limit: 1);
      if (r.items.isEmpty) {
        _snack('Bu personelin önceki bordrosu yok');
        return;
      }
      final d = await _repo.detail('${r.items.first['id']}');
      if (!mounted) return;
      final fill = payrollCopy(d);
      setState(() {
        for (final e in {
          'gross_salary': _grossC,
          'sgk_employee': _sgkEC,
          'unemployment_employee': _unempEC,
          'income_tax': _incomeTaxC,
          'stamp_tax': _stampTaxC,
          'other_deduction': _otherDedC,
          'sgk_employer': _sgkErC,
          'unemployment_employer': _unempErC,
        }.entries) {
          final v = fill[e.key] ?? 0;
          e.value.text = v > 0 ? numToInput(v) : '';
        }
      });
      _snack(
          '${periodText(d['period'])} bordrosu kopyalandı; değişen kalemleri düzeltin');
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _copyingPayroll = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  double get _amount => _endorseMode
      ? _picked.fold(
          0.0, (s, c) => s + ((c['amount'] as num?)?.toDouble() ?? 0))
      : _expense && _kind == 'expense'
          ? _expenseTotal.total
          : _expense && _kind == 'payroll'
              ? _payrollNet
              : double.tryParse(unformatInput(_amountC.text)) ?? 0;

  /// Ciroda para birimi senetlerden gelir.
  String get _cur => _endorseMode && _picked.isNotEmpty
      ? (_picked.first['currency'] ?? 'TRY').toString()
      : _currency;

  /// Yon/yontem degisince: ciro modunda portfoydeki uygun senetleri getir.
  Future<void> _setMode({String? direction, String? method}) async {
    final dirChanged = direction != null && direction != _direction;
    setState(() {
      if (direction != null) _direction = direction;
      if (dirChanged) {
        _kind = 'partner';
        _usedCategories = const [];
        _categoriesFor = null;
      }
      if (method != null) _method = method;
      _selectedNotes.clear();
      // Kartla tahsilat POS hesabina girer: secili hesap POS degilse ilk POS.
      if (method == 'credit_card' &&
          _direction == 'in' &&
          _account?['type'] != 'credit_card') {
        final pos = _accounts.where((a) => a['type'] == 'credit_card');
        if (pos.isNotEmpty) _accountId = '${pos.first['id']}';
      }
    });
    // Yon degisince acik taksitler de degisir (tahsilat: satis, odeme: alis).
    if (dirChanged && _customerId != null) {
      await _onCustomer(_customerId, name: _customerName);
    }
    if (_endorseMode) await _loadEndorsable();
    await _loadPosRates();
  }

  Future<void> _loadEndorsable() async {
    setState(() => _loadingNotes = true);
    try {
      final list = await _repo.checks(kind: _method, endorsable: true);
      if (!mounted) return;
      setState(() {
        _endorsable = list;
        _selectedNotes
            .removeWhere((id) => !list.any((c) => '${c['id']}' == id));
        _loadingNotes = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingNotes = false);
      _snack(apiErrorMessage(e));
    }
  }

  double get _allocated => _allocs.fold(0, (s, a) => s + a.amount);

  Future<void> _onCustomer(String? id, {String? name}) async {
    setState(() {
      _customerId = id;
      _customerName = name;
      _loadingInst = true;
      for (final a in _allocs) {
        a.dispose();
      }
      _allocs = [];
    });
    if (id == null) {
      setState(() => _loadingInst = false);
      return;
    }
    try {
      final insts = await _repo.openInstallments(id, direction: _direction);
      if (!mounted) return;
      setState(() {
        _allocs = insts.map((e) => _Alloc(e)).toList();
        _loadingInst = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingInst = false);
      _snack(apiErrorMessage(e));
    }
  }

  /// Girilen tutari en eski taksitten baslayarak dagitir.
  void _distribute() {
    var left = _amount;
    for (final a in _allocs) {
      if (left <= 0) {
        a.amountC.text = '';
        continue;
      }
      final take = left >= a.remaining ? a.remaining : left;
      a.amountC.text = numToInput(double.parse(take.toStringAsFixed(2)));
      left -= take;
    }
    setState(() {});
  }

  Future<void> _pickDate(bool checkDue) async {
    final init = checkDue ? (_checkDue ?? DateTime.now()) : _receivedAt;
    final d = await showDatePicker(
      context: context,
      initialDate: init,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (d != null) {
      setState(() {
        if (checkDue) {
          _checkDue = d;
        } else {
          _receivedAt = d;
        }
      });
    }
  }

  String _iso(DateTime d) =>
      '${d.toIso8601String().split('T').first}T00:00:00Z';

  Future<void> _submit() async {
    if (_partner && _customerId == null) {
      return _snack(_direction == 'out' ? 'Tedarikçi seç' : 'Müşteri seç');
    }
    final category = _categoryC.text.trim();
    if (_kind == 'expense') {
      if (category.isEmpty) return _snack('Gider kategorisi gir');
      if (_num(_baseC) <= 0) return _snack('KDV hariç tutarı gir');
      if (_expenseTotal.total <= 0) return _snack('Stopaj tutarı geçemez');
    }
    if (_kind == 'payroll') {
      if (_employeeId == null) return _snack('Personel seç');
      if (_num(_grossC) <= 0) return _snack('Brüt ücreti gir');
      if (_payrollNet <= 0) return _snack('Kesintiler brüt ücreti geçemez');
    }
    if (_kind == 'income' && category.isEmpty) {
      return _snack('Gelir kategorisi gir');
    }
    if (_expense && _accountId == null) return _snack('Kasa/hesap seç');
    final noteName = _method == 'check' ? 'çek' : 'senet';
    if (_endorseMode && _picked.isEmpty) {
      return _snack('Portföyden verilecek $noteName seç');
    }
    if (_amount <= 0) return _snack('Tutar gir');
    if (!_endorseMode && _currency != 'TRY' && _fxRate <= 0) {
      return _snack('Kur girin');
    }
    if (_isNote && !_endorseMode && _checkDue == null) {
      return _snack('Vade tarihi seç');
    }
    if (_allocated - _amount > 0.05) {
      return _snack(
          'Dagitim (${money(_allocated)}) tutardan (${money(_amount)}) fazla olamaz');
    }
    final allocations = [
      for (final a in _allocs)
        if (a.amount > 0) {'installment_id': a.inst['id'], 'amount': a.amount},
    ];
    final body = <String, dynamic>{
      if (_partner) 'customer_id': _customerId,
      if (_kind == 'income') 'category': category,
      if (_expense) 'expense': _expenseBody(category),
      'direction': _direction,
      'method': _method,
      'amount': _amount,
      if (_endorseMode) 'endorse_check_ids': [for (final c in _picked) c['id']],
      if (!_endorseMode) 'currency': _currency,
      if (!_endorseMode && _currency != 'TRY') 'fx_rate_to_try': _fxRate,
      // Cek/senet kasaya girmez: tahsilatta portfoy hesabina, ciroda oradan cikar (API).
      if (_accountId != null && !_isNote) 'target_account_id': _accountId,
      'received_at': _iso(_receivedAt),
      if (_refC.text.trim().isNotEmpty) 'reference_no': _refC.text.trim(),
      if (_invoiceFiles.isNotEmpty) 'attachments': _invoiceFiles,
      if (_noteC.text.trim().isNotEmpty) 'note': _noteC.text.trim(),
      if (allocations.isNotEmpty) 'allocations': allocations,
      if (_isCardPos) 'card_installments': _installments,
      if (_partner) 'auto_allocate': _autoAllocate,
      if (_isNote && !_endorseMode)
        'check': {
          if (_checkNoC.text.trim().isNotEmpty)
            'check_no': _checkNoC.text.trim(),
          if (_method == 'check' && _bankC.text.trim().isNotEmpty)
            'bank_name': _bankC.text.trim(),
          if (_drawerC.text.trim().isNotEmpty)
            'drawer_name': _drawerC.text.trim(),
          if (_method == 'promissory_note' &&
              _guarantorC.text.trim().isNotEmpty)
            'guarantor_name': _guarantorC.text.trim(),
          if (_checkDue != null) 'due_date': _iso(_checkDue!),
          'amount': _amount,
          if (_files.isNotEmpty) 'attachments': _files,
        },
    };

    setState(() => _submitting = true);
    try {
      await _repo.create(body, idempotencyKey: _idemKey);
      _saved = true;
      if (!mounted) return;
      if (Navigator.of(context).canPop()) {
        Navigator.of(context).pop(true);
      } else {
        context.goPayments();
      }
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return isWide(context)
          ? const Center(child: CircularProgressIndicator())
          : const Scaffold(
              body: Center(child: CircularProgressIndicator()),
            );
    }
    final content = Column(children: [
      Expanded(child: _formList(context)),
      _footer(context),
    ]);
    if (isWide(context)) {
      // Kabuk disinda da (test/onizleme) alanlar Material bulsun.
      return Material(
        type: MaterialType.transparency,
        child:
            Column(children: [_webHeader(context), Expanded(child: content)]),
      );
    }
    return Scaffold(
      body: content,
    );
  }

  /// API "expense" nesnesi (tutar API'de kalemlerden yeniden hesaplanir).
  Map<String, dynamic> _expenseBody(String category) => switch (_kind) {
        'expense' => {
            'kind': 'expense',
            'category': category,
            'base_amount': _num(_baseC),
            'vat_rate': _vatRate,
            if (_num(_withholdC) > 0) 'withholding_amount': _num(_withholdC),
          },
        'payroll' => {
            'kind': 'payroll',
            'employee_id': _employeeId,
            'period': periodParam(_period),
            'gross_salary': _num(_grossC),
            'sgk_employee': _num(_sgkEC),
            'unemployment_employee': _num(_unempEC),
            'income_tax': _num(_incomeTaxC),
            'stamp_tax': _num(_stampTaxC),
            'other_deduction': _num(_otherDedC),
            'sgk_employer': _num(_sgkErC),
            'unemployment_employer': _num(_unempErC),
          },
        _ => {
            'kind': 'tax',
            'tax_type': _taxType,
            'period': periodParam(_period),
          },
      };

  Widget _webHeader(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 16),
      decoration: BoxDecoration(
        color: p.surface,
        border: Border(bottom: BorderSide(color: p.line)),
      ),
      child: Row(children: [
        Expanded(
          child: Text(
              _expense
                  ? 'Yeni ${(kindLabels[_kind] ?? 'gider').toLowerCase()} ödemesi'
                  : _direction == 'out'
                      ? 'Yeni ödeme'
                      : 'Yeni tahsilat',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w800,
                  color: p.onSurface)),
        ),
        IconButton(
          icon: Icon(Icons.close, color: p.ink2),
          onPressed: () => context.goPayments(),
        ),
      ]),
    );
  }

  // ---- ortak stil yardimcilari (tasarim input stili) ----

  Widget _sectionLabel(String t) {
    final p = context.palette;
    return Text(t.toUpperCase(),
        style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w800,
            letterSpacing: 0.6,
            color: p.ink3));
  }

  Widget _fieldLabel(String t) {
    final p = context.palette;
    return Text(t,
        style: TextStyle(
            fontSize: 12.5, fontWeight: FontWeight.w700, color: p.ink2));
  }

  Widget _labeled(String label, Widget child) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _fieldLabel(label),
          const SizedBox(height: 6),
          child,
        ],
      );

  InputDecoration _dec({String? hint}) {
    final p = context.palette;
    return InputDecoration(
      hintText: hint,
      isDense: true,
      filled: true,
      fillColor: p.surfaceAlt,
      hintStyle: TextStyle(color: p.ink3),
      contentPadding: const EdgeInsets.symmetric(horizontal: 13, vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: p.line2)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: p.line2)),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(11),
          borderSide: BorderSide(color: p.primary, width: 1.5)),
    );
  }

  /// Iki secenekli, esit genislikte segment cipleri (Tahsilat/Odeme gibi).
  Widget _segChip({
    required IconData icon,
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12),
          decoration: BoxDecoration(
            color: selected ? p.primary : p.surface,
            borderRadius: BorderRadius.circular(11),
            border: Border.all(color: selected ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: selected ? p.onPrimary : p.ink2),
            const SizedBox(width: 6),
            Flexible(
              child: Text(label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w800,
                      color: selected ? p.onPrimary : p.ink2)),
            ),
          ]),
        ),
      ),
    );
  }

  /// Sarilabilir kucuk secim cipi (yontem, doviz gibi).
  Widget _pill({
    required String label,
    required bool selected,
    required VoidCallback onTap,
  }) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 9),
        decoration: BoxDecoration(
          color: selected ? p.primary : p.surface,
          borderRadius: BorderRadius.circular(999),
          border: Border.all(color: selected ? p.primary : p.line2),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: selected ? p.onPrimary : p.ink2)),
      ),
    );
  }

  Widget _dateField(String text, VoidCallback onTap) {
    final p = context.palette;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          Expanded(
              child: Text(text,
                  style: TextStyle(fontSize: 14, color: p.onSurface))),
          Icon(Icons.calendar_today_outlined, size: 18, color: p.ink3),
        ]),
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final p = context.palette;
    return HanioBottomBar(
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                _partner
                    ? 'Dağıtılan: ${money(_allocated, currency: _cur)}'
                    : _expense
                        ? 'Kasadan çıkacak'
                        : 'Tutar',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: p.ink3, fontSize: 12)),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(money(_amount, currency: _cur),
                  style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                      color: p.primaryInk)),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          onPressed: () => context.goPayments(),
          style: OutlinedButton.styleFrom(
            foregroundColor: p.ink2,
            side: BorderSide(color: p.line2),
            backgroundColor: p.surfaceAlt,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle:
                const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w800),
          ),
          child: const Text('İptal'),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Text('Kaydet'),
        ),
      ]),
    );
  }

  Widget _formList(BuildContext context) {
    final p = context.palette;
    // Alt cubuk (HanioBottomBar) hub seridini zaten birakir; ek bosluk gerekmez.
    return LayoutBuilder(
        builder: (context, box) => ListView(
              // Genis ekranda form ortada ve en fazla 720px (alanlar ekrana yayilmaz).
              padding: EdgeInsets.fromLTRB(
                  box.maxWidth > 752 ? (box.maxWidth - 720) / 2 : 16,
                  16,
                  box.maxWidth > 752 ? (box.maxWidth - 720) / 2 : 16,
                  24),
              children: [
                // Yon secimi (Tahsilat / Odeme)
                Row(children: [
                  _segChip(
                    icon: Icons.south_west,
                    label: 'Tahsilat',
                    selected: _direction == 'in',
                    onTap: () => _setMode(direction: 'in'),
                  ),
                  const SizedBox(width: 8),
                  _segChip(
                    icon: Icons.north_east,
                    label: 'Ödeme',
                    selected: _direction == 'out',
                    onTap: () => _setMode(direction: 'out'),
                  ),
                ]),
                const SizedBox(height: 14),

                // Tur: cari / gelir / gider / maas / vergi
                _labeled(
                  _direction == 'out' ? 'Ödeme türü' : 'Kaynak',
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final k in _kinds)
                      _pill(
                          label: k == 'partner'
                              ? (_direction == 'out'
                                  ? 'Tedarikçi / cari'
                                  : 'Müşteri')
                              : kindLabels[k]!,
                          selected: _kind == k,
                          onTap: () => _setKind(k)),
                  ]),
                ),
                const SizedBox(height: 14),

                // Partner
                if (_partner) ...[
                  _labeled(
                    _direction == 'out' ? 'Tedarikçi' : 'Müşteri',
                    PartnerPickerField(
                      key: ValueKey('partner-$_direction'),
                      name: _customerName,
                      title:
                          _direction == 'out' ? 'Tedarikçi seç' : 'Müşteri seç',
                      search: (q) => _repo.searchPartners(
                          q: q,
                          role: _direction == 'out' ? 'supplier' : 'customer'),
                      onPicked: (m) =>
                          _onCustomer('${m['id']}', name: '${m['name'] ?? ''}'),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],

                if (_kind == 'income') ...[
                  _categoryField(defaultIncomeCategories, 'Gelir kategorisi'),
                  const SizedBox(height: 12),
                ],
                if (_kind == 'expense') ..._expenseFields(),
                if (_kind == 'payroll') ..._payrollFields(),
                if (_kind == 'tax') ..._taxFields(),

                // Tutar (ciroda secilen senetlerin toplami)
                if (_kind == 'expense' || _kind == 'payroll')
                  const SizedBox.shrink()
                else if (_endorseMode)
                  _labeled(
                      'Tutar',
                      _readOnlyBox(money(_amount, currency: _cur),
                          'Seçilen ${_method == 'check' ? 'çeklerin' : 'senetlerin'} toplamı'))
                else
                  _labeled('Tutar', _numField(_amountC, 'Tutar')),
                const SizedBox(height: 12),

                // Doviz cipleri
                if (!_endorseMode)
                  _labeled(
                    'Döviz',
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final c in const ['TRY', 'USD', 'EUR'])
                          _pill(
                              label: c,
                              selected: _currency == c,
                              onTap: () => _onCurrency(c)),
                      ],
                    ),
                  ),
                if (!_endorseMode && _currency != 'TRY') ...[
                  const SizedBox(height: 12),
                  _labeled(
                      'Kur (1 $_currency = ? TRY)', _numField(_fxC, 'Kur')),
                  if (_fxRate > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text('TRY karşılığı: ${money(_amount * _fxRate)}',
                          style: TextStyle(fontSize: 12, color: p.ink3)),
                    ),
                ],
                const SizedBox(height: 12),

                // Yontem cipleri
                _sectionLabel('Yöntem'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final e in _methods)
                      _pill(
                        label: e.value,
                        selected: _method == e.key,
                        onTap: () => _setMode(method: e.key),
                      ),
                  ],
                ),
                const SizedBox(height: 14),

                // Kasa/Hesap (cek/senet kasaya girmez)
                if (_isNote)
                  _infoBox(_endorseMode
                      ? 'Seçilen ${_method == 'check' ? 'çekler' : 'senetler'} Çek/Senet Portföyü hesabından çıkar, tedarikçinin borcundan düşülür.'
                      : '${_method == 'check' ? 'Çek' : 'Senet'} Çek/Senet Portföyü hesabına girer; vadesinden önce tedarikçiye verilebilir.')
                else
                  _labeled(
                    'Kasa/Hesap',
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          // Hesap programla degisince (Kart -> POS) alan da yenilensin.
                          key: ValueKey('account-$_accountId'),
                          initialValue: _accountId,
                          isExpanded: true,
                          decoration: _dec(hint: 'Seçilmedi'),
                          items: [
                            const DropdownMenuItem(
                                value: null, child: Text('Seçilmedi')),
                            for (final a in _accounts)
                              DropdownMenuItem(
                                  value: a['id'].toString(),
                                  child: Text((a['name'] ?? '').toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (v) {
                            setState(() => _accountId = v);
                            _loadPosRates();
                          },
                        ),
                        if (_accounts.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(children: [
                              Expanded(
                                child: Text(
                                    'Henüz kasa ya da banka hesabı yok.',
                                    style: TextStyle(
                                        fontSize: 12.5, color: p.ink3)),
                              ),
                              TextButton.icon(
                                key: const ValueKey('form-add-account'),
                                onPressed: _addAccount,
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('Kasa ekle'),
                              ),
                            ]),
                          ),
                      ],
                    ),
                  ),
                if (_isCardPos) ...[
                  const SizedBox(height: 12),
                  _cardSection(),
                ],
                const SizedBox(height: 12),

                // Tarih
                _labeled('Tarih',
                    _dateField(dayText(_receivedAt), () => _pickDate(false))),
                const SizedBox(height: 12),

                // Referans
                _labeled('Referans no',
                    TextField(controller: _refC, decoration: _dec())),
                const SizedBox(height: 12),

                // Not
                _labeled(
                    'Not',
                    TextField(
                        controller: _noteC, maxLines: 3, decoration: _dec())),
                const SizedBox(height: 12),

                // Fatura / belge: kamera, galeri ya da PDF (istege bagli).
                _labeled(
                  'Fatura / belge (isteğe bağlı)',
                  CheckAttachmentsField(
                    key: const ValueKey('invoice-files'),
                    files: _invoiceFiles,
                    upload: _repo.uploadInvoice,
                    onAdded: (f) async => setState(() => _invoiceFiles.add(f)),
                    onRemove: (f) async {
                      setState(() => _invoiceFiles.remove(f));
                      _discard(f);
                    },
                  ),
                ),

                // Cek/Senet: tahsilatta bilgiler + belgeler, odemede portfoyden secim
                if (_isNote && !_endorseMode) ..._noteFields(),
                if (_endorseMode) ..._portfolioPicker(),

                // Acik taksitler / dagitim (yalniz cari)
                if (_partner) ...[
                  const SizedBox(height: 20),
                  Row(children: [
                    Expanded(child: _sectionLabel('Açık taksitler')),
                    if (_allocs.isNotEmpty)
                      TextButton.icon(
                        onPressed: _distribute,
                        icon: const Icon(Icons.auto_fix_high, size: 18),
                        label: const Text('Tutarı dağıt'),
                      ),
                  ]),
                  const SizedBox(height: 8),
                  _autoSwitch(),
                  const SizedBox(height: 4),
                  if (_customerId == null)
                    _hintBox(_direction == 'out'
                        ? 'Önce tedarikçi seç.'
                        : 'Önce müşteri seç.')
                  else if (_loadingInst)
                    const Padding(
                        padding: EdgeInsets.all(8),
                        child: LinearProgressIndicator())
                  else if (_allocs.isEmpty)
                    _hintBox('Açık taksit yok.')
                  else
                    for (final a in _allocs) _allocCard(a),
                ],
              ],
            ));
  }

  // ---- gider / maas / vergi alanlari ----

  /// Serbest kategori + oneriler (dokununca doldurur).
  /// Serbest kategori + urun formundaki gibi otomatik tamamlama: once sirketin
  /// kullandigi kategoriler (GET /payments/categories), sonra varsayilanlar.
  Widget _categoryField(List<String> defaults, String label) => _labeled(
        label,
        CategoryField(
          key: ValueKey('expense-category-$_direction'),
          controller: _categoryC,
          categories: [..._usedCategories, ...defaults],
          decoration: _dec(hint: 'Örn. ${defaults.first}'),
          textInputAction: TextInputAction.next,
        ),
      );

  /// Iki alan yan yana; dar ekranda alt alta.
  Widget _pair(Widget a, Widget b) => LayoutBuilder(
        builder: (context, box) => box.maxWidth < 360
            ? Column(children: [a, const SizedBox(height: 12), b])
            : Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(child: a),
                const SizedBox(width: 10),
                Expanded(child: b),
              ]),
      );

  Widget _money(String label, TextEditingController c, {Key? key}) => _labeled(
      label,
      TextField(
        key: key,
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        decoration: _dec(hint: '0'),
        onChanged: (_) => setState(() {}),
      ));

  Widget _periodField() => _labeled(
        'Dönem',
        DropdownButtonFormField<DateTime>(
          key: ValueKey('period-$_kind'),
          initialValue: _period,
          isExpanded: true,
          decoration: _dec(),
          items: [
            for (final d in {...periodOptions(DateTime.now()), _period})
              DropdownMenuItem(value: d, child: Text(periodLabel(d))),
          ],
          onChanged: (v) => setState(() => _period = v ?? _period),
        ),
      );

  List<Widget> _expenseFields() {
    final t = _expenseTotal;
    return [
      _categoryField(defaultExpenseCategories, 'Gider kategorisi'),
      const SizedBox(height: 12),
      _money('Tutar (KDV hariç)', _baseC, key: const ValueKey('expense-base')),
      const SizedBox(height: 12),
      _labeled(
        'KDV oranı',
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in vatRateOptions)
            _pill(
                label: '%${rateText(r)}',
                selected: _vatRate == r,
                onTap: () => setState(() => _vatRate = r)),
        ]),
      ),
      const SizedBox(height: 12),
      _money('Stopaj (varsa)', _withholdC,
          key: const ValueKey('expense-withholding')),
      const SizedBox(height: 12),
      _labeled(
        'Ödenecek',
        _readOnlyBox(money(t.total, currency: _currency),
            'KDV ${money(t.vat, currency: _currency)}${_num(_withholdC) > 0 ? ' · stopaj ${money(_num(_withholdC), currency: _currency)} (gelir vergisi olarak tahakkuk eder)' : ''}'),
      ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _payrollFields() {
    final net = _payrollNet;
    final cost = employerCost(
        gross: _num(_grossC),
        sgkEmployer: _num(_sgkErC),
        unemploymentEmployer: _num(_unempErC));
    return [
      _pair(
        _labeled(
          'Personel',
          DropdownButtonFormField<String>(
            key: const ValueKey('payroll-employee'),
            initialValue: _employeeId,
            isExpanded: true,
            decoration: _dec(hint: 'Seç'),
            items: [
              for (final u in _users)
                DropdownMenuItem(
                    value: '${u['id']}',
                    child: Text('${u['name'] ?? u['email'] ?? ''}',
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) => setState(() => _employeeId = v),
          ),
        ),
        _periodField(),
      ),
      if (_employeeId != null)
        Align(
          alignment: Alignment.centerLeft,
          child: TextButton.icon(
            key: const ValueKey('payroll-copy'),
            onPressed: _copyingPayroll ? null : _copyLastPayroll,
            icon: _copyingPayroll
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.content_copy, size: 18),
            label: const Text('Son bordroyu kopyala'),
          ),
        ),
      const SizedBox(height: 12),
      _money('Brüt ücret', _grossC, key: const ValueKey('payroll-gross')),
      const SizedBox(height: 14),
      _sectionLabel('Çalışan kesintileri'),
      const SizedBox(height: 8),
      _pair(_money('SGK primi (işçi)', _sgkEC),
          _money('İşsizlik (işçi)', _unempEC)),
      const SizedBox(height: 12),
      _pair(
          _money('Gelir vergisi', _incomeTaxC,
              key: const ValueKey('payroll-income-tax')),
          _money('Damga vergisi', _stampTaxC)),
      const SizedBox(height: 12),
      _money('Diğer kesinti (avans, icra vb.)', _otherDedC),
      const SizedBox(height: 14),
      _sectionLabel('İşveren payı'),
      const SizedBox(height: 8),
      _pair(_money('SGK primi (işveren)', _sgkErC),
          _money('İşsizlik (işveren)', _unempErC)),
      const SizedBox(height: 12),
      _labeled(
        'Net ödenecek',
        _readOnlyBox(money(net, currency: _currency),
            'İşveren toplam maliyeti ${money(cost, currency: _currency)} · vergi ve SGK "Vergi / SGK" ödemesiyle kapanır'),
      ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _taxFields() => [
        _labeled(
          'Vergi / SGK türü',
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final e in taxTypeLabels.entries)
              _pill(
                  label: e.value,
                  selected: _taxType == e.key,
                  onTap: () {
                    setState(() => _taxType = e.key);
                    if (e.key == 'vat') _loadVatDrafts();
                  }),
          ]),
        ),
        const SizedBox(height: 12),
        _periodField(),
        const SizedBox(height: 12),
        if (_taxType == 'vat') ..._vatNotice(),
      ];

  /// KDV: otomatik taslak varsa onu onaylamaya yonlendir (cift odeme olmasin).
  List<Widget> _vatNotice() {
    final p = context.palette;
    final d = _vatDraft;
    if (d == null) {
      return [
        _hintBox(
            'KDV otomatik hesaplanır: kapanan ay için taslak ödeme açılır. Buradan girilen KDV ödemesi o ayın taslağından düşülür.'),
        const SizedBox(height: 12),
      ];
    }
    final rem = (parseNum(d['payable']) ?? 0) - (parseNum(d['paid']) ?? 0);
    return [
      Container(
        key: const ValueKey('vat-draft-notice'),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: p.accentBg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: p.accent.withValues(alpha: .4)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              '${periodLabel(_period)} için otomatik KDV taslağı var (${money(rem, currency: 'TRY')}).',
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: p.onSurface)),
          const SizedBox(height: 4),
          Text(
              'Ödediyseniz taslağı onaylayın; ayrıca kayıt girmeyin. Kısmi ödeme de taslaktan onaylanır.',
              style: TextStyle(fontSize: 12.5, color: p.ink2)),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const ValueKey('vat-draft-open'),
            onPressed: () => context.goPaymentDetail('${d['draft_id']}'),
            icon: const Icon(Icons.task_alt, size: 18),
            label: const Text('Taslağı aç ve onayla'),
          ),
        ]),
      ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _noteFields() {
    final senet = _method == 'promissory_note';
    return [
      const SizedBox(height: 20),
      _sectionLabel(senet ? 'Senet' : 'Çek'),
      const SizedBox(height: 10),
      _labeled(senet ? 'Senet no' : 'Çek no',
          TextField(controller: _checkNoC, decoration: _dec())),
      const SizedBox(height: 12),
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (senet)
          Expanded(
              child: _labeled('Borçlu',
                  TextField(controller: _drawerC, decoration: _dec())))
        else ...[
          Expanded(
              child: _labeled(
                  'Banka', TextField(controller: _bankC, decoration: _dec()))),
          const SizedBox(width: 10),
          Expanded(
              child: _labeled('Keşideci',
                  TextField(controller: _drawerC, decoration: _dec()))),
        ],
        if (senet) ...[
          const SizedBox(width: 10),
          Expanded(
              child: _labeled('Kefil (opsiyonel)',
                  TextField(controller: _guarantorC, decoration: _dec()))),
        ],
      ]),
      const SizedBox(height: 12),
      _labeled(
        'Vade',
        _dateField(
          _checkDue == null ? 'Seçilmedi' : dayText(_checkDue),
          () => _pickDate(true),
        ),
      ),
      const SizedBox(height: 14),
      _labeled(
        'Belgeler (fotoğraf / PDF)',
        CheckAttachmentsField(
          files: _files,
          upload: _repo.uploadFile,
          onAdded: (f) async => setState(() => _files.add(f)),
          onRemove: (f) async => setState(() => _files.remove(f)),
        ),
      ),
    ];
  }

  List<Widget> _portfolioPicker() {
    final p = context.palette;
    final noun = _method == 'check' ? 'çek' : 'senet';
    return [
      const SizedBox(height: 20),
      Row(children: [
        Expanded(child: _sectionLabel('Portföyden ver')),
        if (_selectedNotes.isNotEmpty)
          Text('${_selectedNotes.length} seçili',
              style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  color: p.primaryInk)),
      ]),
      const SizedBox(height: 8),
      if (_loadingNotes)
        const Padding(
            padding: EdgeInsets.all(8), child: LinearProgressIndicator())
      else if (_endorsable.isEmpty)
        _hintBox('Portföyde vadesi gelmemiş $noun yok.')
      else
        for (final c in _endorsable) _noteTile(c),
    ];
  }

  Widget _noteTile(Map<String, dynamic> c) {
    final p = context.palette;
    final id = '${c['id']}';
    final on = _selectedNotes.contains(id);
    final no = (c['check_no'] ?? '').toString();
    final from = (c['customer_name'] ?? c['drawer_name'] ?? '').toString();
    final due = checkDate(c['due_date']);
    final days = (c['days_to_due'] as num?)?.toInt();
    final files = (c['attachment_count'] as num?)?.toInt() ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(
            () => on ? _selectedNotes.remove(id) : _selectedNotes.add(id)),
        child: Container(
          padding: const EdgeInsets.fromLTRB(6, 10, 14, 10),
          decoration: BoxDecoration(
            color: on ? p.primaryTint : p.surfaceAlt,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: on ? p.primary : p.line2),
          ),
          child: Row(children: [
            Checkbox(
              value: on,
              onChanged: (v) => setState(() => v == true
                  ? _selectedNotes.add(id)
                  : _selectedNotes.remove(id)),
            ),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(no.isEmpty ? (from.isEmpty ? 'Senet' : from) : no,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: p.onSurface)),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (no.isNotEmpty && from.isNotEmpty) from,
                        'Vade $due${days == null ? '' : ' · ${dueText(days)}'}',
                        if (files > 0) '$files belge'
                      ].join(' · '),
                      style: TextStyle(fontSize: 12, color: p.ink3),
                    ),
                  ]),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerRight,
                child: Text(
                    money(c['amount'],
                        currency: (c['currency'] ?? 'TRY').toString()),
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: p.onSurface)),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _readOnlyBox(String value, String hint) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: p.line2),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(value,
            style: TextStyle(
                fontSize: 15, fontWeight: FontWeight.w800, color: p.onSurface)),
        Text(hint, style: TextStyle(fontSize: 11.5, color: p.ink3)),
      ]),
    );
  }

  Widget _infoBox(String text) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
          color: p.primaryTint, borderRadius: BorderRadius.circular(12)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Icon(Icons.info_outline, size: 18, color: p.primaryInk),
        const SizedBox(width: 8),
        Expanded(
            child: Text(text,
                style: TextStyle(fontSize: 12.5, color: p.primaryInk))),
      ]),
    );
  }

  /// Taksit cipleri + komisyon, net ve hesaba gecis gunu onizlemesi.
  Widget _cardSection() {
    final p = context.palette;
    final pv = _cardPreview;
    return _labeled(
      'Taksit',
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in cardInstallmentOptions(_posRates))
            _pill(
              label: installmentLabel(n),
              selected: _installments == n,
              onTap: () => setState(() => _installments = n),
            ),
        ]),
        const SizedBox(height: 8),
        if (pv == null)
          _hintBox('Bu taksit POS tablosunda tanımlı değil.')
        else
          Container(
            key: const ValueKey('card-preview'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: p.surfaceAlt, borderRadius: BorderRadius.circular(12)),
            child: Text(
              'Komisyon %${rateText(pv.rate)} · ${money(pv.commission, currency: 'TRY')}\n'
              'Hesaba geçecek ${money(pv.net, currency: 'TRY')} · ${checkDate(pv.valueDate.toIso8601String())}',
              style: TextStyle(fontSize: 13, color: p.ink2, height: 1.4),
            ),
          ),
        if (_posRates.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
                'Taksit tablosu yok; hesabın varsayılan oranıyla tek çekim. Tablo: Kasalar → POS hesabı.',
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ),
      ]),
    );
  }

  Widget _hintBox(String text) {
    final p = context.palette;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Text(text,
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 13, color: p.ink3)),
    );
  }

  Widget _numField(TextEditingController c, String hint) => TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        inputFormatters: [ThousandsInputFormatter()],
        decoration: _dec(hint: hint),
        onChanged: (_) => setState(() {}),
      );

  Widget _allocCard(_Alloc a) {
    final p = context.palette;
    final code = (a.inst['order_code'] ?? '').toString();
    final due = dayText(a.inst['due_date']);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: p.line2),
      ),
      child: Row(children: [
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(
                '${code.isEmpty ? 'Sipariş' : code}  ·  ${a.inst['seq'] ?? ''}. taksit',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
            const SizedBox(height: 3),
            Text(
                'Vade: $due  ·  Kalan: ${money(a.remaining, currency: a.currency)}',
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ]),
        ),
        const SizedBox(width: 10),
        SizedBox(
            width: 120,
            child: _numField(a.amountC, 'Ödenecek (${a.currency})')),
      ]),
    );
  }

  /// "Kalani otomatik dagit": secilen dagitimlardan arta kalan tutar API'de
  /// carinin acik taksitlerine en eski vadeden baslayarak baglanir.
  Widget _autoSwitch() {
    final p = context.palette;
    return SwitchListTile.adaptive(
      contentPadding: EdgeInsets.zero,
      dense: true,
      value: _autoAllocate,
      onChanged: (v) => setState(() => _autoAllocate = v),
      title: Text('Kalanı otomatik dağıt (en eski vade)',
          style: TextStyle(
              fontSize: 13.5, fontWeight: FontWeight.w700, color: p.onSurface)),
      subtitle: Text(
          _autoAllocate
              ? 'Dağıtılmayan tutar en eski vadeli açık taksitlere bağlanır.'
              : 'Dağıtılmayan tutar avans olarak açıkta kalır.',
          style: TextStyle(fontSize: 12, color: p.ink3)),
    );
  }
}
