import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error.dart';
import '../../../core/responsive/responsive_layout.dart' show isWide;
import '../../../core/utils/format.dart';
import '../../../core/widgets/location_picker.dart';
import '../data/partner_repository.dart';

const _brand = Color(0xFF0F6E56);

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
      context.go(widget.id == null ? '/m/customers' : '/m/customers/${widget.id}');
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _snack(apiErrorMessage(e));
      }
    }
  }

  void _close() => context.go(widget.id == null ? '/m/customers' : '/m/customers/${widget.id}');

  @override
  Widget build(BuildContext context) {
    final title = widget.id == null ? 'Yeni partner' : 'Partneri düzenle';
    if (_loading) {
      return isWide(context)
          ? const Center(child: CircularProgressIndicator())
          : Scaffold(appBar: AppBar(title: Text(title)), body: const Center(child: CircularProgressIndicator()));
    }
    final content = Column(children: [Expanded(child: _body(context)), _footer(context)]);
    if (isWide(context)) {
      final scheme = Theme.of(context).colorScheme;
      return Column(children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
          decoration: BoxDecoration(color: scheme.surface, border: Border(bottom: BorderSide(color: scheme.outlineVariant))),
          child: Row(children: [
            IconButton(icon: const Icon(Icons.arrow_back), onPressed: _close),
            const SizedBox(width: 4),
            Text(title, style: Theme.of(context).textTheme.titleLarge),
          ]),
        ),
        Expanded(child: content),
      ]);
    }
    return Scaffold(
      appBar: AppBar(title: Text(title), leading: IconButton(icon: const Icon(Icons.close), onPressed: _close)),
      body: content,
    );
  }

  Widget _body(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 20),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 820),
              child: Column(children: [
                _avatarPicker(),
                const SizedBox(height: 14),
                _section(Icons.person_outline, 'Kimlik & roller', [
                  _field('name', 'Ad / Unvan', required: true),
                  _two(_selectType(), _field('code', 'Kod')),
                  _toggle('Müşteri', _isCustomer, (v) => setState(() => _isCustomer = v)),
                  _toggle('Tedarikçi', _isSupplier, (v) => setState(() => _isSupplier = v)),
                ]),
                _section(Icons.call_outlined, 'İletişim', [
                  _two(_field('phone', 'Telefon', kb: TextInputType.phone), _field('phone2', 'Telefon 2', kb: TextInputType.phone)),
                  _two(_field('whatsapp', 'WhatsApp', kb: TextInputType.phone), _field('email', 'E-posta', kb: TextInputType.emailAddress)),
                  _field('website', 'Web sitesi'),
                ]),
                _section(Icons.description_outlined, 'Vergi & resmi', [
                  _two(_field('tax_number', 'Vergi No'), _field('tax_office', 'Vergi Dairesi')),
                  _field('national_id', 'TC Kimlik No'),
                ]),
                _section(Icons.location_on_outlined, 'Adres & konum', [
                  _field('address', 'Adres', lines: 2),
                  _two(_field('city', 'Şehir'), _field('district', 'İlçe')),
                  _field('postal_code', 'Posta kodu'),
                  const SizedBox(height: 4),
                  LocationPickerField(
                    lat: _lat, lng: _lng,
                    onChanged: (la, ln) => setState(() { _lat = la; _lng = ln; }),
                  ),
                ]),
                _section(Icons.savings_outlined, 'Finans', [
                  _two(
                    _field('credit_limit', 'Kredi limiti', formatters: [ThousandsInputFormatter()], kb: const TextInputType.numberWithOptions(decimal: true)),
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
    final scheme = Theme.of(context).colorScheme;
    return Container(
      decoration: BoxDecoration(color: scheme.surface, border: Border(top: BorderSide(color: scheme.outlineVariant))),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            OutlinedButton(onPressed: _saving ? null : _close, child: const Text('Vazgeç')),
            const Spacer(),
            FilledButton(
              onPressed: _saving ? null : _save,
              child: _saving
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Text('Kaydet'),
            ),
          ]),
        ),
      ),
    );
  }

  // ---- yardımcı bileşenler ----
  Widget _avatarPicker() {
    final url = _avatar ?? '';
    return Column(children: [
      Container(
        width: 88, height: 88, clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(color: _brand, borderRadius: BorderRadius.circular(22)),
        child: _uploading
            ? const Center(child: CircularProgressIndicator(color: Colors.white))
            : (url.isEmpty
                ? Center(child: Text(_initials(_c['name']!.text), style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700)))
                : Image.network(url, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const Icon(Icons.business, color: Colors.white))),
      ),
      TextButton.icon(onPressed: _uploading ? null : _pickAvatar, icon: const Icon(Icons.add_a_photo_outlined, size: 18), label: Text(url.isEmpty ? 'Görsel ekle' : 'Değiştir')),
    ]);
  }

  Widget _section(IconData icon, String title, List<Widget> children) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(color: scheme.surface, borderRadius: BorderRadius.circular(16), border: Border.all(color: scheme.outlineVariant)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(width: 30, height: 30, decoration: BoxDecoration(color: const Color(0xFFE8F4EF), borderRadius: BorderRadius.circular(9)), child: Icon(icon, size: 17, color: _brand)),
          const SizedBox(width: 9),
          Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13.5)),
        ]),
        const SizedBox(height: 14),
        ...children,
      ]),
    );
  }

  Widget _field(String key, String label, {bool required = false, int lines = 1, TextInputType? kb, List<TextInputFormatter>? formatters}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: _c[key],
        keyboardType: lines > 1 ? TextInputType.multiline : kb,
        maxLines: lines,
        inputFormatters: formatters,
        onChanged: key == 'name' ? (_) => setState(() {}) : null,
        decoration: InputDecoration(labelText: label + (required ? ' *' : ''), border: const OutlineInputBorder()),
        validator: (v) => (required && (v == null || v.trim().isEmpty)) ? 'Zorunlu' : null,
      ),
    );
  }

  Widget _two(Widget a, Widget b) => Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(child: a), const SizedBox(width: 12), Expanded(child: b),
      ]);

  Widget _selectType() => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: DropdownButtonFormField<String>(
          value: _type,
          decoration: const InputDecoration(labelText: 'Tip', border: OutlineInputBorder()),
          items: const [
            DropdownMenuItem(value: 'bireysel', child: Text('Bireysel')),
            DropdownMenuItem(value: 'kurumsal', child: Text('Kurumsal')),
          ],
          onChanged: (v) => setState(() => _type = v ?? 'bireysel'),
        ),
      );

  Widget _toggle(String label, bool value, ValueChanged<bool> onChanged) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        dense: true,
        title: Text(label),
        value: value,
        onChanged: onChanged,
      );

  String _initials(String name) {
    final t = name.trim();
    if (t.isEmpty) return '?';
    return t.split(RegExp(r'\s+')).take(2).map((e) => e[0]).join().toUpperCase();
  }
}
