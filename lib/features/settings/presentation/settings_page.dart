import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_review.dart';
import '../../../core/utils/form_values.dart';
import '../../../core/utils/format.dart';
import '../../../core/utils/legal_links.dart';
import '../../../core/widgets/confirm_dialog.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/signature_pad.dart';
import '../../auth/logic/auth_cubit.dart';
import '../../documents/documents_module.dart';
import '../../notifications/notifications_module.dart';
import '../data/settings_repository.dart';
import '../logic/profile_fields.dart';
import '../logic/settings_cubit.dart';
import '../settings_module.dart';
import 'credit_history_sheet.dart';
import 'entity_form.dart';

const _profileFields = [
  FieldSpec('name', 'Ad Soyad',
      required: true, maxLength: 120, autofill: AutofillHints.name),
  FieldSpec('first_name', 'Ad',
      maxLength: 60, autofill: AutofillHints.givenName),
  FieldSpec('last_name', 'Soyad',
      maxLength: 60, autofill: AutofillHints.familyName),
  FieldSpec('phone', 'Telefon',
      keyboard: TextInputType.phone,
      validator: phoneText,
      maxLength: 20,
      autofill: AutofillHints.telephoneNumber),
  FieldSpec('title', 'Ünvan', maxLength: 80),
  FieldSpec('department', 'Departman', maxLength: 80),
  FieldSpec('birth_date', 'Doğum tarihi', date: true),
  FieldSpec('gender', 'Cinsiyet',
      options: ['erkek', 'kadin', 'diger'], optionLabels: kGenderLabels),
  FieldSpec('national_id', 'TC Kimlik No',
      validator: nationalIdText, maxLength: 11, digitsOnly: true),
  FieldSpec('address', 'Adres', multiline: true, maxLength: 500),
  FieldSpec('city', 'Şehir', maxLength: 60),
  FieldSpec('district', 'İlçe', maxLength: 60),
];

const _companyFields = [
  FieldSpec('name', 'Şirket adı', required: true, maxLength: 160),
  FieldSpec('legal_name', 'Yasal unvan', maxLength: 250),
  FieldSpec('tax_number', 'Vergi No / TC Kimlik No',
      validator: taxNumberText, maxLength: 11, digitsOnly: true),
  FieldSpec('tax_office', 'Vergi Dairesi', maxLength: 80),
  FieldSpec('trade_registry_no', 'Ticaret Sicil No', maxLength: 40),
  FieldSpec('email', 'E-posta',
      keyboard: TextInputType.emailAddress,
      validator: emailText,
      maxLength: 160),
  FieldSpec('phone', 'Telefon',
      keyboard: TextInputType.phone, validator: phoneText, maxLength: 20),
  FieldSpec('website', 'Web sitesi',
      keyboard: TextInputType.url, maxLength: 200),
  FieldSpec('address', 'Adres', multiline: true, maxLength: 500),
  FieldSpec('city', 'Şehir', maxLength: 60),
  FieldSpec('district', 'İlçe', maxLength: 60),
  FieldSpec('postal_code', 'Posta kodu',
      validator: postalCodeText, maxLength: 5, digitsOnly: true),
];

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final _repo = SettingsRepository();
  Map<String, dynamic> _user = const {};
  Map<String, dynamic> _company = const {};
  int _credits = 0; // kalan teklif hakki
  String? _signature; // profil imzasi (PNG data URL)
  bool _hasSignature = false; // sunucuda imza var mi
  String? _signatureError; // imza yuklenemedi
  bool _loading = true;
  bool _loaded = false; // en az bir kez basariyla yuklendi
  String? _loadError;
  String _pane = 'profile'; // desktop sağ panel: profile | company
  bool _editorDirty = false; // genis ekrandaki formda kaydedilmemis degisiklik
  int _formSeq = 0; // kayit sonrasi formu yeni veriyle yeniden kurmak icin
  String? _version;
  bool _loggingOut = false;
  bool _deleting = false;
  bool _signatureBusy = false;

  @override
  void initState() {
    super.initState();
    _load();
    _readVersion();
  }

  Future<void> _readVersion() async {
    try {
      final info = await PackageInfo.fromPlatform();
      if (mounted) setState(() => _version = info.version);
    } catch (_) {
      // Surum okunamazsa satir surumsuz gosterilir.
    }
  }

  /// Ilk yukleme spinner gosterir; sonraki yenilemeler (kayit sonrasi,
  /// asagi cekme) mevcut veriyi koruyarak sessiz yapilir.
  Future<void> _load() async {
    if (!_loaded) {
      setState(() {
        _loading = true;
        _loadError = null;
      });
    }
    try {
      final me = await _repo.me();
      if (!mounted) return;
      setState(() {
        _user = Map<String, dynamic>.from(me['user'] ?? const {});
        _company = Map<String, dynamic>.from(me['company'] ?? const {});
        _credits = (me['credits'] as num?)?.toInt() ?? 0;
        _hasSignature = me['has_signature'] == true;
        if (!_hasSignature) _signature = null;
        _loading = false;
        _loaded = true;
        _loadError = null;
      });
      if (_hasSignature) await _loadSignature();
    } catch (e) {
      if (!mounted) return;
      final msg = apiErrorMessage(e);
      setState(() {
        _loading = false;
        _loadError = msg;
      });
      // Veri varken yenileme hatasi: ekrandaki bilgi kalir, mesaj verilir.
      if (_loaded) _snack('Bilgiler yenilenemedi: $msg');
    }
  }

  Future<void> _loadSignature() async {
    try {
      final sig = await _repo.signature();
      if (!mounted) return;
      setState(() {
        _signature = sig;
        _signatureError = null;
      });
    } catch (e) {
      if (mounted) setState(() => _signatureError = apiErrorMessage(e));
    }
  }

  bool get _isOwner => (_user['role'] ?? '') == 'owner';
  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ---- kaydetme ----
  Future<String?> _saveProfile(Map<String, dynamic> body) async {
    try {
      await _repo.updateProfile(body);
      if (mounted) context.read<AuthCubit>().check();
      await _load();
      if (mounted) setState(() => _formSeq++);
      _snack('Profil güncellendi');
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<String?> _saveCompany(Map<String, dynamic> body) async {
    try {
      await _repo.updateCompany(body);
      await _load();
      if (mounted) setState(() => _formSeq++);
      _snack('Şirket bilgisi güncellendi');
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  // ---- formlar ----
  Widget _profileForm({VoidCallback? onDone}) => EntityForm(
        key: ValueKey('profile-$_formSeq'),
        repo: _repo,
        onDirtyChanged: onDone == null ? _onEditorDirty : null,
        initial: _user,
        fields: _profileFields,
        imageKey: 'avatar_url',
        imageFolder: 'avatars',
        circleImage: true,
        onSave: (b) async {
          final e = await _saveProfile(b);
          if (e == null) onDone?.call();
          return e;
        },
      );

  Widget _companyForm({VoidCallback? onDone}) => EntityForm(
        key: ValueKey('company-$_formSeq'),
        repo: _repo,
        onDirtyChanged: onDone == null ? _onEditorDirty : null,
        initial: _company,
        fields: _companyFields,
        imageKey: 'logo_url',
        imageFolder: 'logos',
        circleImage: false,
        onSave: (b) async {
          final e = await _saveCompany(b);
          if (e == null) onDone?.call();
          return e;
        },
      );

  void _onEditorDirty(bool v) {
    if (_editorDirty != v) setState(() => _editorDirty = v);
  }

  /// Genis ekranda sag paneldeki form degisir; kaydedilmemis degisiklik
  /// varsa once sorulur.
  Future<void> _switchPane(String which) async {
    if (which == _pane) return;
    if (_editorDirty && !await confirmDiscardChanges(context)) return;
    if (!mounted) return;
    setState(() {
      _pane = which;
      _editorDirty = false;
    });
  }

  void _openEditor(String which) {
    if (isWide(context)) {
      _switchPane(which);
      return;
    }
    // mobil: tam sayfa (kok navigator; kabuk/hub yok). Zemin saydam: kagit
    // dokusu MaterialApp.builder'dan gelir. Geri (ok ya da donanim)
    // formdaki UnsavedChangesGuard'a takilir.
    Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute(builder: (pageCtx) {
      void done() => Navigator.of(pageCtx).pop();
      final p = pageCtx.palette;
      final title = which == 'profile' ? 'Profili düzenle' : 'Şirketi düzenle';
      return Scaffold(
        backgroundColor: Colors.transparent,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
              child: Row(children: [
                IconButton(
                  tooltip: 'Geri',
                  icon: Icon(Icons.arrow_back, color: p.onSurface),
                  onPressed: () => Navigator.of(pageCtx).maybePop(),
                ),
                Text(title,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.onSurface)),
              ]),
            ),
            Expanded(
                child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: which == 'profile'
                    ? _profileForm(onDone: done)
                    : _companyForm(onDone: done),
              ),
            )),
          ]),
        ),
      );
    }));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _loading && !_loaded
          ? const Center(child: CircularProgressIndicator())
          : !_loaded
              // Bilgi gelmeden kartlar (bos ad, "Kalan hak: 0") gosterilmez.
              ? RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(24, 80, 24, 116),
                    children: [
                      HanioError(
                          message:
                              'Hesap bilgileri yüklenemedi. ${_loadError ?? ''}'
                                  .trim(),
                          onRetry: _load),
                    ],
                  ),
                )
              : (isWide(context) ? _wide() : _narrow()),
    );
  }

  Widget _narrow() => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 640),
          child: _leftList(),
        ),
      );

  Widget _wide() =>
      Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _leftList()),
        Container(width: 1, color: context.palette.line2),
        SizedBox(width: 460, child: _rightPanel()),
      ]);

  Widget _rightPanel() {
    final p = context.palette;
    if (!_isOwner) {
      // Calisan: sadece profil (sirket duzenleme owner'a ozel)
      return Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Align(
            alignment: Alignment.centerLeft,
            child: Text('Profili düzenle',
                style: TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    color: p.onSurface)),
          ),
        ),
        Expanded(child: _profileForm()),
      ]);
    }
    return Column(children: [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
        child: SegmentedButton<String>(
          showSelectedIcon: false,
          segments: const [
            ButtonSegment(
                value: 'profile',
                label: Text('Profil'),
                icon: Icon(Icons.person_outline, size: 18)),
            ButtonSegment(
                value: 'company',
                label: Text('Şirket'),
                icon: Icon(Icons.business_outlined, size: 18)),
          ],
          selected: {_pane},
          onSelectionChanged: (v) => _switchPane(v.first),
        ),
      ),
      Expanded(child: _pane == 'profile' ? _profileForm() : _companyForm()),
    ]);
  }

  // ---- gövde listesi (mobil tasarım) ----
  Widget _leftList() {
    final p = context.palette;
    return RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
          children: [
            _profileCard(),
            const SizedBox(height: 14),
            _signatureCard(),
            const SizedBox(height: 14),
            _companyCard(),
            if (_isOwner) ...[
              const SizedBox(height: 14),
              _documentsCard(),
            ],
            const SizedBox(height: 14),
            _notificationsCard(),
            const SizedBox(height: 14),
            _themeCard(),
            const SizedBox(height: 14),
            _langCard(),
            const SizedBox(height: 14),
            _securityCard(),
            const SizedBox(height: 14),
            _legalCard(),
            const SizedBox(height: 14),
            _logoutButton(),
            const SizedBox(height: 14),
            _deleteButton(),
            const SizedBox(height: 20),
            Center(
                child: Text(
                    _version == null ? 'Hanio' : 'Hanio · sürüm $_version',
                    style: TextStyle(color: p.ink3, fontSize: 12))),
          ],
        ));
  }

  /// Kart/satir dugmesi: InkWell + Semantics (GestureDetector yerine).
  Widget _tap(
          {required VoidCallback? onTap,
          required Widget child,
          double radius = 18,
          String? label}) =>
      Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            borderRadius: BorderRadius.circular(radius),
            onTap: onTap,
            child: child,
          ),
        ),
      );

  // ---- kart / etiket yardımcıları ----
  Widget _card(Widget child) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(
        color: p.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line),
        boxShadow: p.shadowSm,
      ),
      padding: const EdgeInsets.all(18),
      child: child,
    );
  }

  Widget _label(String t) {
    final p = context.palette;
    return Text(
      t.toUpperCase(),
      style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.6,
          color: p.ink3),
    );
  }

  Widget _chip(String text, Color bg, Color fg) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
        decoration:
            BoxDecoration(color: bg, borderRadius: BorderRadius.circular(999)),
        child: Text(text,
            style: TextStyle(
                fontSize: 11.5, fontWeight: FontWeight.w800, color: fg)),
      );

  /// Profil/şirket görseli: beyaz zemin (logo ve fotoğraflar renkli zeminle
  /// çakışmasın); görsel yoksa ya da yüklenemezse ana renkte ikon.
  Widget _imageTile(String url, IconData fallback) {
    final p = context.palette;
    final icon = Icon(fallback, size: 28, color: p.primary);
    return Container(
      width: 58,
      height: 58,
      clipBehavior: Clip.antiAlias,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: p.line2),
      ),
      child: url.isNotEmpty
          ? Image.network(url,
              width: 58,
              height: 58,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => icon)
          : icon,
    );
  }

  // ---- profil kartı ----
  Widget _profileCard() {
    final p = context.palette;
    final name = (_user['name'] ?? '').toString();
    final email = (_user['email'] ?? '').toString();
    final avatar = (_user['avatar_url'] ?? '').toString();
    return _tap(
      onTap: () => _openEditor('profile'),
      child:
          _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _label('Profil'),
        const SizedBox(height: 13),
        Row(children: [
          _imageTile(avatar, Icons.person_outline),
          const SizedBox(width: 13),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.isEmpty ? 'Kullanıcı' : name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 17,
                      fontWeight: FontWeight.w800,
                      color: p.onSurface)),
              if (email.isNotEmpty) ...[
                const SizedBox(height: 2),
                Text(email,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: p.ink3)),
              ],
              const SizedBox(height: 6),
              _chip(_isOwner ? 'Şirket sahibi' : 'Çalışan', p.primaryTint,
                  p.primaryInk),
            ]),
          ),
          Icon(Icons.chevron_right, size: 20, color: p.ink3),
        ]),
      ])),
    );
  }

  // ---- şirket kartı ----
  Widget _companyCard() {
    final p = context.palette;
    final name = (_company['name'] ?? 'Şirket').toString();
    final email = (_company['email'] ?? '').toString();
    final logo = (_company['logo_url'] ?? '').toString();
    final card =
        _card(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Şirket'),
      const SizedBox(height: 13),
      Row(children: [
        _imageTile(logo, Icons.business_outlined),
        const SizedBox(width: 13),
        Expanded(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: p.onSurface)),
            if (email.isNotEmpty) ...[
              const SizedBox(height: 2),
              Text(email,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 12.5, color: p.ink3)),
            ],
            const SizedBox(height: 6),
            // Dokunma hedefi 44 dp; cip gorunumu ayni kalir.
            _tap(
              radius: 999,
              label: 'Teklif hakkı geçmişi',
              onTap: () => showCreditHistory(context, balance: _credits)
                  .then((_) => _load()),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 44),
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: 1,
                  child: _chip(
                    'Kalan hak: $_credits teklif',
                    _credits > 0 ? p.accentBg : p.dangerBg,
                    _credits > 0 ? p.accentInk : p.danger,
                  ),
                ),
              ),
            ),
          ]),
        ),
        if (_isOwner) Icon(Icons.chevron_right, size: 20, color: p.ink3),
      ]),
    ]));
    if (!_isOwner) return card;
    return _tap(onTap: () => _openEditor('company'), child: card);
  }

  // ---- tema kartı ----
  Widget _themeCard() {
    final p = context.palette;
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Tema'),
      const SizedBox(height: 4),
      Text('Sistem ayarını izle ya da kendin seç',
          style: TextStyle(fontSize: 12.5, color: p.ink3)),
      const SizedBox(height: 11),
      BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) => Row(children: [
          _optionButton(
            label: 'Sistem',
            icon: Icons.brightness_auto,
            selected: s.themeMode == ThemeMode.system,
            onTap: () =>
                context.read<SettingsCubit>().setThemeMode(ThemeMode.system),
          ),
          const SizedBox(width: 8),
          _optionButton(
            label: 'Açık',
            icon: Icons.light_mode_outlined,
            selected: s.themeMode == ThemeMode.light,
            onTap: () =>
                context.read<SettingsCubit>().setThemeMode(ThemeMode.light),
          ),
          const SizedBox(width: 8),
          _optionButton(
            label: 'Koyu',
            icon: Icons.dark_mode_outlined,
            selected: s.themeMode == ThemeMode.dark,
            onTap: () =>
                context.read<SettingsCubit>().setThemeMode(ThemeMode.dark),
          ),
        ]),
      ),
    ]));
  }

  // ---- dil kartı ----
  Widget _langCard() {
    final p = context.palette;
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Dil'),
      const SizedBox(height: 11),
      BlocBuilder<SettingsCubit, SettingsState>(
        builder: (context, s) => Row(children: [
          _optionButton(
            label: 'Türkçe',
            selected: s.lang == 'tr',
            onTap: () => context.read<SettingsCubit>().setLang('tr'),
          ),
          const SizedBox(width: 8),
          // Ceviri hazir olana kadar secilemez.
          _optionButton(
            label: 'English (yakında)',
            selected: s.lang == 'en',
            onTap: null,
          ),
        ]),
      ),
      const SizedBox(height: 8),
      Text('İngilizce çeviri yakında etkinleşecek.',
          style: TextStyle(fontSize: 11.5, color: p.ink3)),
    ]));
  }

  Widget _optionButton(
      {required String label,
      IconData? icon,
      required bool selected,
      required VoidCallback? onTap}) {
    final p = context.palette;
    final disabled = onTap == null;
    return Expanded(
      child: Semantics(
        button: true,
        selected: selected,
        enabled: !disabled,
        child: Opacity(
          opacity: disabled ? .5 : 1,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: onTap,
              child: Container(
                constraints: const BoxConstraints(minHeight: 44),
                padding:
                    const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
                decoration: BoxDecoration(
                  color: selected ? p.primary : p.surfaceAlt,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: selected ? p.primary : p.line2),
                ),
                child:
                    Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                  if (icon != null) ...[
                    Icon(icon,
                        size: 17, color: selected ? p.onPrimary : p.ink2),
                    const SizedBox(width: 6),
                  ],
                  Flexible(
                    child: Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: selected ? p.onPrimary : p.ink2),
                    ),
                  ),
                ]),
              ),
            ),
          ),
        ),
      ),
    );
  }

  // ---- imza kartı ----
  Future<void> _drawSignature() async {
    final png = await showSignaturePadSheet(context,
        title: 'İmzanız',
        subtitle:
            'Uzaktan imzaya gönderdiğiniz tekliflerde firma adına bu imza kullanılır.');
    if (png == null || !mounted) return;
    setState(() => _signatureBusy = true);
    try {
      await _repo.saveSignature(png);
      if (!mounted) return;
      setState(() {
        _signature = png;
        _hasSignature = true;
        _signatureError = null;
      });
      _snack('İmzanız kaydedildi');
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _signatureBusy = false);
    }
  }

  Future<void> _removeSignature() async {
    if (!await confirmAction(context,
        title: 'İmza silinsin mi?',
        message:
            'Kayıtlı imzan silinir. Teklifleri uzaktan imzaya göndermek için yeniden imza eklemen gerekir.',
        confirmLabel: 'İmzayı sil')) {
      return;
    }
    if (!mounted) return;
    setState(() => _signatureBusy = true);
    try {
      await _repo.deleteSignature();
      if (!mounted) return;
      setState(() {
        _signature = null;
        _hasSignature = false;
      });
      _snack('İmzanız silindi');
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _signatureBusy = false);
    }
  }

  Widget _signatureCard() {
    final p = context.palette;
    final bytes = signatureBytes(_signature);
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('İmzam'),
      const SizedBox(height: 4),
      Text(
          'Uzaktan imzaya gönderdiğiniz tekliflere firma adına otomatik eklenir',
          style: TextStyle(fontSize: 12.5, color: p.ink3)),
      const SizedBox(height: 12),
      if (bytes == null && _hasSignature && _signatureError != null)
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
              color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
          child: Row(children: [
            Expanded(
              child: Text('İmzan yüklenemedi. $_signatureError',
                  style: TextStyle(fontSize: 12.5, color: p.danger)),
            ),
            TextButton(
                onPressed: _loadSignature, child: const Text('Tekrar dene')),
          ]),
        )
      else if (bytes == null && _hasSignature)
        const Padding(
            padding: EdgeInsets.all(12),
            child: Center(child: CircularProgressIndicator()))
      else if (bytes != null)
        Container(
          height: 96,
          width: double.infinity,
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: p.line2),
          ),
          child: Image.memory(bytes, fit: BoxFit.contain),
        )
      else
        Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
              color: p.surfaceAlt, borderRadius: BorderRadius.circular(12)),
          child: Text(
              'Henüz imza eklemediniz. Teklifleri uzaktan imzaya göndermek için gerekli.',
              style: TextStyle(fontSize: 12.5, color: p.ink2)),
        ),
      const SizedBox(height: 10),
      Row(children: [
        FilledButton.tonalIcon(
          onPressed: _signatureBusy ? null : _drawSignature,
          icon: _signatureBusy
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2))
              : const Icon(Icons.draw_outlined, size: 18),
          label: Text(_hasSignature ? 'Değiştir' : 'İmza ekle'),
        ),
        if (_hasSignature) ...[
          const SizedBox(width: 8),
          TextButton(
              onPressed: _signatureBusy ? null : _removeSignature,
              style: TextButton.styleFrom(foregroundColor: p.danger),
              child: const Text('Sil')),
        ],
      ]),
    ]));
  }

  // ---- belgeler kartı ----
  Widget _documentsCard() {
    final p = context.palette;
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Belgeler'),
      const SizedBox(height: 4),
      Text('Sözleşme metinleri, PDF görünümü ve KVKK metni',
          style: TextStyle(fontSize: 12.5, color: p.ink3)),
      const SizedBox(height: 6),
      _navRow(Icons.description_outlined, 'Sözleşmeler',
          sub: 'Tekliflere eklenecek sözleşme metinleri',
          onTap: () => context.goContracts()),
      _navRow(Icons.picture_as_pdf_outlined, 'PDF şablonu',
          sub: 'Renk, bölümler, başlıklar',
          onTap: () => context.goDocumentTemplate()),
      _navRow(Icons.privacy_tip_outlined, 'KVKK aydınlatma metni',
          sub: 'Müşterilerinize imzada ve PDF\'te gösterilir',
          onTap: () => context.pushPrivacyNotice(),
          last: true),
    ]));
  }

  // ---- bildirimler kartı ----
  Widget _notificationsCard() {
    final p = context.palette;
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Bildirimler'),
      const SizedBox(height: 4),
      Text(
          'Teklif imzaları, günlük rapor, tahsilat hatırlatması ve KDV taslağı',
          style: TextStyle(fontSize: 12.5, color: p.ink3)),
      const SizedBox(height: 6),
      _navRow(Icons.notifications_outlined, 'Bildirim kutusu',
          sub: 'Tüm bildirimleri gör', onTap: () => context.goNotifications()),
      _navRow(Icons.tune, 'Bildirim tercihleri',
          sub: 'Hangi bildirimler telefona gelsin',
          onTap: () => context.goNotificationPrefs(),
          last: true),
    ]));
  }

  // ---- güvenlik kartı ----
  Widget _securityCard() {
    final p = context.palette;
    final rows = <Widget>[];
    if (_isOwner) {
      rows.add(_navRow(Icons.groups_outlined, 'Ekip / Çalışanlar',
          sub: 'Davet et, çıkar', onTap: () => context.pushTeam()));
    }
    rows.add(_navRow(Icons.devices_outlined, 'Cihazlar / Oturumlar',
        sub: 'Açık oturumları yönet', onTap: () => context.pushSessions()));
    rows.add(_navRow(Icons.password_outlined, 'Giriş & şifre',
        sub: 'E-posta + tek kullanımlık kod', onTap: _loginInfo, last: true));
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Güvenlik'),
      const SizedBox(height: 4),
      Text('Giriş yapmış cihazlar ve oturumlar',
          style: TextStyle(fontSize: 12.5, color: p.ink3)),
      const SizedBox(height: 6),
      ...rows,
    ]));
  }

  // ---- yasal kartı ----
  Widget _legalCard() {
    return _card(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _label('Yasal'),
      const SizedBox(height: 6),
      _navRow(Icons.privacy_tip_outlined, 'Gizlilik Politikası',
          onTap: () => openLegal(kPrivacyUrl)),
      _navRow(Icons.description_outlined, 'Kullanıcı Sözleşmesi',
          onTap: () => openLegal(kTermsUrl)),
      _navRow(Icons.star_outline, 'Uygulamayı Puanla',
          sub: 'Görüşün bize yol gösteriyor', onTap: rateApp, last: true),
    ]));
  }

  Widget _navRow(IconData icon, String title,
      {String? sub, VoidCallback? onTap, bool last = false}) {
    final p = context.palette;
    return _tap(
      radius: 10,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          border: last ? null : Border(bottom: BorderSide(color: p.line)),
        ),
        child: Row(children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
                color: p.surfaceAlt, borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 18, color: p.ink2),
          ),
          const SizedBox(width: 11),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: p.onSurface)),
              if (sub != null) ...[
                const SizedBox(height: 2),
                Text(sub,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: p.ink3)),
              ],
            ]),
          ),
          Icon(Icons.chevron_right, size: 17, color: p.ink3),
        ]),
      ),
    );
  }

  // ---- alt aksiyon butonları ----
  /// "Cikis Yap": yalniz bu cihazin oturumu kapanir, diger cihazlar acik kalir.
  Future<void> _logout() async {
    if (_loggingOut) return;
    if (!await confirmAction(context,
        title: 'Bu cihazdan çıkılsın mı?',
        message: 'Bu cihazdaki oturum kapanır ve bu cihaza bildirim gelmez. '
            'Diğer cihazlardaki oturumların açık kalır.',
        confirmLabel: 'Çıkış yap',
        destructive: false)) {
      return;
    }
    await _doLogout(allDevices: false);
  }

  /// Tum cihazlardaki oturumlari kapatir (yikici; tehlike renkli onay).
  Future<void> _logoutAll() async {
    if (_loggingOut) return;
    if (!await confirmAction(context,
        title: 'Tüm cihazlardan çıkılsın mı?',
        message:
            'Bu cihaz dahil açık olan tüm oturumlar kapanır ve bildirimler durur. '
            'Her cihazda yeniden giriş yapman gerekir.',
        confirmLabel: 'Tüm cihazlardan çık')) {
      return;
    }
    await _doLogout(allDevices: true);
  }

  Future<void> _doLogout({required bool allDevices}) async {
    if (!mounted) return;
    setState(() => _loggingOut = true);
    await context.read<AuthCubit>().logout(allDevices: allDevices);
    if (mounted) setState(() => _loggingOut = false);
  }

  Widget _logoutButton() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          HanioButton('Çıkış Yap',
              icon: Icons.logout,
              tone: HanioTone.neutral,
              expand: true,
              loading: _loggingOut,
              onPressed: _logout),
          const SizedBox(height: 6),
          Center(
            child: TextButton.icon(
              style: TextButton.styleFrom(
                  minimumSize: const Size(44, 44),
                  foregroundColor: context.palette.danger),
              onPressed: _loggingOut ? null : _logoutAll,
              icon: const Icon(Icons.devices_other, size: 18),
              label: const Text('Tüm cihazlardan çık'),
            ),
          ),
        ],
      );

  Widget _deleteButton() {
    final p = context.palette;
    return _tap(
      radius: 14,
      onTap: _deleting ? null : _deleteAccount,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: p.dangerBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          if (_deleting)
            SizedBox(
                width: 18,
                height: 18,
                child:
                    CircularProgressIndicator(strokeWidth: 2, color: p.danger))
          else
            Icon(Icons.delete_forever_outlined, size: 18, color: p.danger),
          const SizedBox(width: 9),
          Text('Hesabı Sil',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: p.danger)),
        ]),
      ),
    );
  }

  void _loginInfo() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Giriş & şifre'),
        content: const Text(
            'Hanio\'da şifre bulunmaz. Giriş, e-posta adresinize gönderilen tek kullanımlık kod (OTP) ile yapılır — bu daha güvenlidir.\n\nOturum açtığınız cihazları "Cihazlar / Oturumlar" bölümünden görüntüleyip sonlandırabilirsiniz.'),
        actions: [
          FilledButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Anladım'))
        ],
      ),
    );
  }

  Future<void> _deleteAccount() async {
    if (_deleting) return;
    final p = context.palette;
    final confirmC = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        // "SIL" ve "SİL" (Turkce klavye) ikisi de kabul edilir.
        final typed = trUpper(confirmC.text.trim());
        final canDelete = typed == 'SİL' || typed == 'SIL';
        return AlertDialog(
          title: const Text('Hesabı sil'),
          content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(_isOwner
                    ? 'Şirket sahibi hesabını siliyorsun. Bu işlem şirketi ve TÜM verileri kalıcı olarak siler. Geri alınamaz.'
                    : 'Kullanıcı hesabın kalıcı olarak silinecek. Bu işlem geri alınamaz.'),
                const SizedBox(height: 14),
                const Text('Onaylamak için "SİL" yaz:',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextField(
                  controller: confirmC,
                  onChanged: (_) => setD(() {}),
                  decoration: const InputDecoration(
                      hintText: 'SİL', border: OutlineInputBorder()),
                ),
              ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: p.danger, foregroundColor: p.onPrimary),
              onPressed: canDelete ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Hesabı sil'),
            ),
          ],
        );
      }),
    );
    if (ok != true || !mounted) return;
    // Ikinci adim: e-postaya giden tek kullanimlik kod (calinan oturumla tek
    // istekte hesap/sirket silinemesin). Kod istenirken dugme kilitli.
    setState(() => _deleting = true);
    try {
      await _repo.requestDeleteCode();
    } catch (e) {
      if (mounted) {
        setState(() => _deleting = false);
        _snack(apiErrorMessage(e));
      }
      return;
    }
    if (!mounted) return;
    final deleted = await _askDeleteCode();
    if (!mounted) return;
    setState(() => _deleting = false);
    if (deleted == true) context.read<AuthCubit>().logout();
  }

  /// Kod diyalogu silme istegini kendisi yapar: yanlis kodda hata diyalogda
  /// gorunur ve yeniden denenir; "Yeni kod gönder" kodu yeniler. Basarida true.
  Future<bool?> _askDeleteCode() {
    final p = context.palette;
    final codeC = TextEditingController();
    String? error;
    String? info;
    bool busy = false;
    bool resending = false;
    return showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        final ready = codeC.text.trim().length >= 4 && !busy && !resending;
        Future<void> submit() async {
          if (!ready) return;
          setD(() {
            busy = true;
            error = null;
            info = null;
          });
          try {
            await _repo.deleteAccount(codeC.text.trim());
            if (ctx.mounted) Navigator.pop(ctx, true);
          } catch (e) {
            if (ctx.mounted) {
              setD(() {
                busy = false;
                error = apiErrorMessage(e);
              });
            }
          }
        }

        Future<void> resend() async {
          setD(() {
            resending = true;
            error = null;
            info = null;
          });
          try {
            await _repo.requestDeleteCode();
            codeC.clear();
            if (ctx.mounted) {
              setD(() => info = 'Yeni kod e-posta adresine gönderildi.');
            }
          } catch (e) {
            if (ctx.mounted) setD(() => error = apiErrorMessage(e));
          } finally {
            if (ctx.mounted) setD(() => resending = false);
          }
        }

        return AlertDialog(
          title: const Text('Silme kodunu gir'),
          content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                    'E-posta adresine tek kullanımlık bir onay kodu gönderdik. Kod 5 dakika geçerlidir.'),
                const SizedBox(height: 12),
                TextField(
                  controller: codeC,
                  autofocus: true,
                  enabled: !busy,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setD(() => error = null),
                  onSubmitted: (_) => submit(),
                  decoration: InputDecoration(
                      hintText: 'Onay kodu',
                      errorText: error,
                      errorMaxLines: 3,
                      border: const OutlineInputBorder()),
                ),
                if (info != null) ...[
                  const SizedBox(height: 6),
                  Text(info!,
                      style: TextStyle(fontSize: 12.5, color: p.primaryInk)),
                ],
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: busy || resending ? null : resend,
                    child: resending
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('Yeni kod gönder'),
                  ),
                ),
              ]),
          actions: [
            TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(
                  backgroundColor: p.danger, foregroundColor: p.onPrimary),
              onPressed: ready ? submit : null,
              child: busy
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: p.onPrimary))
                  : const Text('Hesabı kalıcı olarak sil'),
            ),
          ],
        );
      }),
    );
  }
}
