import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../core/network/api_error.dart';
import '../../../core/theme/app_theme.dart';
import '../../auth/logic/auth_cubit.dart';
import '../data/settings_repository.dart';
import '../logic/privacy_notice.dart';

/// Sirketin musterilerine gosterdigi KVKK aydinlatma metni. Musteri verisinin
/// veri sorumlusu sirkettir; metin imza sayfasinda, imza mailinde ve teklif
/// PDF'inde baglantiyla sunulur. Varsayilan sablon sirket bilgileriyle dolar;
/// owner kendi metnini yazabilir.
class PrivacyNoticePage extends StatefulWidget {
  const PrivacyNoticePage({super.key});

  @override
  State<PrivacyNoticePage> createState() => _PrivacyNoticePageState();
}

class _PrivacyNoticePageState extends State<PrivacyNoticePage> {
  final _repo = SettingsRepository();
  final _editor = TextEditingController();
  PrivacyNoticeInfo? _info;
  String? _error;
  bool _loading = true;
  bool _editing = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _editor.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final info = PrivacyNoticeInfo.fromJson(await _repo.privacyNotice());
      if (!mounted) return;
      setState(() {
        _info = info;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = apiErrorMessage(e);
        _loading = false;
      });
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  void _startEdit() {
    final i = _info!;
    _editor.text = i.custom ?? i.template;
    setState(() => _editing = true);
  }

  Future<void> _save({bool reset = false}) async {
    setState(() => _saving = true);
    try {
      final info = PrivacyNoticeInfo.fromJson(await _repo.savePrivacyNotice(
          reset ? null : customToSave(_editor.text, _info!.template)));
      if (!mounted) return;
      setState(() {
        _info = info;
        _editing = false;
      });
      _snack(
          reset ? 'Varsayılan metne dönüldü' : 'Aydınlatma metni kaydedildi');
    } catch (e) {
      _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _copyLink() async {
    await Clipboard.setData(ClipboardData(text: _info!.publicUrl));
    _snack('Bağlantı kopyalandı');
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final isOwner =
        context.select((AuthCubit c) => c.state.user?.role == 'owner');
    if (_loading) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    if (_error != null) {
      return Scaffold(
        body: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.error_outline, color: p.danger, size: 40),
            const SizedBox(height: 12),
            Text(_error!,
                textAlign: TextAlign.center, style: TextStyle(color: p.ink2)),
            const SizedBox(height: 16),
            FilledButton(onPressed: _load, child: const Text('Tekrar dene')),
          ]),
        ),
      );
    }
    final i = _info!;
    return Scaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760),
          child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 116),
              children: [
                _intro(p),
                if (i.missing.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _missing(p, i.missing)
                ],
                const SizedBox(height: 12),
                _linkCard(p, i),
                const SizedBox(height: 12),
                if (_editing) _editorCard(p) else _previewCard(p, i, isOwner),
              ]),
        ),
      ),
    );
  }

  Widget _card(AppPalette p, Widget child) => Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: p.surface,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: p.line),
          boxShadow: p.shadowSm,
        ),
        child: child,
      );

  Widget _intro(AppPalette p) => Text(
        'Müşterilerinize ait bilgilerin (ad, telefon, e-posta, imza) veri sorumlusu firmanızdır. '
        'Bu metin imza sayfasında, imza e-postasında ve teklif PDF\'inde bağlantı olarak müşteriye sunulur. '
        'Varsayılan şablon genel bir taslaktır; yayına almadan önce hukuk danışmanınıza onaylatmanızı öneririz.',
        style: TextStyle(fontSize: 13, height: 1.5, color: p.ink2),
      );

  Widget _missing(AppPalette p, List<String> fields) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
            color: p.dangerBg, borderRadius: BorderRadius.circular(12)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.warning_amber_rounded, size: 20, color: p.danger),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              'Şirket bilgilerinde eksik: ${missingFieldLabels(fields).join(', ')}. '
              'Metinde bu alanlar "(belirtilmemiş)" olarak görünür. Ayarlar\'daki şirket kartından tamamlayın.',
              style:
                  TextStyle(fontSize: 12.8, height: 1.45, color: p.onSurface),
            ),
          ),
        ]),
      );

  Widget _linkCard(AppPalette p, PrivacyNoticeInfo i) => _card(
        p,
        Row(children: [
          Icon(Icons.link, size: 20, color: p.ink3),
          const SizedBox(width: 10),
          Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text('Herkese açık bağlantı',
                  style: TextStyle(fontSize: 12, color: p.ink3)),
              const SizedBox(height: 2),
              SelectableText(i.publicUrl,
                  style: TextStyle(fontSize: 13, color: p.onSurface)),
            ]),
          ),
          IconButton(
              tooltip: 'Kopyala',
              onPressed: _copyLink,
              icon: const Icon(Icons.copy, size: 18)),
        ]),
      );

  Widget _previewCard(AppPalette p, PrivacyNoticeInfo i, bool isOwner) => _card(
        p,
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                  color: p.primaryTint,
                  borderRadius: BorderRadius.circular(999)),
              child: Text(i.isDefault ? 'Varsayılan şablon' : 'Özel metin',
                  style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: p.primaryInk)),
            ),
            const Spacer(),
            if (isOwner)
              TextButton.icon(
                  onPressed: _startEdit,
                  icon: const Icon(Icons.edit_outlined, size: 18),
                  label: const Text('Düzenle')),
          ]),
          const SizedBox(height: 12),
          SelectableText(i.text,
              style:
                  TextStyle(fontSize: 13.5, height: 1.55, color: p.onSurface)),
          if (!isOwner) ...[
            const SizedBox(height: 12),
            Text('Metni yalnızca şirket sahibi düzenleyebilir.',
                style: TextStyle(fontSize: 12, color: p.ink3)),
          ],
        ]),
      );

  Widget _editorCard(AppPalette p) => _card(
        p,
        Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(
            'Yer tutucular şirket bilgilerinizle otomatik doldurulur: '
            '{{UNVAN}}, {{ADRES}}, {{EPOSTA}}, {{TELEFON}}',
            style: TextStyle(fontSize: 12.5, height: 1.45, color: p.ink3),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _editor,
            minLines: 12,
            maxLines: 30,
            maxLength: kPrivacyNoticeMaxChars,
            style: const TextStyle(fontSize: 13.5, height: 1.5),
          ),
          const SizedBox(height: 8),
          Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.end,
              children: [
                if (!_info!.isDefault)
                  TextButton(
                      onPressed: _saving ? null : () => _save(reset: true),
                      child: const Text('Varsayılana dön')),
                OutlinedButton(
                    onPressed:
                        _saving ? null : () => setState(() => _editing = false),
                    child: const Text('Vazgeç')),
                FilledButton(
                    onPressed: _saving ? null : _save,
                    child: const Text('Kaydet')),
              ]),
        ]),
      );
}
