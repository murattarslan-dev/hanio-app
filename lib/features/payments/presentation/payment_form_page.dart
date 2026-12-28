import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/category_field.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/partner_picker.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../../../core/utils/format.dart';
import '../data/payment_repository.dart';
import '../../auth/data/models/user.dart';
import '../../auth/logic/auth_cubit.dart';
import '../logic/allocation_math.dart';
import '../logic/card_terms.dart';
import '../logic/expense_math.dart';
import '../logic/payment_filter.dart';
import '../logic/payment_rules.dart' show newIdempotencyKey;
import '../logic/supplier_account.dart';
import '../logic/transfer_math.dart' show rateText;
import '../payments_module.dart';
import 'payments_list_page.dart' show paymentMethodLabels;
import '../logic/checks_cubit.dart' show checkDate, dueText;
import 'cash_accounts_page.dart' show showNewCashAccountDialog;
import 'widgets/check_attachments.dart';
import 'widgets/info_tip.dart';
import 'widgets/inline_retry.dart';
import '../../../l10n/l10n.dart';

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
  String get currency => unit.currency;

  /// Para birimi + siparisin dondurulmus kuru (0 = bilinmiyor, eski API).
  MoneyUnit get unit => moneyUnitOf(inst);
  OpenInstallment get open => (unit: unit, remaining: remaining);
  double get amount => double.tryParse(unformatInput(amountC.text)) ?? 0;
  void dispose() => amountC.dispose();
}

class _PaymentFormPageState extends State<PaymentFormPage> {
  late final PaymentRepository _repo = widget.repository ?? PaymentRepository();

  List<Map<String, dynamic>> _accounts = const [];
  bool _loading = true;

  /// Ilk yukleme (kasalar, siparis/cari, senet) hatasi: form acilmaz,
  /// "Tekrar dene" gosterilir ("kasa yok" ile karismasin).
  String? _loadError;

  /// Yukleme bitti mi (on doldurma degisiklik sayilmasin).
  bool _ready = false;

  /// Kullanici bir alani degistirdi mi (cikista onay sorulur).
  bool _dirty = false;

  /// Alan hatalari (alan anahtari -> mesaj) ve kaydirma hedefleri.
  final Map<String, String> _errors = {};
  final Map<String, GlobalKey> _fieldKeys = {};
  GlobalKey _fk(String k) => _fieldKeys.putIfAbsent(k, GlobalKey.new);

  /// Bordro kalemleri katlanir bolumu ("Son bordroyu kopyala" acar).
  final _payrollCtl = ExpansibleController();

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

  /// Kartla tahsilatta elle vade farki (%) ve vade (gun); bos = tablodan.
  final _cardRateC = TextEditingController();
  final _cardDaysC = TextEditingController();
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

  /// Yan veri hatalari (sessiz gizlenmez; ilgili bolumde "Tekrar dene").
  String? _categoriesError;
  String? _posRatesError;
  String? _vatDraftsError;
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
      } catch (_) {
        // AuthCubit yok (onizleme/test): asagidaki varsayilan gecerli.
      }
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
        for (final e in paymentMethodLabels(context.l10n).entries)
          if (_partner || (e.key != 'check' && e.key != 'promissory_note')) e
      ];

  Future<void> _loadCategories() async {
    final dir = _direction;
    if (_categoriesFor == dir) return;
    _categoriesFor = dir;
    try {
      final list = await _repo.paymentCategories(direction: dir);
      if (mounted && _direction == dir) {
        setState(() {
          _usedCategories = list;
          _categoriesError = null;
        });
      }
    } catch (e) {
      _categoriesFor = null;
      // Oneriler olmadan da yazilabilir: alan altinda ipucu + tekrar dene.
      if (mounted && _direction == dir) {
        setState(() => _categoriesError = apiErrorMessage(e));
      }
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
    final bank =
        withoutSupplierLinked(_accounts).where((a) => a['type'] == 'bank');
    if (bank.isNotEmpty &&
        (_account?['type'] != 'bank' || isSupplierLinked(_account))) {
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

  /// Secicide gosterilen hesaplar: tedarikciye bagli hesap yalniz cariden
  /// EFT/nakit tahsilatinda (logic/supplier_account.dart).
  List<Map<String, dynamic>> get _selectableAccounts => [
        for (final a in _accounts)
          if (accountSelectable(a,
              direction: _direction, partner: _partner, method: _method))
            a
      ];

  /// Gecerli secim: tur/yon/yontem degisince uygun olmayan hesap secilmemis sayilir.
  String? get _effectiveAccountId =>
      _selectableAccounts.any((a) => '${a['id']}' == _accountId)
          ? _accountId
          : null;

  /// Otomatik secimde tedarikciye bagli hesap atlanir (bilerek secilir).
  String? _defaultAccountId() {
    final plain = withoutSupplierLinked(_accounts);
    return plain.isEmpty ? null : '${plain.first['id']}';
  }

  /// Kartla tahsilat POS hesabina: taksit secimi, vade farki ve vade onizlemesi.
  /// Tedarikciye bagli POS'ta da gecerli (vade farkini biz oderiz).
  bool get _isCardPos =>
      _direction == 'in' &&
      _method == 'credit_card' &&
      _account?['type'] == 'credit_card';

  /// Elle girilen vade farki / vade (bos = tablodan).
  double? get _rateOverride =>
      _cardRateC.text.trim().isEmpty ? null : parseNum(_cardRateC.text);
  int? get _daysOverride => _cardDaysC.text.trim().isEmpty
      ? null
      : int.tryParse(_cardDaysC.text.trim());

  CardPreview? get _cardPreview => cardPreview(
        rates: _posRates,
        installments: _installments,
        accountRate: parseNum(_account?['commission_rate']) ?? 0,
        accountDays: (_account?['maturity_days'] as num?)?.toInt() ?? 0,
        amount: _amount * (_currency == 'TRY' ? 1 : _fxRate),
        date: _receivedAt,
        rateOverride: _rateOverride,
        daysOverride: _daysOverride,
      );

  /// Secili taksitin tablodaki (yoksa hesabin) orani ve vadesi: alan ipucu.
  (double, int) get _tableTerms {
    for (final r in _posRates) {
      if (r.installments == _installments) {
        return (r.commissionRate, r.maturityDays);
      }
    }
    return (
      parseNum(_account?['commission_rate']) ?? 0,
      (_account?['maturity_days'] as num?)?.toInt() ?? 0
    );
  }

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
        _posRatesError = null;
        if (!cardInstallmentOptions(rates).contains(_installments)) {
          _installments = 1;
        }
      });
    } catch (e) {
      _posRatesFor = null;
      if (mounted && _accountId == id) {
        setState(() => _posRatesError = apiErrorMessage(e));
      }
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
    for (final e in {
      'amount': _amountC,
      'fx': _fxC,
      'ref': _refC,
      'note': _noteC,
      'checkNo': _checkNoC,
      'bank': _bankC,
      'drawer': _drawerC,
      'guarantor': _guarantorC,
      'category': _categoryC,
      'base': _baseC,
      'withhold': _withholdC,
      'gross': _grossC,
    }.entries) {
      _watch(e.value, e.key);
    }
    for (final c in [
      _sgkEC,
      _unempEC,
      _incomeTaxC,
      _stampTaxC,
      _otherDedC,
      _sgkErC,
      _unempErC,
    ]) {
      _watch(c, 'gross');
    }
    _load();
  }

  /// Metin gercekten degisince formu kirli say ve alanin hatasini kaldir
  /// (secim/odak degisimi sayilmaz).
  void _watch(TextEditingController c, String field) {
    var last = c.text;
    c.addListener(() {
      if (c.text == last) return;
      last = c.text;
      _touch(field);
    });
  }

  /// Kullanici degisikligi: form kirli, [field] hatasi temizlenir.
  void _touch([String? field]) {
    if (!_ready || !mounted) return;
    final clear = field != null && _errors.containsKey(field);
    if (_dirty && !clear) return;
    setState(() {
      _dirty = true;
      if (field != null) _errors.remove(field);
    });
  }

  void _retry() {
    setState(() {
      _loading = true;
      _loadError = null;
    });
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
      } catch (_) {
        // Yalniz kendi kasasini onsecmek icin; olmazsa kullanici kasayi secer.
      }
      Map<String, double> rates = const {};
      try {
        rates = await _repo.latestRates();
      } catch (_) {
        // Kur yalniz kur alanini on doldurur; bossa kullanici elle yazar.
      }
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
        } else {
          _accountId = _defaultAccountId();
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
      _ready = true;
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = apiErrorMessage(e);
      });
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
    } catch (e) {
      // Cari secili kalir (id ile), yalniz adi gelmedi: kullaniciya soylenir.
      if (mounted) _snack(apiErrorMessage(e));
    }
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
    _cardRateC.dispose();
    _cardDaysC.dispose();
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
    _payrollCtl.dispose();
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
    // Kayda baglanmamis dosyanin temizligi en iyi caba; form zaten kapaniyor.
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
      if (mounted) {
        setState(() {
          _vatDrafts = out;
          _vatDraftsError = null;
        });
      }
    } catch (e) {
      // Taslak denetlenemedi: cift odeme riski var, kullaniciya soylenir.
      if (mounted) {
        setState(() {
          _vatDrafts = null;
          _vatDraftsError = apiErrorMessage(e);
        });
      }
    }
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
        } else {
          _accountId ??= _defaultAccountId();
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
    final l = context.l10n;
    setState(() => _copyingPayroll = true);
    try {
      final r = await _repo.list(
          filter: PaymentFilter(
              expenseKind: 'payroll', employeeId: id, status: 'cleared'),
          limit: 1);
      if (r.items.isEmpty) {
        _snack(l.paymentsFormNoPreviousPayroll);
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
      // Kopyalanan kalemler gorunsun (degisenler duzeltilecek).
      if (_kind == 'payroll') _payrollCtl.expand();
      _snack(l.paymentsFormPayrollCopied(periodText(d['period'])));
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
      // Tedarikciye bagli hesap secildiyse korunur (tedarikcinin POS'u/hesabi).
      if (method == 'credit_card' &&
          _direction == 'in' &&
          _account?['type'] != 'credit_card' &&
          !isSupplierLinked(_account)) {
        final pos = withoutSupplierLinked(_accounts)
            .where((a) => a['type'] == 'credit_card');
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

  /// Kaydin para birimi ve kuru (0 = bilinmiyor). Ciroda ikisi de senetlerin
  /// alindigi tahsilattan gelir (API ile ayni), formdaki kur kullanilmaz.
  MoneyUnit get _payUnit => _endorseMode && _picked.isNotEmpty
      ? notesUnit(_picked)
      : (currency: _currency, fx: _fxRate);

  /// Dagitilan toplam, kaydin para biriminde; her cizimde yeniden hesaplanir
  /// (tutar/kur/para birimi degisse de yazilan degerlere dokunulmaz). Dolu bir
  /// taksitin kuru bilinmiyorsa null.
  double? get _allocated => allocatedTotal(_payUnit,
      [for (final a in _allocs) a.open], [for (final a in _allocs) a.amount]);

  /// Dagitim tutari asiyorsa mesaj, yoksa null.
  String? get _allocOverflow {
    final total = _allocated;
    if (total == null || !allocationExceeds(total, _amount)) return null;
    return context.l10n.paymentsFormAllocTooHigh(
        money(total, currency: _cur), money(_amount, currency: _cur));
  }

  /// Kuru gelmeyen taksit (ya da kurlari farkli senetler) var: dagitim API'de.
  bool get _hasUnknownRate =>
      _amount > 0 &&
      (_endorseMode || _payUnit.fx > 0) &&
      _allocs.any((a) => !canConvert(_payUnit, a.unit));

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
        for (final a in _allocs) {
          _watch(a.amountC, 'alloc');
        }
        _loadingInst = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loadingInst = false);
      _snack(apiErrorMessage(e));
    }
  }

  /// Girilen tutari en eski taksitten baslayarak, taksitin para birimine
  /// cevirerek dagitir (logic/allocation_math.dart).
  void _distribute() {
    if (!_endorseMode && _fxRate <= 0) {
      setState(() => _errors['fx'] = context.l10n.paymentsFormFxRequired);
      _showFirstError('fx');
      return;
    }
    final parts =
        distributeAmount(_amount, _payUnit, [for (final a in _allocs) a.open]);
    for (var i = 0; i < parts.length; i++) {
      _allocs[i].amountC.text = parts[i] > 0 ? numToInput(parts[i]) : '';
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
      _touch(checkDue ? 'due' : null);
    }
  }

  String _iso(DateTime d) =>
      '${d.toIso8601String().split('T').first}T00:00:00Z';

  /// Alan dogrulamasi: hatalar alan altinda gosterilir, ilk hataliya kaydirilir.
  /// Hata yoksa true.
  bool _validate() {
    final l = context.l10n;
    final errs = <String, String>{};
    final category = _categoryC.text.trim();
    if (_partner && _customerId == null) {
      errs['partner'] = _direction == 'out'
          ? l.paymentsFormPickSupplier
          : l.paymentsFormPickCustomer;
    }
    if (_kind == 'income' && category.isEmpty) {
      errs['category'] = l.paymentsFormIncomeCategoryRequired;
    }
    if (_kind == 'expense') {
      if (category.isEmpty) {
        errs['category'] = l.paymentsFormExpenseCategoryRequired;
      }
      if (_num(_baseC) <= 0) {
        errs['base'] = l.paymentsFormBaseRequired;
      } else if (_expenseTotal.total <= 0) {
        errs['withhold'] = l.paymentsFormWithholdingTooHigh;
      }
    }
    if (_kind == 'payroll') {
      if (_employeeId == null) errs['employee'] = l.paymentsFormPickEmployee;
      if (_num(_grossC) <= 0) {
        errs['gross'] = l.paymentsFormGrossRequired;
      } else if (_payrollNet <= 0) {
        errs['gross'] = l.paymentsFormDeductionsTooHigh;
      }
    }
    if (!_endorseMode &&
        _kind != 'expense' &&
        _kind != 'payroll' &&
        _amount <= 0) {
      errs['amount'] = l.paymentsFormAmountRequired;
    }
    if (!_endorseMode && _currency != 'TRY' && _fxRate <= 0) {
      errs['fx'] = l.paymentsFormFxRequired;
    }
    final overflow = _allocOverflow;
    if (overflow != null) errs['alloc'] = overflow;
    if (_expense && _effectiveAccountId == null) {
      errs['account'] = l.paymentsFormPickAccount;
    }
    if (_isCardPos && _cardRateC.text.trim().isNotEmpty) {
      final r = _rateOverride;
      if (r == null || r < 0 || r >= 100) {
        errs['cardRate'] = l.paymentsFormCardRateRange;
      }
    }
    if (_isCardPos && _cardDaysC.text.trim().isNotEmpty) {
      final d = _daysOverride;
      if (d == null || d < 0 || d > 365) {
        errs['cardDays'] = l.paymentsFormCardDaysRange;
      }
    }
    if (_isNote && !_endorseMode && _checkDue == null) {
      errs['due'] = l.paymentsFormPickDue;
    }
    if (_endorseMode && _picked.isEmpty) {
      errs['notes'] = _method == 'check'
          ? l.paymentsFormPickPortfolioCheck
          : l.paymentsFormPickPortfolioNote;
    }
    setState(() => _errors
      ..clear()
      ..addAll(errs));
    if (errs.isEmpty) return true;
    _showFirstError(errs.keys.first);
    return false;
  }

  /// Hatali alana kaydirir; alan ekranda degilse hatayi SnackBar'da gosterir.
  void _showFirstError(String field) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final ctx = _fieldKeys[field]?.currentContext;
      if (ctx != null) {
        Scrollable.ensureVisible(ctx,
            alignment: 0.1, duration: const Duration(milliseconds: 250));
      } else {
        _snack(_errors[field] ?? '');
      }
    });
  }

  Future<void> _submit() async {
    if (!_validate()) return;
    final category = _categoryC.text.trim();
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
      if (_effectiveAccountId != null && !_isNote)
        'target_account_id': _effectiveAccountId,
      'received_at': _iso(_receivedAt),
      if (_refC.text.trim().isNotEmpty) 'reference_no': _refC.text.trim(),
      if (_invoiceFiles.isNotEmpty) 'attachments': _invoiceFiles,
      if (_noteC.text.trim().isNotEmpty) 'note': _noteC.text.trim(),
      if (allocations.isNotEmpty) 'allocations': allocations,
      if (_isCardPos) 'card_installments': _installments,
      if (_isCardPos && _rateOverride != null)
        'card_commission_rate': _rateOverride,
      if (_isCardPos && _daysOverride != null)
        'card_maturity_days': _daysOverride,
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
      // Kayit tamam: onaysiz cik. Formu acan sayfaya (siparis, partner, takip)
      // sonucla don; dogrudan acildiysa listeye git.
      setState(() => _dirty = false);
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

  /// Formdan cik: kirliyse onay sorar; formu acan sayfaya, yoksa listeye.
  /// (Koruma bu State'in altinda oldugundan onay burada sorulur.)
  Future<void> _leave() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    setState(() => _dirty = false);
    await UnsavedChangesGuard.leave(context,
        force: true, fallback: () => context.goPayments());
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
    if (_loadError != null) {
      final err = Padding(
        padding: const EdgeInsets.all(24),
        child: HanioError(message: _loadError, onRetry: _retry),
      );
      return isWide(context)
          ? Material(type: MaterialType.transparency, child: err)
          : Scaffold(body: err);
    }
    final content = Column(children: [
      Expanded(child: _formList(context)),
      _footer(context),
    ]);
    if (isWide(context)) {
      // Kabuk disinda da (test/onizleme) alanlar Material bulsun.
      return UnsavedChangesGuard(
        dirty: _dirty,
        child: Material(
          type: MaterialType.transparency,
          child:
              Column(children: [_webHeader(context), Expanded(child: content)]),
        ),
      );
    }
    return UnsavedChangesGuard(
      dirty: _dirty,
      child: Scaffold(body: content),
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
                  ? context.l10n.paymentsFormTitleExpense((kindLabels[_kind] ??
                          context.l10n.paymentsFormKindFallback)
                      .toLowerCase())
                  : _direction == 'out'
                      ? context.l10n.paymentsFormTitleOut
                      : context.l10n.paymentsFormTitleIn,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.kpi),
        ),
        IconButton(
          tooltip: context.l10n.commonCancelForm,
          icon: Icon(Icons.close, color: p.ink2),
          onPressed: _leave,
        ),
      ]),
    );
  }

  // ---- ortak stil yardimcilari (tasarim input stili) ----

  Widget _sectionLabel(String t) {
    return Text(trUpper(t),
        style: context.type.caption.copyWith(
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
        ));
  }

  Widget _fieldLabel(String t) {
    return Text(t, style: context.type.label);
  }

  /// Etiketli alan. [field]: hata kaydirma hedefi; [showError]: alan kendi
  /// errorText'ini gostermiyorsa (secici, tarih) hata altta yazilir.
  /// [info]: etiketin yaninda (i) aciklamasi.
  Widget _labeled(String label, Widget child,
      {String? field, bool showError = false, String? info}) {
    final col = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (info == null)
          _fieldLabel(label)
        else
          Row(children: [
            Flexible(child: _fieldLabel(label)),
            InfoTip(info, size: 15),
          ]),
        SizedBox(height: info == null ? 6 : 0),
        child,
        if (showError && field != null) _errLine(field),
      ],
    );
    return field == null ? col : KeyedSubtree(key: _fk(field), child: col);
  }

  /// Alan altindaki hata satiri (TextField disindaki alanlar icin).
  Widget _errLine(String field) => _errText(_errors[field]);

  Widget _errText(String? e) {
    if (e == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 6, left: 4),
      child: Text(e,
          style: context.type.caption.copyWith(color: context.palette.danger)),
    );
  }

  InputDecoration _dec({String? hint, String? error}) {
    final p = context.palette;
    return InputDecoration(
      hintText: hint,
      errorText: error,
      errorMaxLines: 3,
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
      child: Semantics(
        button: true,
        selected: selected,
        child: Material(
          color: selected ? p.primary : p.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(11),
            side: BorderSide(color: selected ? p.primary : p.line2),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: () {
              onTap();
              _touch();
            },
            child: Container(
              constraints: const BoxConstraints(minHeight: 48),
              padding: const EdgeInsets.symmetric(vertical: 12),
              child:
                  Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                Icon(icon, size: 16, color: selected ? p.onPrimary : p.ink2),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: context.type.bodySm.copyWith(
                        fontWeight: FontWeight.w800,
                        color: selected ? p.onPrimary : p.ink2,
                      )),
                ),
              ]),
            ),
          ),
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
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: selected ? p.primary : p.surface,
        shape: StadiumBorder(
            side: BorderSide(color: selected ? p.primary : p.line2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () {
            onTap();
            _touch();
          },
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.center,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
            child: Text(label,
                style: context.type.bodySm.copyWith(
                  fontWeight: FontWeight.w800,
                  color: selected ? p.onPrimary : p.ink2,
                )),
          ),
        ),
      ),
    );
  }

  Widget _dateField(String text, VoidCallback onTap, {bool error = false}) {
    final p = context.palette;
    return Semantics(
      button: true,
      child: Material(
        color: p.surfaceAlt,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(11),
          side: BorderSide(color: error ? p.danger : p.line2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 46),
            padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
            child: Row(children: [
              Expanded(child: Text(text, style: context.type.body)),
              Icon(Icons.calendar_today_outlined, size: 18, color: p.ink3),
            ]),
          ),
        ),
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
                    ? context.l10n.paymentsFormAllocated(_allocated == null
                        ? '—'
                        : money(_allocated, currency: _cur))
                    : _expense
                        ? context.l10n.paymentsFormOutOfCash
                        : context.l10n.paymentsAmountLabel,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: context.type.caption),
            const SizedBox(height: 2),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(money(_amount, currency: _cur),
                  style: context.type.kpi.copyWith(color: p.primaryInk)),
            ),
          ]),
        ),
        const SizedBox(width: 12),
        OutlinedButton(
          key: const ValueKey('form-cancel'),
          onPressed: _leave,
          style: OutlinedButton.styleFrom(
            foregroundColor: p.ink2,
            side: BorderSide(color: p.line2),
            backgroundColor: p.surfaceAlt,
            minimumSize: const Size(0, 48),
            padding: const EdgeInsets.symmetric(horizontal: 18),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            textStyle: context.type.button,
          ),
          child: Text(context.l10n.commonCancelForm),
        ),
        const SizedBox(width: 8),
        FilledButton(
          onPressed: _submitting ? null : _submit,
          child: _submitting
              ? const SizedBox(
                  height: 20,
                  width: 20,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : Text(context.l10n.commonSave),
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
                    label: context.l10n.paymentsChipIn,
                    selected: _direction == 'in',
                    onTap: () => _setMode(direction: 'in'),
                  ),
                  const SizedBox(width: 8),
                  _segChip(
                    icon: Icons.north_east,
                    label: context.l10n.paymentsChipOut,
                    selected: _direction == 'out',
                    onTap: () => _setMode(direction: 'out'),
                  ),
                ]),
                const SizedBox(height: 14),

                // Tur: cari / gelir / gider / maas / vergi
                _labeled(
                  _direction == 'out'
                      ? context.l10n.paymentsFormKindOut
                      : context.l10n.paymentsFormKindIn,
                  Wrap(spacing: 8, runSpacing: 8, children: [
                    for (final k in _kinds)
                      _pill(
                          label: k == 'partner'
                              ? (_direction == 'out'
                                  ? context.l10n.paymentsFormKindSupplier
                                  : context.l10n.paymentsInfoCustomer)
                              : kindLabels[k]!,
                          selected: _kind == k,
                          onTap: () => _setKind(k)),
                  ]),
                ),
                const SizedBox(height: 14),

                // Partner
                if (_partner) ...[
                  _labeled(
                    _direction == 'out'
                        ? context.l10n.paymentsInfoSupplier
                        : context.l10n.paymentsInfoCustomer,
                    PartnerPickerField(
                      key: ValueKey('partner-$_direction'),
                      name: _customerName,
                      title: _direction == 'out'
                          ? context.l10n.paymentsFormPickSupplier
                          : context.l10n.paymentsFormPickCustomer,
                      search: (q) => _repo.searchPartners(
                          q: q,
                          role: _direction == 'out' ? 'supplier' : 'customer'),
                      onPicked: (m) {
                        _onCustomer('${m['id']}', name: '${m['name'] ?? ''}');
                        _touch('partner');
                      },
                    ),
                    field: 'partner',
                    showError: true,
                  ),
                  const SizedBox(height: 12),
                ],

                if (_kind == 'income') ...[
                  _categoryField(defaultIncomeCategories,
                      context.l10n.paymentsFormIncomeCategory),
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
                      context.l10n.paymentsAmountLabel,
                      _readOnlyBox(
                          money(_amount, currency: _cur),
                          _method == 'check'
                              ? context.l10n.paymentsFormSelectedChecksTotal
                              : context.l10n.paymentsFormSelectedNotesTotal))
                else
                  _labeled(
                      context.l10n.paymentsAmountLabel,
                      _numField(_amountC, context.l10n.paymentsAmountLabel,
                          error: _errors['amount'],
                          action: _currency == 'TRY'
                              ? TextInputAction.done
                              : TextInputAction.next),
                      field: 'amount'),
                const SizedBox(height: 12),

                // Doviz cipleri
                if (!_endorseMode)
                  _labeled(
                    context.l10n.paymentsFormCurrency,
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
                      context.l10n.paymentsFormFxLabel(_currency),
                      _numField(_fxC, context.l10n.paymentsFormFxHint,
                          error: _errors['fx'], action: TextInputAction.done),
                      field: 'fx'),
                  if (_fxRate > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                          context.l10n.paymentsFormTryEquivalent(
                              money(_amount * _fxRate, currency: 'TRY')),
                          style: context.type.caption),
                    ),
                ],

                // Acik taksitler / dagitim (yalniz cari): tutarin hemen altinda.
                if (_partner) ..._allocSection(),
                const SizedBox(height: 14),

                // Yontem cipleri
                _sectionLabel(context.l10n.paymentsFilterMethod),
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
                      ? (_method == 'check'
                          ? context.l10n.paymentsFormEndorseInfoCheck
                          : context.l10n.paymentsFormEndorseInfoNote)
                      : (_method == 'check'
                          ? context.l10n.paymentsFormPortfolioInfoCheck
                          : context.l10n.paymentsFormPortfolioInfoNote))
                else
                  _labeled(
                    context.l10n.paymentsInfoAccount,
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        DropdownButtonFormField<String>(
                          // Hesap programla degisince (Kart -> POS) alan da yenilensin.
                          key: ValueKey('account-$_effectiveAccountId'),
                          initialValue: _effectiveAccountId,
                          isExpanded: true,
                          decoration: _dec(
                              hint: context.l10n.paymentsFilterNotSelected,
                              error: _errors['account']),
                          items: [
                            DropdownMenuItem(
                                value: null,
                                child: Text(
                                    context.l10n.paymentsFilterNotSelected)),
                            for (final a in _selectableAccounts)
                              DropdownMenuItem(
                                  value: a['id'].toString(),
                                  child: Text((a['name'] ?? '').toString(),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis)),
                          ],
                          onChanged: (v) {
                            setState(() => _accountId = v);
                            _touch('account');
                            _loadPosRates();
                          },
                        ),
                        if (isSupplierLinked(_account) &&
                            _effectiveAccountId != null)
                          Padding(
                            key: const ValueKey('supplier-account-info'),
                            padding: const EdgeInsets.only(top: 8),
                            child: _infoBox(context.l10n
                                .paymentsSupplierAccFormInfo(
                                    supplierNameOf(_account!))),
                          ),
                        if (_accounts.isEmpty)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Row(children: [
                              Expanded(
                                child: Text(context.l10n.paymentsFormNoAccounts,
                                    style: context.type.label
                                        .copyWith(color: p.ink3)),
                              ),
                              TextButton.icon(
                                key: const ValueKey('form-add-account'),
                                onPressed: _addAccount,
                                icon: const Icon(Icons.add, size: 18),
                                label: Text(context.l10n.paymentsCashAdd),
                              ),
                            ]),
                          ),
                      ],
                    ),
                    field: 'account',
                  ),
                if (_isCardPos) ...[
                  const SizedBox(height: 12),
                  _cardSection(),
                ],
                const SizedBox(height: 12),

                // Tarih
                _labeled(context.l10n.paymentsDateLabel,
                    _dateField(dayText(_receivedAt), () => _pickDate(false))),

                // Cek/Senet: tahsilatta bilgiler + belgeler, odemede portfoyden secim
                if (_isNote && !_endorseMode) ..._noteFields(),
                if (_endorseMode) ..._portfolioPicker(),
                const SizedBox(height: 8),

                // Referans, not ve fatura: katlanir "Ek bilgiler" (doluysa acik).
                _extraSection(),
              ],
            ));
  }

  /// Referans no, not ve fatura / belge: istege bagli alanlar katlanir.
  Widget _extraSection() {
    final filled = [
      if (_refC.text.trim().isNotEmpty) context.l10n.paymentsFormExtraRef,
      if (_noteC.text.trim().isNotEmpty) context.l10n.paymentsFormExtraNote,
      if (_invoiceFiles.isNotEmpty)
        context.l10n.paymentsFormExtraFiles(_invoiceFiles.length),
    ];
    return Theme(
      data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
      child: Material(
          type: MaterialType.transparency,
          child: ExpansionTile(
            key: const ValueKey('extra-info'),
            tilePadding: EdgeInsets.zero,
            childrenPadding: const EdgeInsets.only(bottom: 8),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            initiallyExpanded: filled.isNotEmpty,
            maintainState: true,
            title: _sectionLabel(context.l10n.paymentsFormExtraTitle),
            subtitle: Text(
                filled.isEmpty
                    ? context.l10n.paymentsFormExtraEmpty
                    : context.l10n.paymentsFormExtraFilled(filled.join(', ')),
                style: context.type.caption),
            children: [
              _labeled(
                  context.l10n.paymentsFormRefLabel,
                  TextField(
                      controller: _refC,
                      textInputAction: TextInputAction.next,
                      decoration:
                          _dec(hint: context.l10n.paymentsFormRefHint))),
              const SizedBox(height: 12),
              _labeled(
                  context.l10n.paymentsInfoNote,
                  TextField(
                      controller: _noteC,
                      maxLines: 3,
                      textInputAction: TextInputAction.newline,
                      decoration: _dec())),
              const SizedBox(height: 12),
              // Fatura / belge: kamera, galeri ya da PDF (istege bagli).
              _labeled(
                context.l10n.paymentsFormInvoiceLabel,
                CheckAttachmentsField(
                  key: const ValueKey('invoice-files'),
                  files: _invoiceFiles,
                  upload: _repo.uploadInvoice,
                  onAdded: (f) async {
                    setState(() => _invoiceFiles.add(f));
                    _touch();
                  },
                  onRemove: (f) async {
                    setState(() => _invoiceFiles.remove(f));
                    _discard(f);
                  },
                ),
              ),
            ],
          )),
    );
  }

  /// Acik taksitler ve dagitim (cari kayitlarda tutarin altinda).
  List<Widget> _allocSection() => [
        const SizedBox(height: 20),
        KeyedSubtree(
          key: _fk('alloc'),
          child: Row(children: [
            Expanded(
                child:
                    _sectionLabel(context.l10n.paymentsFormOpenInstallments)),
            if (_allocs.isNotEmpty)
              TextButton.icon(
                onPressed: _distribute,
                icon: const Icon(Icons.auto_fix_high, size: 18),
                label: Text(context.l10n.paymentsFormDistribute),
              ),
          ]),
        ),
        // Canli: tutar, kur ya da para birimi degisince kendiliginden guncellenir.
        if (_amount > 0) _errText(_allocOverflow),
        if (_hasUnknownRate) ...[
          const SizedBox(height: 8),
          KeyedSubtree(
              key: const ValueKey('alloc-unknown-rate'),
              child: _hintBox(context.l10n.paymentsFormAllocUnknownRate)),
        ],
        const SizedBox(height: 8),
        _autoSwitch(),
        const SizedBox(height: 4),
        if (_customerId == null)
          _hintBox(_direction == 'out'
              ? context.l10n.paymentsFormPickSupplierFirst
              : context.l10n.paymentsFormPickCustomerFirst)
        else if (_loadingInst)
          const Padding(
              padding: EdgeInsets.all(8), child: LinearProgressIndicator())
        else if (_allocs.isEmpty)
          _hintBox(context.l10n.paymentsFormNoInstallments)
        else
          for (final a in _allocs) _allocCard(a),
      ];

  // ---- gider / maas / vergi alanlari ----

  /// Serbest kategori + oneriler (dokununca doldurur).
  /// Serbest kategori + urun formundaki gibi otomatik tamamlama: once sirketin
  /// kullandigi kategoriler (GET /payments/categories), sonra varsayilanlar.
  Widget _categoryField(List<String> defaults, String label) => _labeled(
        label,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          CategoryField(
            key: ValueKey('expense-category-$_direction'),
            controller: _categoryC,
            categories: [..._usedCategories, ...defaults],
            decoration: _dec(
                hint: context.l10n.paymentsFormCategoryHint(defaults.first),
                error: _errors['category']),
            textInputAction: TextInputAction.next,
          ),
          if (_categoriesError != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: InlineRetry(
                key: const ValueKey('categories-error'),
                dense: true,
                message: context.l10n.paymentsFormCategoriesError,
                onRetry: _loadCategories,
              ),
            ),
        ]),
        field: 'category',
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

  Widget _money(String label, TextEditingController c,
          {Key? key, String? field, String? info}) =>
      _labeled(
          label,
          TextField(
            key: key,
            controller: c,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            textInputAction: TextInputAction.next,
            inputFormatters: [ThousandsInputFormatter()],
            decoration:
                _dec(hint: '0', error: field == null ? null : _errors[field]),
            onChanged: (_) => setState(() {}),
          ),
          field: field,
          info: info);

  Widget _periodField() => _labeled(
        context.l10n.paymentsPeriod,
        DropdownButtonFormField<DateTime>(
          key: ValueKey('period-$_kind'),
          initialValue: _period,
          isExpanded: true,
          decoration: _dec(),
          items: [
            for (final d in {...periodOptions(DateTime.now()), _period})
              DropdownMenuItem(value: d, child: Text(periodLabel(d))),
          ],
          onChanged: (v) {
            setState(() => _period = v ?? _period);
            _touch();
          },
        ),
      );

  List<Widget> _expenseFields() {
    final t = _expenseTotal;
    return [
      _categoryField(
          defaultExpenseCategories, context.l10n.paymentsFormExpenseCategory),
      const SizedBox(height: 12),
      _money(context.l10n.paymentsFormBaseAmount, _baseC,
          key: const ValueKey('expense-base'), field: 'base'),
      const SizedBox(height: 12),
      _labeled(
        context.l10n.paymentsFormVatRate,
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final r in vatRateOptions)
            _pill(
                label: '%${rateText(r)}',
                selected: _vatRate == r,
                onTap: () => setState(() => _vatRate = r)),
        ]),
      ),
      const SizedBox(height: 12),
      _money(context.l10n.paymentsFormWithholding, _withholdC,
          key: const ValueKey('expense-withholding'),
          field: 'withhold',
          info: PaymentTerms.withholding(context)),
      const SizedBox(height: 12),
      _labeled(
        context.l10n.paymentsFormPayable,
        _readOnlyBox(
            money(t.total, currency: _currency),
            context.l10n.paymentsFormExpenseSummary(
                money(t.vat, currency: _currency),
                _num(_withholdC) > 0
                    ? context.l10n.paymentsFormExpenseWithholdingPart(
                        money(_num(_withholdC), currency: _currency))
                    : '')),
      ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _payrollFields() {
    final net = _payrollNet;
    final gross = _num(_grossC);
    final cost = employerCost(
        gross: gross,
        sgkEmployer: _num(_sgkErC),
        unemploymentEmployer: _num(_unempErC));
    final deductions = gross - net;
    final employer = cost - gross;
    return [
      _pair(
        _labeled(
          context.l10n.paymentsPayrollEmployee,
          DropdownButtonFormField<String>(
            key: const ValueKey('payroll-employee'),
            initialValue: _employeeId,
            isExpanded: true,
            decoration: _dec(
                hint: context.l10n.paymentsFormPick,
                error: _errors['employee']),
            items: [
              for (final u in _users)
                DropdownMenuItem(
                    value: '${u['id']}',
                    child: Text('${u['name'] ?? u['email'] ?? ''}',
                        maxLines: 1, overflow: TextOverflow.ellipsis)),
            ],
            onChanged: (v) {
              setState(() => _employeeId = v);
              _touch('employee');
            },
          ),
          field: 'employee',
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
            label: Text(context.l10n.paymentsFormCopyPayroll),
          ),
        ),
      const SizedBox(height: 12),
      _money(context.l10n.paymentsPayrollGross, _grossC,
          key: const ValueKey('payroll-gross'), field: 'gross'),
      const SizedBox(height: 8),
      // Kesinti ve isveren kalemleri katlanir; ozet ve net her zaman gorunur.
      Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: Material(
            type: MaterialType.transparency,
            child: ExpansionTile(
              key: const ValueKey('payroll-items'),
              controller: _payrollCtl,
              tilePadding: EdgeInsets.zero,
              childrenPadding: const EdgeInsets.only(bottom: 8),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              maintainState: true,
              title: _sectionLabel(context.l10n.paymentsFormPayrollItems),
              subtitle: Text(
                  context.l10n.paymentsFormPayrollItemsSummary(
                      money(deductions, currency: _currency),
                      money(employer, currency: _currency)),
                  style: context.type.caption),
              children: [
                _sectionLabel(context.l10n.paymentsFormEmployeeDeductions),
                const SizedBox(height: 8),
                _pair(
                    _money(context.l10n.paymentsFormSgkEmployee, _sgkEC),
                    _money(
                        context.l10n.paymentsPayrollUnempEmployee, _unempEC)),
                const SizedBox(height: 12),
                _pair(
                    _money(context.l10n.paymentsPayrollIncomeTax, _incomeTaxC,
                        key: const ValueKey('payroll-income-tax')),
                    _money(context.l10n.paymentsPayrollStampTax, _stampTaxC)),
                const SizedBox(height: 12),
                _money(context.l10n.paymentsFormOtherDeduction, _otherDedC),
                const SizedBox(height: 14),
                _sectionLabel(context.l10n.paymentsFormEmployerShare),
                const SizedBox(height: 8),
                _pair(
                    _money(context.l10n.paymentsFormSgkEmployer, _sgkErC),
                    _money(
                        context.l10n.paymentsPayrollUnempEmployer, _unempErC)),
              ],
            )),
      ),
      const SizedBox(height: 4),
      _labeled(
        context.l10n.paymentsFormNetPayable,
        _readOnlyBox(
            money(net, currency: _currency),
            context.l10n.paymentsFormEmployerCostNote(
                money(cost, currency: _currency))),
        info: PaymentTerms.accrual(context),
      ),
      const SizedBox(height: 12),
    ];
  }

  List<Widget> _taxFields() => [
        _labeled(
          context.l10n.paymentsFormTaxType,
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
    if (d == null && _vatDraftsError != null) {
      return [
        InlineRetry(
          key: const ValueKey('vat-drafts-error'),
          message: context.l10n.paymentsFormVatDraftsError('$_vatDraftsError'),
          onRetry: _loadVatDrafts,
        ),
        const SizedBox(height: 12),
      ];
    }
    if (d == null) {
      return [
        _hintBox(context.l10n.paymentsFormVatAutoHint),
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
              context.l10n.paymentsFormVatDraftExists(
                  periodLabel(_period), money(rem, currency: 'TRY')),
              style: context.type.bodySm.copyWith(
                fontWeight: FontWeight.w700,
                color: p.onSurface,
              )),
          const SizedBox(height: 4),
          Text(context.l10n.paymentsFormVatDraftHint,
              style: context.type.label),
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const ValueKey('vat-draft-open'),
            onPressed: () => _openVatDraft('${d['draft_id']}'),
            icon: const Icon(Icons.task_alt, size: 18),
            label: Text(context.l10n.paymentsFormVatDraftOpen),
          ),
        ]),
      ),
      const SizedBox(height: 12),
    ];
  }

  /// Taslaga gec: form kirliyse (girilen bilgiler ve yuklenen faturalar
  /// kaybolur) once onay sorulur.
  Future<void> _openVatDraft(String id) async {
    if (_dirty &&
        !await confirmAction(context,
            title: context.l10n.paymentsFormLeaveTitle,
            message: _invoiceFiles.isEmpty
                ? context.l10n.paymentsFormLeaveToDraft
                : context.l10n.paymentsFormLeaveToDraftFiles,
            confirmLabel: context.l10n.paymentsFormOpenDraft)) {
      return;
    }
    if (!mounted) return;
    setState(() => _dirty = false);
    context.goPaymentDetail(id);
  }

  List<Widget> _noteFields() {
    final senet = _method == 'promissory_note';
    return [
      const SizedBox(height: 20),
      _sectionLabel(senet
          ? context.l10n.paymentsCheckKindNote
          : context.l10n.paymentsCheckKindCheck),
      const SizedBox(height: 10),
      _labeled(
          senet
              ? context.l10n.paymentsFormNoteNo
              : context.l10n.paymentsFormCheckNo,
          _text(_checkNoC)),
      const SizedBox(height: 12),
      if (senet)
        _pair(
            _labeled(context.l10n.paymentsCheckDebtor, _text(_drawerC)),
            _labeled(
                context.l10n.paymentsFormGuarantorOptional, _text(_guarantorC)))
      else
        _pair(_labeled(context.l10n.paymentsCheckBank, _text(_bankC)),
            _labeled(context.l10n.paymentsCheckDrawer, _text(_drawerC))),
      const SizedBox(height: 12),
      _labeled(
        context.l10n.paymentsCheckDueLabel,
        _dateField(
          _checkDue == null
              ? context.l10n.paymentsFilterNotSelected
              : dayText(_checkDue),
          () => _pickDate(true),
          error: _errors['due'] != null,
        ),
        field: 'due',
        showError: true,
      ),
      const SizedBox(height: 14),
      _labeled(
        context.l10n.paymentsFormNoteFiles,
        CheckAttachmentsField(
          files: _files,
          upload: _repo.uploadFile,
          onAdded: (f) async {
            setState(() => _files.add(f));
            _touch();
          },
          onRemove: (f) async => setState(() => _files.remove(f)),
        ),
      ),
    ];
  }

  List<Widget> _portfolioPicker() {
    final p = context.palette;
    return [
      const SizedBox(height: 20),
      Row(key: _fk('notes'), children: [
        Expanded(child: _sectionLabel(context.l10n.paymentsFormFromPortfolio)),
        if (_selectedNotes.isNotEmpty)
          Text(context.l10n.paymentsFormSelectedCount(_selectedNotes.length),
              style: context.type.label.copyWith(color: p.primaryInk)),
      ]),
      _errLine('notes'),
      const SizedBox(height: 8),
      if (_loadingNotes)
        const Padding(
            padding: EdgeInsets.all(8), child: LinearProgressIndicator())
      else if (_endorsable.isEmpty)
        _hintBox(_method == 'check'
            ? context.l10n.paymentsFormNoPortfolioChecks
            : context.l10n.paymentsFormNoPortfolioNotes)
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
        onTap: () {
          setState(
              () => on ? _selectedNotes.remove(id) : _selectedNotes.add(id));
          _touch('notes');
        },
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
              onChanged: (v) {
                setState(() => v == true
                    ? _selectedNotes.add(id)
                    : _selectedNotes.remove(id));
                _touch('notes');
              },
            ),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                        no.isEmpty
                            ? (from.isEmpty
                                ? context.l10n.paymentsCheckKindNote
                                : from)
                            : no,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: context.type.body
                            .copyWith(fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(
                      [
                        if (no.isNotEmpty && from.isNotEmpty) from,
                        context.l10n.paymentsFormNoteDue(
                            due, days == null ? '' : ' · ${dueText(days)}'),
                        if (files > 0)
                          context.l10n.paymentsFormNoteFilesCount(files)
                      ].join(' · '),
                      style: context.type.caption,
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
                    style: context.type.body
                        .copyWith(fontWeight: FontWeight.w800)),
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
        Text(value, style: context.type.title),
        Text(hint, style: context.type.caption),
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
                style: context.type.label.copyWith(color: p.primaryInk))),
      ]),
    );
  }

  /// Taksit cipleri + komisyon, net ve hesaba gecis gunu onizlemesi.
  Widget _cardSection() {
    final p = context.palette;
    final pv = _cardPreview;
    return _labeled(
      context.l10n.paymentsFormInstallment,
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final n in cardInstallmentOptions(_posRates))
            _pill(
              label: installmentLabel(n),
              selected: _installments == n,
              // Taksit degisince elle girilen oran/vade sifirlanir (tablodan gelir).
              onTap: () => setState(() {
                _installments = n;
                _cardRateC.clear();
                _cardDaysC.clear();
              }),
            ),
        ]),
        const SizedBox(height: 10),
        // Vade farki ve vade: tablodan gelir, bu tahsilat icin degistirilebilir.
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
            child: TextField(
              key: const ValueKey('card-rate'),
              controller: _cardRateC,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              textInputAction: TextInputAction.next,
              onChanged: (_) => setState(() => _errors.remove('cardRate')),
              decoration: InputDecoration(
                labelText: context.l10n.paymentsFormCardRate,
                hintText: rateText(_tableTerms.$1),
                suffixText: '%',
                errorText: _errors['cardRate'],
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              key: const ValueKey('card-days'),
              controller: _cardDaysC,
              keyboardType: TextInputType.number,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              onChanged: (_) => setState(() => _errors.remove('cardDays')),
              decoration: InputDecoration(
                labelText: context.l10n.paymentsFormCardDays,
                hintText: '${_tableTerms.$2}',
                suffixText: context.l10n.paymentsDaySuffix,
                errorText: _errors['cardDays'],
              ),
            ),
          ),
        ]),
        const SizedBox(height: 8),
        if (pv == null)
          _hintBox(context.l10n.paymentsFormInstallmentNotDefined)
        else
          Container(
            key: const ValueKey('card-preview'),
            width: double.infinity,
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
                color: p.surfaceAlt, borderRadius: BorderRadius.circular(12)),
            child: Text(
              isSupplierLinked(_account)
                  // Tedarikci POS'u: fark bizden, tedarikciye net.
                  ? context.l10n.paymentsFormCardPreviewSupplier(
                      rateText(pv.rate),
                      money(pv.commission, currency: 'TRY'),
                      money(pv.net, currency: 'TRY'),
                      supplierNameOf(_account!))
                  : context.l10n.paymentsFormCardPreview(
                      rateText(pv.rate),
                      money(pv.commission, currency: 'TRY'),
                      money(pv.net, currency: 'TRY'),
                      checkDate(pv.valueDate.toIso8601String())),
              style: context.type.bodySm.copyWith(height: 1.4),
            ),
          ),
        if (_posRatesError != null)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: InlineRetry(
              key: const ValueKey('pos-rates-error'),
              message:
                  context.l10n.paymentsFormPosRatesError('$_posRatesError'),
              onRetry: _loadPosRates,
            ),
          )
        else if (_posRates.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(context.l10n.paymentsFormNoPosRates,
                style: context.type.caption),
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
          style: context.type.bodySm.copyWith(color: p.ink3)),
    );
  }

  Widget _numField(TextEditingController c, String hint,
          {String? error, TextInputAction action = TextInputAction.next}) =>
      TextField(
        controller: c,
        keyboardType: const TextInputType.numberWithOptions(decimal: true),
        textInputAction: action,
        inputFormatters: [ThousandsInputFormatter()],
        decoration: _dec(hint: hint, error: error),
        onChanged: (_) => setState(() {}),
      );

  /// Tek satir metin alani (sonraki alana gecer).
  Widget _text(TextEditingController c) => TextField(
      controller: c, textInputAction: TextInputAction.next, decoration: _dec());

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
      child: LayoutBuilder(builder: (context, box) {
        final info =
            Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              context.l10n.paymentsAllocRowTitle(
                  code.isEmpty ? context.l10n.paymentsOrderFallback : code,
                  '${a.inst['seq'] ?? ''}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: context.type.body.copyWith(fontWeight: FontWeight.w800)),
          const SizedBox(height: 3),
          Text(
              context.l10n.paymentsFormAllocDue(
                  due, money(a.remaining, currency: a.currency)),
              style: context.type.caption),
        ]);
        // Dagitim tutari taksitin para birimindedir.
        final field = _numField(
            a.amountC, context.l10n.paymentsFormAllocToInstallment(a.currency));
        // Dar ekranda alan alta iner (ipucu kesilmesin).
        if (box.maxWidth < 420) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [info, const SizedBox(height: 8), field]);
        }
        return Row(children: [
          Expanded(child: info),
          const SizedBox(width: 10),
          SizedBox(width: 180, child: field),
        ]);
      }),
    );
  }

  /// "Kalani otomatik dagit": secilen dagitimlardan arta kalan tutar API'de
  /// carinin acik taksitlerine en eski vadeden baslayarak baglanir.
  Widget _autoSwitch() {
    final p = context.palette;
    return Material(
        type: MaterialType.transparency,
        child: SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          dense: true,
          value: _autoAllocate,
          onChanged: (v) {
            setState(() => _autoAllocate = v);
            _touch();
          },
          title: Text(context.l10n.paymentsFormAutoAllocate,
              style: context.type.bodySm.copyWith(
                fontWeight: FontWeight.w700,
                color: p.onSurface,
              )),
          subtitle: Text(
              _autoAllocate
                  ? context.l10n.paymentsFormAutoAllocateOn
                  : context.l10n.paymentsFormAutoAllocateOff,
              style: context.type.caption),
        ));
  }
}
