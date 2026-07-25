import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/theme/app_theme.dart';
import '../../../core/utils/format.dart';
import '../../../core/widgets/hanio_ui.dart';
import '../../../core/widgets/location_picker.dart';
import '../data/partner_repository.dart';
import '../partners_module.dart';

class PartnerFormPage extends StatefulWidget {
  const PartnerFormPage({super.key, this.id});
  final String? id; // null = yeni

  @override
  State<PartnerFormPage> createState() => _PartnerFormPageState();
}

class _PartnerFormPageState extends State<PartnerFormPage> {
  final _repo = PartnerRepository();
  final _formKey = GlobalKey<FormState>();
  final _c = <String, TextEditingController>{};
  String _type = 'bireysel';
  bool _isCustomer = true;
  bool _isSupplier = false;
  String? _avatar;
  double? _lat, _lng;
  bool _loading = true;
  bool _saving = false;
  bool _uploading = false;

  static const _keys = [
    'name', 'code', 'phone', 'phone2', 'whatsapp', 'email', 'website',
    'tax_number', 'tax_office', 'national_id',
    'address', 'city', 'district', 'postal_code',
    'credit_limit', 'payment_term_days', 'notes',
  ];

  @override
  void initState() {
    super.initState();
    for (final k in _keys) {
      _c[k] = TextEditingController();
    }
    if (widget.id == null) {
      _loading = false;
    } else {
      _load();
    }
  }

  Future<void> _load() async {
    try {
      final m = await _repo.detail(widget.id!);
      if (!mounted) return;
      for (final k in _keys) {
        final v = m[k];
        _c[k]!.text = (k == 'credit_limit') ? numToInput(v) : (v?.toString() ?? '');
      }
      _type = (m['type'] ?? 'bireysel').toString();
      _isCustomer = m['is_customer'] == true;
      _isSupplier = m['is_supplier'] == true;
      _avatar = (m['avatar_url'] ?? '').toString();
      _lat = (m['lat'] is num) ? (m['lat'] as num).toDouble() : null;
      _lng = (m['lng'] is num) ? (m['lng'] as num).toDouble() : null;
      setState(() => _loading = false);
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  void dispose() {
    for (final c in _c.values) {
      c.dispose();
    }
    super.dispose();
  }

  void _snack(String m) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Future<void> _pickAvatar() async {
    final f = await ImagePicker().pickImage(source: ImageSource.gallery, imageQuality: 82);
    if (f == null) return;
    setState(() => _uploading = true);
    try {
      final url = await _repo.uploadImage(f);
      if (mounted) setState(() => _avatar = url);
    } catch (e) {
      if (mounted) _snack(apiErrorMessage(e));
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final body = <String, dynamic>{
      'name': _c['name']!.text.trim(),
      'type': _type,
      'is_customer': _isCustomer,
      'is_supplier': _isSupplier,
      if ((_avatar ?? '').isNotEmpty) 'avatar_url': _avatar,
      'lat': _lat,
      'lng': _lng,
    };
    for (final k in _keys) {
      if (k == 'name') continue;
      final t = _c[k]!.text.trim();
      if (t.isEmpty) continue;
      if (k == 'credit_limit') {
        body[k] = double.tryParse(unformatInput(t)) ?? 0;
      } else if (k == 'payment_term_days') {
        body[k] = int.tryParse(t) ?? 0;
      } else {
        body[k] = t;
      }
    }
    setState(() => _saving = true);
    try {
      if (widget.id == null) {
        await _repo.create(body);
      } else {
        await _repo.update(widget.id!, body);
      }
      if (!mounted) return;
      _snack(widget.id == null ? 'Partner eklendi' : 'Güncellendi');
      widget.id == null ? context.goPartners() : context.goPartnerDetail('${widget.id}');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  void _close() => widget.id == null ? context.goPartners() : context.goPartnerDetail('${widget.id}');

  @override
  Widget build(BuildContext context) {
    final title = widget.id == null ? 'Yeni partner' : 'Partneri düzenle';
    if (_loading) {
      return isWide(context)
          ? const Center(child: CircularProgressIndicator())
          : const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    final content = Column(children: [Expanded(child: _body(context)), _footer(context)]);
    if (isWide(context)) {
      final p = context.palette;
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(color: p.surface, border: Border(bottom: BorderSide(color: p.line))),
          child: Row(children: [
            IconButton(icon: const Icon(Icons.arrow_back), onPressed: _close),
            const SizedBox(width: 4),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          ]),
        ),
        Expanded(child: content),
      ]);
    }
    return Scaffold(body: content);
  }

  Widget _body(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(children: [
                _identityCard(),
                const SizedBox(height: 12),
                _rolesCard(),
                const SizedBox(height: 12),
                _section('İletişim', [
                  _two(_field('phone', 'Telefon', kb: TextInputType.phone), _field('phone2', 'Telefon 2', kb: TextInputType.phone)),
                  _two(_field('whatsapp', 'WhatsApp', kb: TextInputType.phone), _field('email', 'E-posta', kb: TextInputType.emailAddress)),
                  _field('website', 'Web sitesi'),
                ]),
                const SizedBox(height: 12),
                _section('Vergi & Resmi', [
                  _two(_field('tax_number', 'Vergi No'), _field('tax_office', 'Vergi Dairesi')),
                  _field('national_id', 'TC Kimlik No'),
                ]),
                const SizedBox(height: 12),
                _section('Adres & Konum', [
                  _field('address', 'Adres', lines: 2),
                  _two(_field('city', 'Şehir'), _field('district', 'İlçe')),
                  _field('postal_code', 'Posta kodu'),
                  const SizedBox(height: 4),
                  LocationPickerField(
                    lat: _lat,
                    lng: _lng,
                    onChanged: (la, ln) => setState(() {
                      _lat = la;
                      _lng = ln;
                    }),
                  ),
                ]),
                const SizedBox(height: 12),
                _section('Finans', [
                  _two(
                    _field('credit_limit', 'Kredi limiti',
                        formatters: [ThousandsInputFormatter()], kb: const TextInputType.numberWithOptions(decimal: true)),
                    _field('payment_term_days', 'Vade (gün)', kb: TextInputType.number),
                  ),
                  _field('notes', 'Not', lines: 3),
                ]),
              ]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _footer(BuildContext context) {
    final p = context.palette;
    return Container(
      decoration: BoxDecoration(color: p.surface, border: Border(top: BorderSide(color: p.line))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            Expanded(child: HanioButton('Vazgeç', tone: HanioTone.neutral, expand: true, onPressed: _saving ? null : _close)),
            const SizedBox(width: 10),
            Expanded(
              child: _saving
                  ? Container(
                      height: 46,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(color: p.primary, borderRadius: BorderRadius.circular(12)),
                      child: const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white)),
                    )
                  : HanioButton('Kaydet', expand: true, onPressed: _save),
            ),
          ]),
        ),
      ),
    );
  }

  // ---- yardımcı bileşenler ----
  Widget _identityCard() {
    return HanioCard(
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _avatarPicker(),
        const SizedBox(width: 16),
        Expanded(
          child: Column(children: [
            _field('name', 'Ad / Unvan', required: true),
            const SizedBox(height: 12),
            _selectType(),
          ]),
        ),
      ]),
    );
  }

  Widget _rolesCard() {
    return Row(children: [
      Expanded(
        child: _toggleCard(
          icon: Icons.shopping_bag_outlined,
          tone: HanioTone.teal,
          title: 'Müşteri',
          subtitle: 'Bizden alım yapıyor',
          value: _isCustomer,
          onChanged: (v) => setState(() => _isCustomer = v),
        ),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: _toggleCard(
          icon: Icons.local_shipping_outlined,
          tone: HanioTone.amber,
          title: 'Tedarikçi',
          subtitle: 'Bize tedarik sağlıyor',
          value: _isSupplier,
          onChanged: (v) => setState(() => _isSupplier = v),
        ),
      ),
    ]);
  }

  Widget _toggleCard({
    required IconData icon,
    required HanioTone tone,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    final p = context.palette;
    final (bg, fg) = tone == HanioTone.teal ? (p.primaryTint, p.primaryInk) : (p.accentBg, p.accentInk);
    return HanioCard(
      padding: const EdgeInsets.all(13),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(11)),
            child: Icon(icon, size: 18, color: fg),
          ),
          const Spacer(),
          Switch(value: value, onChanged: onChanged),
        ]),
        const SizedBox(height: 8),
        Text(title, style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14.5, color: p.onSurface)),
        Text(subtitle, style: TextStyle(fontSize: 12, color: p.ink3)),
      ]),
    );
  }

  Widget _avatarPicker() {
    final url = _avatar ?? '';
    final p = context.palette;
    return GestureDetector(
      onTap: _uploading ? null : _pickAvatar,
      child: Container(
        width: 84,
        height: 84,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: p.surfaceAlt,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: p.line2, width: 1.5),
        ),
        child: _uploading
            ? const Center(child: CircularProgressIndicator())
            : (url.isEmpty
                ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(Icons.add_photo_alternate_outlined, size: 22, color: p.ink3),
                    const SizedBox(height: 5),
                    Text('Logo', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: p.ink3)),
                  ])
                : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => Icon(Icons.business, color: p.primaryInk))),
      ),
    );
  }

  Widget _section(String title, List<Widget> children) {
    return HanioSectionCard(
      label: title,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: children),
    );
  }

  Widget _field(String key, String label, {bool required = false, int lines = 1, TextInputType? kb, List<TextInputFormatter>? formatters}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: HanioField(
        label: label + (required ? ' *' : ''),
        child: TextFormField(
          controller: _c[key],
          keyboardType: lines > 1 ? TextInputType.multiline : kb,
          maxLines: lines,
          inputFormatters: formatters,
          onChanged: key == 'name' ? (_) => setState(() {}) : null,
          validator: (v) => (required && (v == null || v.trim().isEmpty)) ? 'Zorunlu' : null,
        ),
      ),
    );
  }

  Widget _two(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ]);

  Widget _selectType() => HanioField(
        label: 'Tip',
        child: DropdownButtonFormField<String>(
          value: _type,
          items: const [
            DropdownMenuItem(value: 'bireysel', child: Text('Bireysel')),
            DropdownMenuItem(value: 'kurumsal', child: Text('Kurumsal')),
          ],
          onChanged: (v) => setState(() => _type = v ?? 'bireysel'),
        ),
      );
}
