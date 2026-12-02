import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/location_picker.dart';
import '../../../core/widgets/unsaved_changes_guard.dart';
import '../data/partner_repository.dart';
import '../partners_module.dart';
import 'widgets/partner_visuals.dart';
import '../../../l10n/l10n.dart';

/// Partner formu — tasarim prototipindeki "Yeni Partner" ekrani.
///
/// Prototip mantigi: form MINIMUM alanla acilir (logo, firma adi, yetkili,
/// musteri/tedarikci anahtarlari, bir iletisim satiri). Diger her sey
/// "Daha fazla alan ekle" cipleriyle acilan opsiyonel bloklardir.
class PartnerFormPage extends StatefulWidget {
  const PartnerFormPage({super.key, this.id});
  final String? id; // null = yeni

  @override
  State<PartnerFormPage> createState() => _PartnerFormPageState();
}

// --------------------------------------------------------------------------
// İletişim satiri tipleri (prototip: CT sabiti)
// --------------------------------------------------------------------------
enum _ContactType { phone, mail, whatsapp, web }

extension _ContactTypeX on _ContactType {
  String get field => switch (this) {
        _ContactType.phone => 'phone',
        _ContactType.mail => 'email',
        _ContactType.whatsapp => 'whatsapp',
        _ContactType.web => 'website',
      };

  String label(AppLocalizations l) => switch (this) {
        _ContactType.phone => l.partnersInfoPhone,
        _ContactType.mail => l.partnersInfoEmail,
        _ContactType.whatsapp => l.partnersInfoWhatsapp,
        _ContactType.web => l.partnersFormWebsite,
      };

  String hint(AppLocalizations l) => switch (this) {
        _ContactType.phone => l.partnersFormPhoneHint,
        _ContactType.mail => l.partnersFormEmailHint,
        _ContactType.whatsapp => l.partnersFormWhatsappHint,
        _ContactType.web => l.partnersFormWebsiteHint,
      };

  IconData get icon => switch (this) {
        _ContactType.phone => Icons.phone_outlined,
        _ContactType.mail => Icons.mail_outline,
        _ContactType.whatsapp => Icons.chat_bubble_outline,
        _ContactType.web => Icons.language,
      };

  TextInputType get keyboard => switch (this) {
        _ContactType.phone || _ContactType.whatsapp => TextInputType.phone,
        _ContactType.mail => TextInputType.emailAddress,
        _ContactType.web => TextInputType.url,
      };

  String? Function(String?)? get validator => switch (this) {
        _ContactType.phone || _ContactType.whatsapp => phoneText,
        _ContactType.mail => emailText,
        _ContactType.web => null,
      };
}

/// Opsiyonel bloklar (prototip: secDefs + "Daha fazla alan ekle" cipleri).
/// `address`/`date`/`location`/`tax` prototipten; `finance`/`note` bizim
/// veri modelimizde olan ama prototipte cizilmemis alanlar icin ayni desen.
enum _Section { address, date, location, tax, finance, note }

extension _SectionX on _Section {
  String label(AppLocalizations l) => switch (this) {
        _Section.address => l.partnersFormSectionAddress,
        _Section.date => l.partnersFormSectionDate,
        _Section.location => l.partnersLocationTitle,
        _Section.tax => l.partnersFormSectionTax,
        _Section.finance => l.partnersFormSectionFinance,
        _Section.note => l.partnersFormSectionNote,
      };

  String title(AppLocalizations l) => switch (this) {
        _Section.date => l.partnersFormSectionDateTitle,
        _ => label(l),
      };

  IconData get icon => switch (this) {
        _Section.address => Icons.map_outlined,
        _Section.date => Icons.calendar_today_outlined,
        _Section.location => Icons.place_outlined,
        _Section.tax => Icons.receipt_long_outlined,
        _Section.finance => Icons.account_balance_wallet_outlined,
        _Section.note => Icons.sticky_note_2_outlined,
      };
}

class _PartnerFormPageState extends State<PartnerFormPage> {
  final _repo = PartnerRepository();
  final _formKey = GlobalKey<FormState>();

  // Tum metin alanlari tek haritada; anahtar = API alan adi.
  final _c = <String, TextEditingController>{};
  static const _textKeys = [
    'name',
    'yetkili',
    'phone',
    'email',
    'whatsapp',
    'website',
    'city',
    'district',
    'address',
    'tax_number',
    'tax_office',
    'credit_limit',
    'payment_term_days',
    'notes',
  ];

  final _contacts = <_ContactType>[];
  final _open = <_Section>{};

  String _type = 'bireysel';
  bool _isCustomer = true;
  bool _isSupplier = false;
  String? _avatar;
  double? _lat, _lng;
  DateTime? _founded;

  bool _loading = true;
  String? _loadError;
  bool _saving = false;
  bool _uploading = false;
  bool _dirty = false;
  bool _submitted = false;

  bool get _isEdit => widget.id != null;

  /// Kullanici bir alani degistirdi (yukleme sirasinda doldurulan degerler
  /// sayilmaz).
  void _touch() {
    if (_loading || _dirty) return;
    setState(() => _dirty = true);
  }

  @override
  void initState() {
    super.initState();
    for (final k in _textKeys) {
      _c[k] = TextEditingController()..addListener(_touch);
    }
    if (widget.id == null) {
      _contacts.add(_ContactType.phone);
      _loading = false;
    } else {
      _load();
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _load() async {
    if (_loadError != null || !_loading) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    _contacts.clear();
    _open.clear();
    try {
      final m = await _repo.detail(widget.id!);
      if (!mounted) return;
      for (final k in _textKeys) {
        if (k == 'yetkili') continue;
        final v = m[k];
        _c[k]!.text =
            (k == 'credit_limit') ? numToInput(v) : (v?.toString() ?? '');
      }
      _c['yetkili']!.text = [m['first_name'], m['last_name']]
          .where((e) => (e ?? '').toString().trim().isNotEmpty)
          .join(' ')
          .trim();
      _type = (m['type'] ?? 'bireysel').toString();
      _isCustomer = m['is_customer'] == true;
      _isSupplier = m['is_supplier'] == true;
      _avatar = (m['avatar_url'] ?? '').toString();
      _lat = parseNum(m['lat']);
      _lng = parseNum(m['lng']);
      _founded = DateTime.tryParse((m['birth_date'] ?? '').toString());

      // Dolu olan iletisim satirlarini ac (hicbiri yoksa bir telefon satiri).
      for (final t in _ContactType.values) {
        if (_c[t.field]!.text.trim().isNotEmpty) _contacts.add(t);
      }
      if (_contacts.isEmpty) _contacts.add(_ContactType.phone);

      // Dolu olan opsiyonel bloklari ac.
      if (_has(['city', 'district', 'address'])) _open.add(_Section.address);
      if (_founded != null) _open.add(_Section.date);
      if (_lat != null && _lng != null) _open.add(_Section.location);
      if (_has(['tax_number', 'tax_office'])) _open.add(_Section.tax);
      if (_has(['credit_limit', 'payment_term_days']) || _type != 'bireysel') {
        _open.add(_Section.finance);
      }
      if (_has(['notes'])) _open.add(_Section.note);

      setState(() => _loading = false);
    } catch (e) {
      // Yuklenemeyen kayit icin form ACILMAZ: bos formu kaydetmek kaydi ezer.
      if (mounted) {
        setState(() {
          _loading = false;
          _loadError = apiErrorMessage(e);
        });
      }
    }
  }

  bool _has(List<String> keys) =>
      keys.any((k) => _c[k]!.text.trim().isNotEmpty);

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ------------------------------------------------------------- aksiyonlar
  Future<void> _pickAvatar() async {
    final f = await ImagePicker()
        .pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (f == null) return;
    setState(() => _uploading = true);
    try {
      final url = await _repo.uploadImage(f);
      if (mounted) {
        setState(() {
          _avatar = url;
          _dirty = true;
        });
      }
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final d = await showDatePicker(
      context: context,
      initialDate: _founded ?? DateTime(now.year - 10),
      firstDate: DateTime(1900),
      lastDate: now,
    );
    if (d != null) {
      setState(() {
        _founded = d;
        _dirty = true;
      });
    }
  }

  Future<void> _pickLocation() async {
    final picked = await showLocationPicker(context);
    if (picked != null) {
      setState(() {
        _lat = picked.latitude;
        _lng = picked.longitude;
        _dirty = true;
      });
    }
  }

  void _goBack() => widget.id == null
      ? context.goPartners()
      : context.goPartnerDetail('${widget.id}');

  /// "Vazgeç": kaydedilmemis degisiklik varsa onay ister. (Bu context guard'in
  /// ustunde oldugundan onay burada sorulur, cikis zorlanir.)
  Future<void> _close() async {
    if (_dirty && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    setState(() => _dirty = false);
    await UnsavedChangesGuard.leave(context, force: true, fallback: _goBack);
  }

  bool get _roleMissing => !_isCustomer && !_isSupplier;

  /// Dogrulama basarisizsa ilk hatali alana kaydirir (SnackBar alttaki
  /// Kaydet seridini ortmesin diye mesaj yerine alanin kendisi gosterilir).
  void _scrollToFirstError() {
    Element? first;
    void visit(Element e) {
      if (first != null) return;
      if (e is StatefulElement &&
          e.state is FormFieldState &&
          (e.state as FormFieldState).hasError) {
        first = e;
        return;
      }
      e.visitChildren(visit);
    }

    _formKey.currentContext?.visitChildElements(visit);
    final target = first;
    if (target != null) {
      Scrollable.ensureVisible(target,
          alignment: 0.2, duration: const Duration(milliseconds: 250));
    }
  }

  Future<void> _save() async {
    if (_saving || _uploading) return;
    final valid = _formKey.currentState!.validate();
    if (!valid || _roleMissing) {
      // Rol uyarisi rol kartlarinin altinda kirmiziya doner.
      setState(() => _submitted = true);
      if (!valid) _scrollToFirstError();
      return;
    }

    // "Yetkili" tek alandir; API'de ad/soyad ayri tutulur (leads ile ayni desen).
    final yetkili = _c['yetkili']!.text.trim();
    final space = yetkili.lastIndexOf(' ');
    final first = space > 0 ? yetkili.substring(0, space) : yetkili;
    final last = space > 0 ? yetkili.substring(space + 1) : '';

    String txt(String k) => _c[k]!.text.trim();
    final open = _open;
    final edit = _isEdit;

    // Duzenlemede bos/kaldirilan alan null gider (API alani temizler);
    // olusturmada bos alan hic gonderilmez.
    final body = <String, dynamic>{
      'name': txt('name'),
      'type': _type,
      'is_customer': _isCustomer,
      'is_supplier': _isSupplier,
      if ((_avatar ?? '').isNotEmpty) 'avatar_url': _avatar,
    };
    putText(body, 'first_name', first, editing: edit);
    putText(body, 'last_name', last, editing: edit);
    // Kaldirilan iletisim satiri = alani temizle.
    for (final t in _ContactType.values) {
      putText(body, t.field, _contacts.contains(t) ? txt(t.field) : '',
          editing: edit);
    }
    for (final k in ['city', 'district', 'address']) {
      putText(body, k, open.contains(_Section.address) ? txt(k) : '',
          editing: edit);
    }
    putValue(body, 'birth_date',
        open.contains(_Section.date) ? _founded?.toIso8601String() : null,
        editing: edit);
    putValue(body, 'lat', open.contains(_Section.location) ? _lat : null,
        editing: edit);
    putValue(body, 'lng', open.contains(_Section.location) ? _lng : null,
        editing: edit);
    for (final k in ['tax_number', 'tax_office']) {
      putText(body, k, open.contains(_Section.tax) ? txt(k) : '',
          editing: edit);
    }
    // Kredi limiti / vade NOT NULL sayilardir: bos ya da kaldirilmis = 0.
    final finance = open.contains(_Section.finance);
    if (finance || edit) {
      body['credit_limit'] = finance
          ? (double.tryParse(unformatInput(txt('credit_limit'))) ?? 0)
          : 0;
      body['payment_term_days'] =
          finance ? (int.tryParse(txt('payment_term_days')) ?? 0) : 0;
    }
    putText(body, 'notes', open.contains(_Section.note) ? txt('notes') : '',
        editing: edit);

    setState(() => _saving = true);
    try {
      if (widget.id == null) {
        await _repo.create(body);
      } else {
        await _repo.update(widget.id!, body);
      }
      if (!mounted) return;
      _snack(widget.id == null
          ? context.l10n.partnersFormCreatedSnack
          : context.l10n.partnersFormUpdatedSnack);
      setState(() => _dirty = false);
      _goBack();
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  /// Opsiyonel blok / iletisim satiri kaldirilirken: blokta deger varsa
  /// kayitta silinecegini sorar.
  Future<bool> _confirmRemove(String title, bool hasValue) async {
    if (!hasValue) return true;
    return confirmAction(
      context,
      title: context.l10n.partnersFormRemoveConfirmTitle(title),
      message: _isEdit
          ? context.l10n.partnersFormRemoveConfirmEdit
          : context.l10n.partnersFormRemoveConfirmNew,
      confirmLabel: context.l10n.partnersFormRemoveAction,
    );
  }

  bool _sectionHasValue(_Section s) => switch (s) {
        _Section.address => _has(['city', 'district', 'address']),
        _Section.date => _founded != null,
        _Section.location => _lat != null && _lng != null,
        _Section.tax => _has(['tax_number', 'tax_office']),
        _Section.finance =>
          _has(['credit_limit', 'payment_term_days']) || _type != 'bireysel',
        _Section.note => _has(['notes']),
      };

  // ----------------------------------------------------------------- iskelet
  @override
  Widget build(BuildContext context) {
    final wide = isWide(context);
    if (_loading) {
      return wide
          ? const Center(child: CircularProgressIndicator())
          : const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_loadError != null) {
      final err = HanioError(message: _loadError, onRetry: _load);
      return wide ? err : Scaffold(body: err);
    }
    return UnsavedChangesGuard(
      dirty: _dirty,
      child:
          wide ? _webLayout(context) : Scaffold(body: _mobileLayout(context)),
    );
  }

  AutovalidateMode get _autovalidate => _submitted
      ? AutovalidateMode.onUserInteraction
      : AutovalidateMode.disabled;

  /// Web: geri baglantisi + baslik + TEK buyuk kart + saga yasli butonlar.
  Widget _webLayout(BuildContext context) {
    final p = context.palette;
    return Form(
      key: _formKey,
      autovalidateMode: _autovalidate,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(24, 20, 24, 44),
        children: [
          Align(
            alignment: Alignment.centerLeft,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: InkWell(
                        onTap: _close,
                        borderRadius: BorderRadius.circular(8),
                        child: Container(
                          // dokunma hedefi >= 44 dp
                          constraints: const BoxConstraints(minHeight: 44),
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          child: Row(mainAxisSize: MainAxisSize.min, children: [
                            Icon(Icons.arrow_back, size: 17, color: p.ink2),
                            const SizedBox(width: 7),
                            Text(context.l10n.partnersListTitle,
                                style: context.type.body.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: p.ink2)),
                          ]),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                        widget.id == null
                            ? context.l10n.partnersNewButtonWide
                            : context.l10n.partnersFormEditTitle,
                        style: context.type.display),
                    const SizedBox(height: 20),
                    HanioCard(
                      radius: 20,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 28, vertical: 26),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: _blocks(gap: 22)),
                    ),
                    const SizedBox(height: 20),
                    Row(mainAxisAlignment: MainAxisAlignment.end, children: [
                      HanioButton(context.l10n.commonCancelForm,
                          tone: HanioTone.neutral,
                          onPressed: _saving ? null : _close),
                      const SizedBox(width: 12),
                      _saveButton(expand: false),
                    ]),
                  ]),
            ),
          ),
        ],
      ),
    );
  }

  /// Mobil: kartsiz akis + altta sabit iki esit buton (HanioBottomBar).
  Widget _mobileLayout(BuildContext context) {
    return Form(
      key: _formKey,
      autovalidateMode: _autovalidate,
      child: Column(children: [
        Expanded(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
            children: _blocks(gap: 18),
          ),
        ),
        HanioBottomBar(
          child: Row(children: [
            Expanded(
                child: HanioButton(context.l10n.commonCancelForm,
                    tone: HanioTone.neutral,
                    expand: true,
                    onPressed: _saving ? null : _close)),
            const SizedBox(width: 10),
            Expanded(child: _saveButton(expand: true)),
          ]),
        ),
      ]),
    );
  }

  /// Logo yuklenirken kayit kapali (yarim yuklenen logo kaybolmasin).
  Widget _saveButton({required bool expand}) =>
      HanioButton(context.l10n.commonSave,
          expand: expand,
          loading: _saving,
          onPressed: _uploading ? null : _save);

  /// Formun govdesi — mobil/web ayni siralamayi paylasir.
  List<Widget> _blocks({required double gap}) {
    final blocks = <Widget>[
      _identityRow(),
      _roleToggles(),
      _contactSection(),
      for (final s in _Section.values)
        if (_open.contains(s)) _optionalSection(s),
      if (_open.length < _Section.values.length) _addChips(),
    ];
    final out = <Widget>[];
    for (var i = 0; i < blocks.length; i++) {
      out.add(blocks[i]);
      if (i != blocks.length - 1) out.add(SizedBox(height: gap));
    }
    return out;
  }

  // ------------------------------------------------------------ 1) kimlik
  Widget _identityRow() {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _logoPicker(),
      const SizedBox(width: 16),
      Expanded(
        child: Column(children: [
          HanioField(
            label: context.l10n.partnersFormNameLabel,
            child: TextFormField(
              controller: _c['name'],
              decoration:
                  InputDecoration(hintText: context.l10n.partnersFormNameHint),
              textInputAction: TextInputAction.next,
              validator: (v) => requiredText(v,
                  message: context.l10n.partnersFormNameRequired),
            ),
          ),
          const SizedBox(height: 12),
          HanioField(
            label: context.l10n.partnersFormContactPersonLabel,
            child: TextFormField(
              controller: _c['yetkili'],
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                  hintText: context.l10n.partnersFormContactPersonHint),
            ),
          ),
        ]),
      ),
    ]);
  }

  Widget _logoPicker() {
    final p = context.palette;
    final url = _avatar ?? '';
    return Tooltip(
      message: url.isEmpty
          ? context.l10n.partnersFormLogoAdd
          : context.l10n.partnersFormLogoChange,
      child: Semantics(
        button: true,
        label: url.isEmpty
            ? context.l10n.partnersFormLogoAdd
            : context.l10n.partnersFormLogoChange,
        child: InkWell(
          onTap: _uploading ? null : _pickAvatar,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            width: 84,
            height: 84,
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: p.surfaceAlt,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: p.line2, width: 2),
            ),
            child: _uploading
                ? const Center(child: CircularProgressIndicator())
                : (url.isEmpty
                    ? Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                            Icon(Icons.add_photo_alternate_outlined,
                                size: 22, color: p.ink3),
                            const SizedBox(height: 5),
                            Text(context.l10n.partnersFormLogo,
                                style: context.type.micro
                                    .copyWith(fontWeight: FontWeight.w700)),
                          ])
                    : Image.network(url,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) =>
                            Icon(Icons.business, color: p.primaryInk))),
          ),
        ),
      ),
    );
  }

  // ------------------------------------------------------------ 2) roller
  Widget _roleToggles() {
    return LayoutBuilder(builder: (context, c) {
      final cards = [
        _roleCard(
          icon: Icons.shopping_bag_outlined,
          tone: HanioTone.teal,
          title: context.l10n.partnersRoleCustomer,
          subtitle: context.l10n.partnersFormRoleCustomerHint,
          value: _isCustomer,
          onChanged: (v) => setState(() {
            _isCustomer = v;
            _dirty = true;
          }),
        ),
        _roleCard(
          icon: Icons.local_shipping_outlined,
          tone: HanioTone.amber,
          title: context.l10n.partnersRoleSupplier,
          subtitle: context.l10n.partnersFormRoleSupplierHint,
          value: _isSupplier,
          onChanged: (v) => setState(() {
            _isSupplier = v;
            _dirty = true;
          }),
        ),
      ];
      // Prototip: min-width 190 → daraldiginda alt alta.
      final Widget row = c.maxWidth < 400
          ? Column(children: [cards[0], const SizedBox(height: 12), cards[1]])
          : Row(children: [
              Expanded(child: cards[0]),
              const SizedBox(width: 12),
              Expanded(child: cards[1]),
            ]);
      if (!_roleMissing) return row;
      final p = context.palette;
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        row,
        const SizedBox(height: 6),
        Text(context.l10n.partnersFormRoleRequired,
            style: context.type.label.copyWith(
                fontWeight: FontWeight.w600,
                color: _submitted ? p.danger : p.ink3)),
      ]);
    });
  }

  Widget _roleCard({
    required IconData icon,
    required HanioTone tone,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final p = context.palette;
    final (bg, fg) = tone == HanioTone.teal
        ? (p.primaryTint, p.primaryInk)
        : (p.accentBg, p.accentInk);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 12),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(HanioScale.boxRadius),
        border: Border.all(color: p.line2),
      ),
      child: Row(children: [
        Container(
          width: 38,
          height: 38,
          alignment: Alignment.center,
          decoration:
              BoxDecoration(color: bg, borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, size: 18, color: fg),
        ),
        const SizedBox(width: 12),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title,
                style:
                    context.type.button.copyWith(fontWeight: FontWeight.w700)),
            Text(subtitle, style: context.type.caption),
          ]),
        ),
        Switch(value: value, onChanged: onChanged),
      ]),
    );
  }

  // ------------------------------------------------------------ 3) iletisim
  Widget _contactSection() {
    final p = context.palette;
    final free =
        _ContactType.values.where((t) => !_contacts.contains(t)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      HanioSectionLabel(context.l10n.partnersFormContactSection),
      const SizedBox(height: 12),
      for (final t in _contacts)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
            Container(
              width: 40,
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                  color: p.surfaceAlt, borderRadius: BorderRadius.circular(11)),
              child: Icon(t.icon, size: 18, color: p.ink2),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: HanioField(
                label: t.label(context.l10n),
                child: TextFormField(
                  controller: _c[t.field],
                  keyboardType: t.keyboard,
                  textInputAction: TextInputAction.next,
                  validator: t.validator,
                  decoration: InputDecoration(
                      hintText: t.hint(context.l10n), isDense: true),
                ),
              ),
            ),
            IconButton(
              tooltip: context.l10n
                  .partnersFormRemoveRowTooltip(t.label(context.l10n)),
              icon: Icon(Icons.close, size: 17, color: p.ink3),
              onPressed: () async {
                if (!await _confirmRemove(t.label(context.l10n),
                    _c[t.field]!.text.trim().isNotEmpty)) {
                  return;
                }
                if (!mounted) return;
                setState(() {
                  _contacts.remove(t);
                  _c[t.field]!.clear();
                  _dirty = true;
                });
              },
            ),
          ]),
        ),
      if (free.isNotEmpty)
        Align(
          alignment: Alignment.centerLeft,
          child: PopupMenuButton<_ContactType>(
            tooltip: context.l10n.partnersFormAddContact,
            position: PopupMenuPosition.under,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            onSelected: (t) => setState(() {
              _contacts.add(t);
              _dirty = true;
            }),
            itemBuilder: (_) => [
              for (final t in free)
                PopupMenuItem(
                  value: t,
                  child: Row(children: [
                    Icon(t.icon, size: 17, color: p.ink2),
                    const SizedBox(width: 10),
                    Text(t.label(context.l10n), style: context.type.body),
                  ]),
                ),
            ],
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: p.surfaceAlt,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: p.line2),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(Icons.add, size: 16, color: p.primaryInk),
                const SizedBox(width: 7),
                Text(context.l10n.partnersFormAddContact,
                    style: context.type.bodySm.copyWith(
                        fontWeight: FontWeight.w700, color: p.primaryInk)),
              ]),
            ),
          ),
        ),
    ]);
  }

  // ------------------------------------------------------ 4) opsiyonel blok
  Widget _optionalSection(_Section s) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      decoration: BoxDecoration(
        color: p.surfaceAlt,
        borderRadius: BorderRadius.circular(HanioScale.boxRadius),
        border: Border.all(color: p.line),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(s.icon, size: 16, color: p.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(s.title(context.l10n),
                style: context.type.bodySm
                    .copyWith(fontWeight: FontWeight.w700, color: p.onSurface)),
          ),
          IconButton(
            tooltip: context.l10n
                .partnersFormRemoveBlockTooltip(s.label(context.l10n)),
            icon: Icon(Icons.close, size: 18, color: p.ink3),
            onPressed: () async {
              if (!await _confirmRemove(
                  s.title(context.l10n), _sectionHasValue(s))) {
                return;
              }
              if (!mounted) return;
              setState(() {
                _open.remove(s);
                _dirty = true;
              });
            },
          ),
        ]),
        const SizedBox(height: 12),
        ..._sectionBody(s),
      ]),
    );
  }

  List<Widget> _sectionBody(_Section s) {
    switch (s) {
      case _Section.address:
        return [
          _two(
            HanioField(
                label: context.l10n.partnersFormCity,
                child: _input('city', context.l10n.partnersFormCityHint)),
            HanioField(
                label: context.l10n.partnersFormDistrict,
                child:
                    _input('district', context.l10n.partnersFormDistrictHint)),
          ),
          const SizedBox(height: 12),
          HanioField(
            label: context.l10n.partnersFormAddress,
            child: _input('address', context.l10n.partnersFormAddressHint,
                lines: 3),
          ),
        ];
      case _Section.date:
        return [_dateField()];
      case _Section.location:
        return [_locationField()];
      case _Section.tax:
        return [
          _two(
            HanioField(
                label: context.l10n.partnersFormTaxNumber,
                child:
                    _input('tax_number', context.l10n.partnersFormTaxNumberHint,
                        keyboard: TextInputType.number,
                        formatters: [
                          FilteringTextInputFormatter.digitsOnly,
                          LengthLimitingTextInputFormatter(11),
                        ],
                        validator: taxNumberText)),
            HanioField(
                label: context.l10n.partnersFormTaxOffice,
                child: _input(
                    'tax_office', context.l10n.partnersFormTaxOfficeHint)),
          ),
        ];
      case _Section.finance:
        return [
          _two(
            HanioField(
              label: context.l10n.partnersFormCreditLimit,
              child: _input('credit_limit', '0',
                  keyboard:
                      const TextInputType.numberWithOptions(decimal: true),
                  formatters: [ThousandsInputFormatter()],
                  validator: (v) => amountText(v)),
            ),
            HanioField(
              label: context.l10n.partnersFormPaymentTerm,
              child: _input('payment_term_days', '30',
                  keyboard: TextInputType.number,
                  formatters: [FilteringTextInputFormatter.digitsOnly]),
            ),
          ),
          const SizedBox(height: 12),
          HanioField(
            label: context.l10n.partnersFormType,
            child: DropdownButtonFormField<String>(
              initialValue: _type,
              items: [
                DropdownMenuItem(
                    value: 'bireysel',
                    child: Text(context.l10n.partnersFormTypeIndividual)),
                DropdownMenuItem(
                    value: 'kurumsal',
                    child: Text(context.l10n.partnersFormTypeCorporate)),
              ],
              onChanged: (v) => setState(() {
                _type = v ?? 'bireysel';
                _dirty = true;
              }),
            ),
          ),
        ];
      case _Section.note:
        return [
          HanioField(
              label: context.l10n.partnersFormSectionNote,
              child:
                  _input('notes', context.l10n.partnersFormNoteHint, lines: 3)),
        ];
    }
  }

  Widget _input(
    String key,
    String hint, {
    int lines = 1,
    TextInputType? keyboard,
    List<TextInputFormatter>? formatters,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: _c[key],
      maxLines: lines,
      keyboardType: lines > 1 ? TextInputType.multiline : keyboard,
      textInputAction:
          lines > 1 ? TextInputAction.newline : TextInputAction.next,
      inputFormatters: formatters,
      validator: validator,
      decoration: InputDecoration(hintText: hint),
    );
  }

  Widget _two(Widget a, Widget b) => LayoutBuilder(builder: (context, c) {
        if (c.maxWidth < 340) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                a,
                const SizedBox(height: 12),
                b,
              ]);
        }
        return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: a),
          const SizedBox(width: 12),
          Expanded(child: b),
        ]);
      });

  Widget _dateField() {
    final p = context.palette;
    final t = _founded;
    return InkWell(
      onTap: _pickDate,
      borderRadius: BorderRadius.circular(11),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 13),
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(11),
          border: Border.all(color: p.line2),
        ),
        child: Row(children: [
          Text(t == null ? context.l10n.partnersFormPickDate : dayText(t),
              style: context.type.body
                  .copyWith(color: t == null ? p.ink3 : p.onSurface)),
          const Spacer(),
          Icon(Icons.calendar_month_outlined, size: 18, color: p.ink3),
        ]),
      ),
    );
  }

  Widget _locationField() {
    final p = context.palette;
    if (_lat == null || _lng == null) {
      return InkWell(
        onTap: _pickLocation,
        borderRadius: BorderRadius.circular(12),
        child: Container(
          height: 92,
          width: double.infinity,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.line2),
          ),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.place_outlined, size: 22, color: p.ink3),
            const SizedBox(height: 6),
            Text(context.l10n.partnersFormPickOnMap,
                style:
                    context.type.bodySm.copyWith(fontWeight: FontWeight.w700)),
          ]),
        ),
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      LocationPreview(lat: _lat!, lng: _lng!, height: 150),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
          child: Text(context.l10n.partnersFormChangePinHint,
              style: context.type.caption),
        ),
        PartnerTintButton(
            label: context.l10n.partnersFormChangePin,
            icon: Icons.edit_location_alt_outlined,
            onPressed: _pickLocation),
      ]),
    ]);
  }

  // -------------------------------------------------- 5) alan ekleme cipleri
  Widget _addChips() {
    final p = context.palette;
    final free = _Section.values.where((s) => !_open.contains(s)).toList();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.l10n.partnersFormMoreFields,
          style: context.type.caption.copyWith(fontWeight: FontWeight.w700)),
      const SizedBox(height: 9),
      Wrap(spacing: 9, runSpacing: 9, children: [
        for (final s in free)
          InkWell(
            borderRadius: BorderRadius.circular(11),
            onTap: () => setState(() {
              _open.add(s);
              _dirty = true;
            }),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 9),
              decoration: BoxDecoration(
                color: p.surface,
                borderRadius: BorderRadius.circular(11),
                border: Border.all(color: p.line2),
              ),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                Icon(s.icon, size: 16, color: p.ink2),
                const SizedBox(width: 7),
                Text(s.label(context.l10n),
                    style: context.type.bodySm
                        .copyWith(fontWeight: FontWeight.w700)),
              ]),
            ),
          ),
      ]),
    ]);
  }
}
