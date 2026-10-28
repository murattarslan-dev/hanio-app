import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/app_review.dart';
import '../../../core/utils/legal_links.dart';
import '../../../core/widgets/signature_pad.dart';
import '../../auth/logic/auth_cubit.dart';
import '../../documents/documents_module.dart';
import '../../notifications/notifications_module.dart';
import '../data/settings_repository.dart';
import '../logic/settings_cubit.dart';
import '../settings_module.dart';
import 'credit_history_sheet.dart';
import 'entity_form.dart';

const _profileFields = [
  FieldSpec('name', 'Ad Soyad', required: true),
  FieldSpec('first_name', 'Ad'),
  FieldSpec('last_name', 'Soyad'),
  FieldSpec('phone', 'Telefon', keyboard: TextInputType.phone),
  FieldSpec('title', 'Ünvan'),
  FieldSpec('department', 'Departman'),
  FieldSpec('birth_date', 'Doğum tarihi', date: true),
  FieldSpec('gender', 'Cinsiyet', options: ['erkek', 'kadin', 'diger']),
  FieldSpec('national_id', 'TC Kimlik No'),
  FieldSpec('address', 'Adres', multiline: true),
  FieldSpec('city', 'Şehir'),
  FieldSpec('district', 'İlçe'),
];

const _companyFields = [
  FieldSpec('name', 'Şirket adı', required: true),
  FieldSpec('legal_name', 'Yasal unvan'),
  FieldSpec('tax_number', 'Vergi No'),
  FieldSpec('tax_office', 'Vergi Dairesi'),
  FieldSpec('trade_registry_no', 'Ticaret Sicil No'),
  FieldSpec('email', 'E-posta', keyboard: TextInputType.emailAddress),
  FieldSpec('phone', 'Telefon', keyboard: TextInputType.phone),
  FieldSpec('website', 'Web sitesi'),
  FieldSpec('address', 'Adres', multiline: true),
  FieldSpec('city', 'Şehir'),
  FieldSpec('district', 'İlçe'),
  FieldSpec('postal_code', 'Posta kodu'),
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
  bool _loading = true;
  String _pane = 'profile'; // desktop sağ panel: profile | company

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final me = await _repo.me();
      String? sig;
      if (me['has_signature'] == true) {
        try {
          sig = await _repo.signature();
        } catch (_) {}
      }
      if (!mounted) return;
      setState(() {
        _user = Map<String, dynamic>.from(me['user'] ?? const {});
        _company = Map<String, dynamic>.from(me['company'] ?? const {});
        _credits = (me['credits'] as num?)?.toInt() ?? 0;
        _signature = sig;
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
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
      _snack('Şirket bilgisi güncellendi');
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  // ---- formlar ----
  Widget _profileForm({VoidCallback? onDone}) => EntityForm(
        repo: _repo,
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
        repo: _repo,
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

  void _openEditor(String which) {
    if (isWide(context)) {
      setState(() => _pane = which);
      return;
    }
    // mobil: tam sayfa
    Navigator.of(context, rootNavigator: true)
        .push(MaterialPageRoute(builder: (pageCtx) {
      void done() => Navigator.of(pageCtx).pop();
      final p = pageCtx.palette;
      final title = which == 'profile' ? 'Profili düzenle' : 'Şirketi düzenle';
      return Scaffold(
        backgroundColor: p.background,
        body: SafeArea(
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(6, 6, 16, 6),
              child: Row(children: [
                IconButton(
                  icon: Icon(Icons.arrow_back, color: p.onSurface),
                  onPressed: () => Navigator.of(pageCtx).pop(),
                ),
                Text(title,
                    style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: p.onSurface)),
              ]),
            ),
            Expanded(
                child: which == 'profile'
                    ? _profileForm(onDone: done)
                    : _companyForm(onDone: done)),
          ]),
        ),
      );
    }));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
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
          onSelectionChanged: (v) => setState(() => _pane = v.first),
        ),
      ),
      Expanded(child: _pane == 'profile' ? _profileForm() : _companyForm()),
    ]);
  }

  // ---- gövde listesi (mobil tasarım) ----
  Widget _leftList() {
    final p = context.palette;
    return ListView(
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
            child: Text('Hanio · sürüm 0.1.0',
                style: TextStyle(color: p.ink3, fontSize: 12))),
      ],
    );
  }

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
    return GestureDetector(
      onTap: () => _openEditor('profile'),
      behavior: HitTestBehavior.opaque,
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
            GestureDetector(
              onTap: () => showCreditHistory(context, balance: _credits)
                  .then((_) => _load()),
              behavior: HitTestBehavior.opaque,
              child: _chip(
                'Kalan hak: $_credits teklif',
                _credits > 0 ? p.accentBg : p.dangerBg,
                _credits > 0 ? p.accentInk : p.danger,
              ),
            ),
          ]),
        ),
        if (_isOwner) Icon(Icons.chevron_right, size: 20, color: p.ink3),
      ]),
    ]));
    if (!_isOwner) return card;
    return GestureDetector(
      onTap: () => _openEditor('company'),
      behavior: HitTestBehavior.opaque,
      child: card,
    );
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
          _optionButton(
            label: 'English',
            selected: s.lang == 'en',
            onTap: () => context.read<SettingsCubit>().setLang('en'),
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
      required VoidCallback onTap}) {
    final p = context.palette;
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        behavior: HitTestBehavior.opaque,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          decoration: BoxDecoration(
            color: selected ? p.primary : p.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? p.primary : p.line2),
          ),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            if (icon != null) ...[
              Icon(icon, size: 17, color: selected ? Colors.white : p.ink2),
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
                    color: selected ? Colors.white : p.ink2),
              ),
            ),
          ]),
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
    if (png == null) return;
    try {
      await _repo.saveSignature(png);
      if (!mounted) return;
      setState(() => _signature = png);
      _snack('İmzanız kaydedildi');
    } catch (e) {
      _snack(apiErrorMessage(e));
    }
  }

  Future<void> _removeSignature() async {
    try {
      await _repo.deleteSignature();
      if (!mounted) return;
      setState(() => _signature = null);
      _snack('İmzanız silindi');
    } catch (e) {
      _snack(apiErrorMessage(e));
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
      if (bytes != null)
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
          onPressed: _drawSignature,
          icon: const Icon(Icons.draw_outlined, size: 18),
          label: Text(bytes == null ? 'İmza ekle' : 'Değiştir'),
        ),
        if (bytes != null) ...[
          const SizedBox(width: 8),
          TextButton(onPressed: _removeSignature, child: const Text('Sil')),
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
          onTap: () => context.goPrivacyNotice(),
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
      Text('Teklif imzalandı / reddedildi bildirimleri',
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
          sub: 'Davet et, çıkar', onTap: () => context.goTeam()));
    }
    rows.add(_navRow(Icons.devices_outlined, 'Cihazlar / Oturumlar',
        sub: 'Açık oturumları yönet', onTap: () => context.goSessions()));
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
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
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
  Widget _logoutButton() {
    final p = context.palette;
    return GestureDetector(
      onTap: () => context.read<AuthCubit>().logout(),
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line2),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          Icon(Icons.logout, size: 18, color: p.ink2),
          const SizedBox(width: 9),
          Text('Çıkış Yap',
              style: TextStyle(
                  fontSize: 15, fontWeight: FontWeight.w800, color: p.ink2)),
        ]),
      ),
    );
  }

  Widget _deleteButton() {
    final p = context.palette;
    return GestureDetector(
      onTap: _deleteAccount,
      behavior: HitTestBehavior.opaque,
      child: Container(
        padding: const EdgeInsets.all(15),
        decoration: BoxDecoration(
          color: p.dangerBg,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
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
    final p = context.palette;
    final confirmC = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        final canDelete = confirmC.text.trim().toUpperCase() == 'SIL';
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
                const Text('Onaylamak için "SIL" yaz:',
                    style: TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 8),
                TextField(
                  controller: confirmC,
                  onChanged: (_) => setD(() {}),
                  decoration: const InputDecoration(
                      hintText: 'SIL', border: OutlineInputBorder()),
                ),
              ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.danger),
              onPressed: canDelete ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Hesabı sil'),
            ),
          ],
        );
      }),
    );
    if (ok != true) return;
    // Ikinci adim: e-postaya giden tek kullanimlik kod (calinan oturumla tek
    // istekte hesap/sirket silinemesin).
    try {
      await _repo.requestDeleteCode();
    } catch (e) {
      _snack(apiErrorMessage(e));
      return;
    }
    if (!mounted) return;
    final code = await _askDeleteCode();
    if (code == null || code.isEmpty) return;
    try {
      await _repo.deleteAccount(code);
      if (mounted) context.read<AuthCubit>().logout();
    } catch (e) {
      _snack(apiErrorMessage(e));
    }
  }

  Future<String?> _askDeleteCode() {
    final p = context.palette;
    final codeC = TextEditingController();
    return showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        final ready = codeC.text.trim().length >= 4;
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
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setD(() {}),
                  decoration: const InputDecoration(
                      hintText: 'Onay kodu', border: OutlineInputBorder()),
                ),
              ]),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: p.danger),
              onPressed:
                  ready ? () => Navigator.pop(ctx, codeC.text.trim()) : null,
              child: const Text('Hesabı kalıcı olarak sil'),
            ),
          ],
        );
      }),
    );
  }
}
