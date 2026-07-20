import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../auth/logic/auth_cubit.dart';
import '../data/settings_repository.dart';
import '../logic/settings_cubit.dart';
import 'entity_form.dart';
import 'plan_cards.dart';

const _brand = Color(0xFF0F6E56);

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
      if (!mounted) return;
      setState(() {
        _user = Map<String, dynamic>.from(me['user'] ?? const {});
        _company = Map<String, dynamic>.from(me['company'] ?? const {});
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  bool get _isOwner => (_user['role'] ?? '') == 'owner';
  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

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
        footer: _isOwner
            ? Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('Plan', style: Theme.of(context).textTheme.titleSmall),
                const SizedBox(height: 4),
                Text('Şirket planını seç.',
                    style: TextStyle(color: Theme.of(context).colorScheme.outline, fontSize: 12)),
                const SizedBox(height: 12),
                PlanCards(
                  current: (_company['plan'] ?? 'free').toString(),
                  onSelect: (plan) async {
                    try {
                      await _repo.updatePlan(plan);
                      await _load();
                      return null;
                    } catch (e) {
                      return apiErrorMessage(e);
                    }
                  },
                ),
              ])
            : null,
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
    Navigator.of(context).push(MaterialPageRoute(builder: (pageCtx) {
      void done() => Navigator.of(pageCtx).pop();
      return Scaffold(
        appBar: AppBar(title: Text(which == 'profile' ? 'Profili düzenle' : 'Şirketi düzenle')),
        body: which == 'profile' ? _profileForm(onDone: done) : _companyForm(onDone: done),
      );
    }));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ayarlar'),
        leading: IconButton(icon: const Icon(Icons.arrow_back), onPressed: () => context.go('/home')),
      ),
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

  Widget _wide() => Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Expanded(child: _leftList()),
        Container(width: 1, color: Theme.of(context).colorScheme.outlineVariant),
        SizedBox(width: 460, child: _rightPanel()),
      ]);

  Widget _rightPanel() {
    if (!_isOwner) {
      // Calisan: sadece profil (sirket duzenleme owner'a ozel)
      return Column(children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text('Profili düzenle', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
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
            ButtonSegment(value: 'profile', label: Text('Profil'), icon: Icon(Icons.person_outline, size: 18)),
            ButtonSegment(value: 'company', label: Text('Şirket'), icon: Icon(Icons.business_outlined, size: 18)),
          ],
          selected: {_pane},
          onSelectionChanged: (v) => setState(() => _pane = v.first),
        ),
      ),
      Expanded(child: _pane == 'profile' ? _profileForm() : _companyForm()),
    ]);
  }

  // ---- sol liste ----
  Widget _leftList() {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _profileCard(),
        const SizedBox(height: 16),
        _companyCard(),
        if (_isOwner) ...[
          const SizedBox(height: 16),
          _section('Yönetim'),
          _card([
            _tile(Icons.groups_outlined, 'Ekip / Çalışanlar', 'Davet et, çıkar',
                onTap: () => context.go('/team')),
          ]),
        ],
        const SizedBox(height: 16),
        _section('Görünüm'),
        _appearanceCard(),
        const SizedBox(height: 16),
        _section('Güvenlik'),
        _card([
          _tile(Icons.devices_outlined, 'Cihazlar / Oturumlar', 'Açık oturumları yönet',
              onTap: () => context.go('/sessions')),
          const Divider(height: 1),
          _tile(Icons.password_outlined, 'Giriş & şifre', 'E-posta + tek kullanımlık kod', onTap: _loginInfo),
        ]),
        const SizedBox(height: 16),
        _section('Yasal'),
        _card([
          _tile(Icons.privacy_tip_outlined, 'Gizlilik Politikası', null, onTap: () => context.go('/legal/privacy')),
          const Divider(height: 1),
          _tile(Icons.description_outlined, 'Kullanıcı Sözleşmesi', null, onTap: () => context.go('/legal/terms')),
        ]),
        const SizedBox(height: 16),
        _section('Hesap'),
        _card([
          _tile(Icons.logout, 'Çıkış yap', null, onTap: () => context.read<AuthCubit>().logout()),
          const Divider(height: 1),
          _tile(Icons.delete_forever_outlined, 'Hesabı sil',
              _isOwner ? 'Şirket ve tüm veriler silinir' : 'Kullanıcı hesabın silinir',
              color: const Color(0xFFDC2626), onTap: _deleteAccount),
        ]),
        const SizedBox(height: 24),
        Center(child: Text('Hanio · sürüm 0.1.0', style: TextStyle(color: scheme.outline, fontSize: 12))),
        const SizedBox(height: 16),
      ],
    );
  }

  Widget _profileCard() {
    final scheme = Theme.of(context).colorScheme;
    final name = (_user['name'] ?? '').toString();
    final avatar = (_user['avatar_url'] ?? '').toString();
    return _card([
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          CircleAvatar(
            radius: 28,
            backgroundColor: _brand,
            backgroundImage: avatar.isNotEmpty ? NetworkImage(avatar) : null,
            child: avatar.isEmpty ? Text(_initials(name), style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)) : null,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name, style: Theme.of(context).textTheme.titleMedium),
              Text((_user['email'] ?? '').toString(), style: TextStyle(color: scheme.outline)),
              const SizedBox(height: 4),
              Chip(
                label: Text(_isOwner ? 'Şirket sahibi' : 'Çalışan', style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact, side: BorderSide.none,
                backgroundColor: _brand.withValues(alpha: 0.12),
              ),
            ]),
          ),
          IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _openEditor('profile')),
        ]),
      ),
    ]);
  }

  Widget _companyCard() {
    final scheme = Theme.of(context).colorScheme;
    final plan = (_company['plan'] ?? '').toString();
    final logo = (_company['logo_url'] ?? '').toString();
    return _card([
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Container(
            width: 56, height: 56, clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(color: const Color(0xFF04342C), borderRadius: BorderRadius.circular(14)),
            child: logo.isNotEmpty
                ? Image.network(logo, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.business_outlined, color: Colors.white))
                : const Icon(Icons.business_outlined, color: Colors.white),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text((_company['name'] ?? 'Şirket').toString(), style: Theme.of(context).textTheme.titleMedium),
              if ((_company['email'] ?? '').toString().isNotEmpty)
                Text((_company['email']).toString(), style: TextStyle(color: scheme.outline)),
              const SizedBox(height: 4),
              Chip(
                label: Text('Plan: ${plan.isEmpty ? '-' : plan}', style: const TextStyle(fontSize: 12)),
                visualDensity: VisualDensity.compact, side: BorderSide.none,
                backgroundColor: const Color(0xFFD97706).withValues(alpha: 0.12),
              ),
            ]),
          ),
          if (_isOwner) IconButton(icon: const Icon(Icons.edit_outlined), onPressed: () => _openEditor('company')),
        ]),
      ),
    ]);
  }

  Widget _appearanceCard() {
    return _card([
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Tema', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          BlocBuilder<SettingsCubit, SettingsState>(
            builder: (context, s) => SegmentedButton<ThemeMode>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: ThemeMode.system, label: Text('Sistem'), icon: Icon(Icons.brightness_auto, size: 18)),
                ButtonSegment(value: ThemeMode.light, label: Text('Açık'), icon: Icon(Icons.light_mode_outlined, size: 18)),
                ButtonSegment(value: ThemeMode.dark, label: Text('Koyu'), icon: Icon(Icons.dark_mode_outlined, size: 18)),
              ],
              selected: {s.themeMode},
              onSelectionChanged: (v) => context.read<SettingsCubit>().setThemeMode(v.first),
            ),
          ),
        ]),
      ),
      const Divider(height: 1),
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('Dil', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          BlocBuilder<SettingsCubit, SettingsState>(
            builder: (context, s) => SegmentedButton<String>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(value: 'tr', label: Text('Türkçe')),
                ButtonSegment(value: 'en', label: Text('English')),
              ],
              selected: {s.lang},
              onSelectionChanged: (v) => context.read<SettingsCubit>().setLang(v.first),
            ),
          ),
          const SizedBox(height: 6),
          Text('İngilizce çeviri yakında etkinleşecek.',
              style: TextStyle(fontSize: 11.5, color: Theme.of(context).colorScheme.outline)),
        ]),
      ),
    ]);
  }

  void _loginInfo() {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Giriş & şifre'),
        content: const Text(
            'Hanio\'da şifre bulunmaz. Giriş, e-posta adresinize gönderilen tek kullanımlık kod (OTP) ile yapılır — bu daha güvenlidir.\n\nOturum açtığınız cihazları "Cihazlar / Oturumlar" bölümünden görüntüleyip sonlandırabilirsiniz.'),
        actions: [FilledButton(onPressed: () => Navigator.pop(ctx), child: const Text('Anladım'))],
      ),
    );
  }

  Future<void> _deleteAccount() async {
    final confirmC = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setD) {
        final canDelete = confirmC.text.trim().toUpperCase() == 'SIL';
        return AlertDialog(
          title: const Text('Hesabı sil'),
          content: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(_isOwner
                ? 'Şirket sahibi hesabını siliyorsun. Bu işlem şirketi ve TÜM verileri kalıcı olarak siler. Geri alınamaz.'
                : 'Kullanıcı hesabın kalıcı olarak silinecek. Bu işlem geri alınamaz.'),
            const SizedBox(height: 14),
            const Text('Onaylamak için "SIL" yaz:', style: TextStyle(fontWeight: FontWeight.w600)),
            const SizedBox(height: 8),
            TextField(
              controller: confirmC,
              onChanged: (_) => setD(() {}),
              decoration: const InputDecoration(hintText: 'SIL', border: OutlineInputBorder()),
            ),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: canDelete ? () => Navigator.pop(ctx, true) : null,
              child: const Text('Hesabı sil'),
            ),
          ],
        );
      }),
    );
    if (ok != true) return;
    try {
      await _repo.deleteAccount();
      if (mounted) context.read<AuthCubit>().logout();
    } catch (e) {
      _snack(apiErrorMessage(e));
    }
  }

  // ---- yardımcılar ----
  Widget _section(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(4, 0, 4, 8),
        child: Text(t, style: TextStyle(fontWeight: FontWeight.w700, color: Theme.of(context).colorScheme.outline, fontSize: 12.5, letterSpacing: .3)),
      );

  Widget _card(List<Widget> children) => Container(
        decoration: BoxDecoration(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(children: children),
      );

  Widget _tile(IconData icon, String title, String? sub, {VoidCallback? onTap, Color? color}) => ListTile(
        leading: Icon(icon, color: color),
        title: Text(title, style: TextStyle(color: color, fontWeight: FontWeight.w500)),
        subtitle: sub == null ? null : Text(sub),
        trailing: const Icon(Icons.chevron_right, size: 18),
        onTap: onTap,
      );

  String _initials(String? name) {
    if (name == null || name.trim().isEmpty) return '?';
    return name.trim().split(RegExp(r'\s+')).take(2).map((e) => e[0]).join().toUpperCase();
  }
}
